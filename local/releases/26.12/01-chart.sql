-- ClickHouse 26.12 — the Chart output format
--
--   SELECT ... FORMAT Chart [SETTINGS chart_type = 'line' | 'bar' | 'scatter' | 'heatmap', ...]
--
-- The result is drawn instead of printed: Unicode text in a terminal, an SVG image
-- otherwise (a pipe, a file ending in .svg, the HTTP interface). This file is piped
-- into clickhouse-client, which is not a terminal, so every query below sets
-- chart_output = 'unicode' to get text. The SVG output and the refusals are in 01-chart.sh.
--
-- What to look at below:
--   1  a DateTime first column → a line chart, one series per value of the String column
--   2  a String first column → a bar chart
-- A numeric first column gives a scatter plot; chart_type = 'heatmap' with chart_x,
-- chart_series and chart_value draws tiles (both shown best as SVG).

DROP DATABASE IF EXISTS lab01;
CREATE DATABASE lab01;
USE lab01;

-- 24 hours of requests for three services; checkout gets slow between 14:00 and 16:00.
CREATE TABLE requests (t DateTime, service LowCardinality(String), ms Float64)
ENGINE = MergeTree ORDER BY (service, t);
INSERT INTO requests
SELECT toDateTime('2026-12-19 00:00:00') + intDiv(number, 3) * 30 AS t,
       ['cart', 'checkout', 'payment'][number % 3 + 1] AS service,
       20 + (cityHash64(number) % 30)
          + if(service = 'checkout' AND toHour(t) BETWEEN 14 AND 15, 180, 0)
          + if(service = 'payment', 15, 0) AS ms
FROM numbers(3 * 2880);

SELECT '1. p95 latency per 30 minutes, one line per service';
SELECT toStartOfInterval(t, INTERVAL 30 MINUTE) AS time, service, round(quantile(0.95)(ms)) AS p95_ms
FROM requests GROUP BY time, service ORDER BY time
FORMAT Chart SETTINGS chart_output = 'unicode', chart_text_width = 72, chart_text_height = 12;

SELECT '2. requests over 100 ms per service';
SELECT service, countIf(ms > 100) AS slow FROM requests GROUP BY service ORDER BY service
FORMAT Chart SETTINGS chart_output = 'unicode', chart_text_width = 60;
