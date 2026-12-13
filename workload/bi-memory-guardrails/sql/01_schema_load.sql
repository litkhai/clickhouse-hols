-- workload/bi-memory-guardrails — a commerce mart on CDC tables, shaped like a ClickPipes Postgres target:
-- ReplacingMergeTree(_peerdb_version) with _peerdb_is_deleted, read through FINAL by the BI view and the pipeline.
-- Sizes: orders 20M (+2M updated versions), order_items 60M, stock 50k products x 4 warehouses x 60 days = 12M, products 50k.

CREATE DATABASE IF NOT EXISTS raw;
CREATE DATABASE IF NOT EXISTS mart;

CREATE TABLE IF NOT EXISTS raw.orders
(
    order_id UInt64, user_id UInt64, order_at DateTime, status LowCardinality(String), total_amount Decimal(18, 2),
    _peerdb_version UInt64, _peerdb_is_deleted UInt8 DEFAULT 0, _peerdb_synced_at DateTime64(9) DEFAULT now64()
)
ENGINE = ReplacingMergeTree(_peerdb_version) ORDER BY order_id;

CREATE TABLE IF NOT EXISTS raw.order_items
(
    order_id UInt64, line_no UInt16, product_id UInt32, qty UInt16, price Decimal(18, 2),
    _peerdb_version UInt64, _peerdb_is_deleted UInt8 DEFAULT 0, _peerdb_synced_at DateTime64(9) DEFAULT now64()
)
ENGINE = ReplacingMergeTree(_peerdb_version) ORDER BY (order_id, line_no);

CREATE TABLE IF NOT EXISTS raw.stock
(
    product_id UInt32, warehouse_id UInt8, snapshot_date Date, qty Int32,
    _peerdb_version UInt64, _peerdb_is_deleted UInt8 DEFAULT 0, _peerdb_synced_at DateTime64(9) DEFAULT now64()
)
ENGINE = ReplacingMergeTree(_peerdb_version) ORDER BY (product_id, warehouse_id, snapshot_date);

CREATE TABLE IF NOT EXISTS raw.products
(
    product_id UInt32, category LowCardinality(String), brand LowCardinality(String), name String,
    _peerdb_version UInt64, _peerdb_is_deleted UInt8 DEFAULT 0, _peerdb_synced_at DateTime64(9) DEFAULT now64()
)
ENGINE = ReplacingMergeTree(_peerdb_version) ORDER BY product_id;

-- 60 days of orders ending now, ~3.9 items each
INSERT INTO raw.orders (order_id, user_id, order_at, status, total_amount, _peerdb_version)
SELECT number + 1, sipHash64(number, 1) % 2000000, now() - toIntervalSecond(sipHash64(number, 2) % (60 * 86400)),
       ['paid', 'paid', 'paid', 'shipped', 'delivered', 'cancelled'][1 + sipHash64(number, 3) % 6],
       toDecimal64(sipHash64(number, 4) % 200000, 2) / 100, 1
FROM numbers(20000000);
-- 10% of orders changed once (a second version), like status updates arriving through CDC
INSERT INTO raw.orders (order_id, user_id, order_at, status, total_amount, _peerdb_version)
SELECT order_id, user_id, order_at, 'delivered', total_amount, 2 FROM raw.orders WHERE order_id % 10 = 0;

INSERT INTO raw.order_items (order_id, line_no, product_id, qty, price, _peerdb_version)
SELECT 1 + intDiv(number, 3), number % 3, sipHash64(number, 5) % 50000, 1 + sipHash64(number, 6) % 4,
       toDecimal64(1000 + sipHash64(number, 7) % 90000, 2) / 100, 1
FROM numbers(60000000);

INSERT INTO raw.stock (product_id, warehouse_id, snapshot_date, qty, _peerdb_version)
SELECT number % 50000, intDiv(number, 50000) % 4, today() - intDiv(number, 200000), toInt32(sipHash64(number) % 500), 1
FROM numbers(12000000);

INSERT INTO raw.products (product_id, category, brand, name, _peerdb_version)
SELECT number, concat('cat_', toString(number % 40)), concat('brand_', toString(number % 800)), concat('product ', toString(number)), 1
FROM numbers(50000);

-- The BI view: stock x GMV per product per day over 30 days, every source read with FINAL (as a mart view over CDC tables often does).
CREATE OR REPLACE VIEW mart.dm_master_stock_gmv AS
SELECT s.snapshot_date AS d, s.product_id AS product_id, p.category AS category, p.brand AS brand,
       s.qty AS stock_qty, g.gmv AS gmv, g.orders AS orders, g.buyers AS buyers
FROM
(
    SELECT product_id, snapshot_date, sum(qty) AS qty
    FROM raw.stock FINAL WHERE snapshot_date >= today() - 30 AND _peerdb_is_deleted = 0
    GROUP BY product_id, snapshot_date
) AS s
LEFT JOIN
(
    SELECT i.product_id AS product_id, toDate(o.order_at) AS d, sum(i.qty * i.price) AS gmv,
           uniqExact(o.order_id) AS orders, uniqExact(o.user_id) AS buyers
    FROM raw.order_items AS i FINAL
    INNER JOIN raw.orders AS o FINAL ON i.order_id = o.order_id
    WHERE o.order_at >= now() - INTERVAL 30 DAY AND o._peerdb_is_deleted = 0 AND i._peerdb_is_deleted = 0
    GROUP BY product_id, d
) AS g ON g.product_id = s.product_id AND g.d = s.snapshot_date
LEFT JOIN (SELECT * FROM raw.products FINAL) AS p ON p.product_id = s.product_id;
