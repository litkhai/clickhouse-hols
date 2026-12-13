-- workload/bi-memory-guardrails — phase C: the dashboard reads a result table instead of the FINAL + JOIN view.
-- A refreshable MV rebuilds it every 10 minutes (one heavy query per refresh instead of one per tile per viewer);
-- the first fill runs here so phase C starts with data. Same columns as mart.dm_master_stock_gmv.
CREATE TABLE IF NOT EXISTS mart.dm_master_stock_gmv_t
(
    d Date, product_id UInt32, category LowCardinality(String), brand LowCardinality(String),
    stock_qty Int64, gmv Decimal(38, 2), orders UInt64, buyers UInt64
)
ENGINE = MergeTree ORDER BY (category, d, product_id);

INSERT INTO mart.dm_master_stock_gmv_t SELECT * FROM mart.dm_master_stock_gmv
SETTINGS log_comment = 'bimem:C:refresh';

CREATE MATERIALIZED VIEW IF NOT EXISTS mart.dm_master_stock_gmv_rmv
REFRESH EVERY 10 MINUTE TO mart.dm_master_stock_gmv_t AS
SELECT * FROM mart.dm_master_stock_gmv;
