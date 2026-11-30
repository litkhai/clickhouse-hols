-- ClickHouse 26.11 — quotas over any profile event
--
--   CREATE QUOTA q FOR INTERVAL 1 hour MAX SelectedRows = 25000000 TO some_user
--
-- Before 26.11 a quota could limit only the fixed list of keys (queries, errors,
-- result_rows, read_rows, execution_time ...). Now the name after MAX can be any
-- profile event from system.events: SelectedRows, NetworkSendBytes,
-- OSCPUVirtualTimeMicroseconds ... The limits are stored in one Map column,
-- system.quota_limits.max_profile_events, and the usage in
-- system.quotas_usage.profile_events.
--
-- This file builds the data, the users and the quotas and shows how they are
-- stored. The queries that spend the quotas, and the refusals, are in
-- 02-profile-event-quotas.sh; it prints the usage after every run.
--
-- What to look at in the .sh output:
--   * a profile-event quota is not enforced while a query runs (as observed on
--     26.11.5.8): the run that crosses the limit still finishes, the next one
--     is refused;
--   * the classic read_rows quota is checked while the query runs, so the
--     query that crosses it is aborted part-way.

DROP DATABASE IF EXISTS lab02;
CREATE DATABASE lab02;

CREATE TABLE lab02.big (n UInt64, s String) ENGINE = MergeTree ORDER BY n;
INSERT INTO lab02.big SELECT number, toString(number) FROM numbers(10000000);

DROP USER IF EXISTS quota_rows;
DROP USER IF EXISTS quota_classic;
DROP USER IF EXISTS quota_net;
CREATE USER quota_rows    IDENTIFIED WITH no_password;
CREATE USER quota_classic IDENTIFIED WITH no_password;
CREATE USER quota_net     IDENTIFIED WITH no_password;
GRANT SELECT ON lab02.* TO quota_rows;
GRANT SELECT ON lab02.* TO quota_classic;
GRANT SELECT ON lab02.* TO quota_net;

-- Dropping and re-creating a quota resets its usage, so the lab can be re-run.
DROP QUOTA IF EXISTS q_rows;
DROP QUOTA IF EXISTS q_classic;
DROP QUOTA IF EXISTS q_net;

-- 25 million SelectedRows per hour. Each scan below reads 10 million.
CREATE QUOTA q_rows FOR INTERVAL 1 hour MAX SelectedRows = 25000000 TO quota_rows;

-- The same limit with the pre-26.11 key read_rows, for contrast.
CREATE QUOTA q_classic FOR INTERVAL 1 hour MAX read_rows = 25000000 TO quota_classic;

-- Two events at once, on a one-day interval. '100M' is accepted and stored as a number.
CREATE QUOTA q_net FOR INTERVAL 1 day
    MAX NetworkSendBytes = '100M', OSCPUVirtualTimeMicroseconds = 600000000 TO quota_net;

SELECT '════════ 1. How the quotas are stored ════════' AS section;

-- 100M became 100000000 (decimal, not 100 MiB).
SHOW CREATE QUOTA q_rows;
SHOW CREATE QUOTA q_classic;
SHOW CREATE QUOTA q_net;

-- The new keys live in the max_profile_events map; read_rows keeps its own column.
SELECT quota_name, duration, max_read_rows, max_profile_events
FROM system.quota_limits
WHERE quota_name IN ('q_rows', 'q_classic', 'q_net')
ORDER BY quota_name;

-- Usage is not listed until a user has spent something: system.quotas_usage is
-- empty here. The .sh prints it after every run (columns read_rows and the
-- profile_events map).
