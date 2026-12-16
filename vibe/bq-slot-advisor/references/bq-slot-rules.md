# BigQuery Slot-Consumption Rulebook

Reference loaded on-demand by `SKILL.md` (Step 4). Each rule has: ID, impact tier, one-line rationale, ❌ before / ✅ after snippet.

Impact tiers:
- 🔴 **High** — typically multiplies bytes scanned or slot-ms (full column scans, full table scans, Cartesian products).
- 🟡 **Medium** — meaningful overhead, but bounded (sort timing, JOIN order, CTE re-eval).
- 🟢 **Low** — minor polish or future-proofing (constraints, type choice on small joins).

Source: official BigQuery docs (`best-practices-performance-patterns`, `best-practices-performance-overview`) + the partition/cluster recommendations blog.

---

## Diagnostics → Rule mapping

When auditing an existing workload, start from a measured signal and map to candidate rules. Find signals in `INFORMATION_SCHEMA.JOBS*` and `query_info.performance_insights`.

| Signal | Likely rules |
|---|---|
| `total_slot_ms` outlier vs. peers | R01, R02, R06, R07, R20, R22 |
| `total_bytes_processed` outlier | R01, R02, R04, R05, R07 |
| `performance_insights.slot_contention` | cut work first: R02, R06, R07, R20, R22 — then capacity |
| `performance_insights.partition_skew` | R06, R10, R11 (skewed join key) |
| `performance_insights.insufficient_shuffle_quota` | R06, R20 |
| `performance_insights.high_cardinality_join` | R06, R11 |
| `shuffle_output_bytes_spilled_to_disk > 0` | R06, R20, R22 |
| Long `Wait ms` in stage view | capacity issue, not query-shape — out of scope for this rulebook |
| `COUNT(DISTINCT col)` on high-cardinality col | R20 |
| `NTILE(...) OVER (ORDER BY ...)` + "Resources exceeded" | R22 |
| `REGEXP_CONTAINS` with simple substring | R21 |
| `JSON_EXTRACT` on a STRING column | R24 |
| `LANGUAGE js` UDF on millions of rows | R23 |
| Identical query re-run, still consuming slots | R08 |

---

## A. Reduce data scanned

### R01-SELECT-STAR — 🔴 High
Avoid `SELECT *`. BigQuery scans every projected column even when `LIMIT` is applied.

```sql
-- ❌
SELECT * FROM `proj.ds.events` WHERE event_date = CURRENT_DATE() LIMIT 100;

-- ✅
SELECT user_id, event_ts, event_type
FROM `proj.ds.events`
WHERE event_date = CURRENT_DATE()
LIMIT 100;
```

### R02-PARTITION-PRUNING — 🔴 High
On partitioned tables, always filter on the partition column (or `_PARTITIONTIME` / `_PARTITIONDATE`) with a **literal or known-constant** expression. Functions wrapping the partition column on the left side defeat pruning.

```sql
-- ❌  function on partition column blocks pruning
SELECT user_id FROM `proj.ds.events`
WHERE DATE(event_ts) = '2026-05-29';

-- ✅
SELECT user_id FROM `proj.ds.events`
WHERE event_ts >= TIMESTAMP('2026-05-29')
  AND event_ts <  TIMESTAMP('2026-05-30');
```

### R03-WHERE-EARLY — 🔴 High
Apply `WHERE` on `BOOL`, `INT64`, `FLOAT64`, `DATE` columns **before** joins. Filter pushes down only when the predicate sits on the source table, not on the join output.

```sql
-- ❌
SELECT o.id, c.country
FROM `proj.ds.orders` o
JOIN `proj.ds.customers` c USING(customer_id)
WHERE o.status = 'PAID';

-- ✅
SELECT o.id, c.country
FROM (SELECT id, customer_id FROM `proj.ds.orders` WHERE status = 'PAID') o
JOIN `proj.ds.customers` c USING(customer_id);
```

### R04-WILDCARD-PREFIX — 🟡 Medium
Wildcard tables (`*`) scan every matching table. Use the longest possible prefix.

```sql
-- ❌  scans all gsod* tables
SELECT MAX(temp) FROM `bigquery-public-data.noaa_gsod.gsod*`;

-- ✅  scans only 1994
SELECT MAX(temp) FROM `bigquery-public-data.noaa_gsod.gsod194*`;
```

### R05-DATE-SHARDED-TABLES — 🟡 Medium
Replace date-sharded tables (`events_20260529`, `events_20260530`, …) with a single time-partitioned table. Sharded tables incur per-shard schema/permission overhead.

```sql
-- ❌ querying many sharded tables via wildcard
SELECT * FROM `proj.ds.events_2026*`;

-- ✅ time-partitioned single table
SELECT event_date, user_id, event_type FROM `proj.ds.events`
WHERE event_date BETWEEN '2026-01-01' AND '2026-12-31';
```

### R06-PRE-AGGREGATE — 🔴 High
Aggregate the larger side **before** joining to reduce the join input.

```sql
-- ❌
SELECT u.country, SUM(o.amount)
FROM `proj.ds.orders` o
JOIN `proj.ds.users` u USING(user_id)
GROUP BY u.country;

-- ✅
SELECT u.country, agg.total
FROM (
  SELECT user_id, SUM(amount) AS total
  FROM `proj.ds.orders`
  GROUP BY user_id
) agg
JOIN `proj.ds.users` u USING(user_id);
```

### R07-CLUSTER-FILTER — 🔴 High
On clustered tables, filter on the **leading** cluster keys with equality or range predicates so BigQuery can prune blocks. Cluster pruning operates on top of partition pruning (R02) and can cut bytes read by 10–100× on selective filters. As with R02, wrapping the cluster column in a function defeats pruning.

```sql
-- table clustered by (country, event_date, user_id)

-- ❌  filter skips the leading cluster key
SELECT user_id FROM `proj.ds.events`
WHERE event_date = '2026-05-29';

-- ❌  function wrap on the leading cluster key
SELECT user_id FROM `proj.ds.events`
WHERE UPPER(country) = 'FR' AND event_date = '2026-05-29';

-- ✅  filters apply in cluster-key order, no function wrap
SELECT user_id FROM `proj.ds.events`
WHERE country = 'FR'
  AND event_date = '2026-05-29';
```

Verify pruning via the query plan's "Bytes read by clustering" diagnostic, or compare `total_bytes_processed` with and without the cluster predicate.

### R08-QUERY-CACHE — 🟡 Medium
BigQuery serves identical queries from cache for up to 24h at **zero slot cost and zero bytes billed** — provided the query text is byte-identical and base tables are unchanged. Inline non-deterministic functions (`CURRENT_TIMESTAMP()`, `CURRENT_DATE()`, `RAND()`, `SESSION_USER()`) defeat the cache: either the query text differs on each invocation, or BigQuery marks the query non-cacheable.

```sql
-- ❌  CURRENT_TIMESTAMP() prevents caching — every call is a fresh slot bill
SELECT COUNT(*) FROM `proj.ds.events`
WHERE event_ts >= TIMESTAMP_SUB(CURRENT_TIMESTAMP(), INTERVAL 1 HOUR);

-- ✅  pass start_ts as a query parameter from the caller — same query text → cache hit
SELECT COUNT(*) FROM `proj.ds.events`
WHERE event_ts >= @start_ts;
```

Highest-leverage on dashboards and scheduled reports that re-run identical aggregates within the cache window. Verify cache hits via `cache_hit = TRUE` in `INFORMATION_SCHEMA.JOBS_BY_PROJECT`.

---

## B. Optimize query operations

### R09-ORDER-BY-LAST — 🟡 Medium
`ORDER BY` only in the outermost query (or in window functions). Sorting inside subqueries is discarded by the next operator and wastes slot-ms.

```sql
-- ❌
SELECT a, b FROM (
  SELECT a, b FROM `proj.ds.t` ORDER BY a
) WHERE b > 0;

-- ✅
SELECT a, b
FROM `proj.ds.t`
WHERE b > 0
ORDER BY a;
```

### R10-WINDOW-OVER-SELFJOIN — 🟡 Medium
Replace self-joins for row-relative comparisons with a window function — avoids the row multiplication of a self-join.

```sql
-- ❌
SELECT a.id, a.ts, MIN(b.ts) AS next_ts
FROM `proj.ds.t` a
JOIN `proj.ds.t` b ON a.user_id = b.user_id AND b.ts > a.ts
GROUP BY a.id, a.ts;

-- ✅
SELECT id, ts,
       LEAD(ts) OVER (PARTITION BY user_id ORDER BY ts) AS next_ts
FROM `proj.ds.t`;
```

### R11-JOIN-LARGEST-FIRST — 🟡 Medium
In a multi-way join, put the largest table on the **left**. BigQuery broadcasts the smaller side, which is cheaper when the broadcast side is genuinely small.

```sql
-- ❌  small table on left, large on right
SELECT *
FROM `proj.ds.countries` c
JOIN `proj.ds.events`    e ON e.country = c.code;

-- ✅
SELECT *
FROM `proj.ds.events`    e
JOIN `proj.ds.countries` c ON e.country = c.code;
```

### R12-INT64-JOIN-KEYS — 🟢 Low
On hot join paths, prefer `INT64` keys over `STRING`. Per the official docs: *"using INT64 data types in joins is cheaper and more efficient than using STRING data types."* On low-volume joins the win is negligible; don't bend schemas for it.

### R13-REPEATED-JOIN — 🟡 Medium
If the same join appears in multiple consecutive queries, materialize its result into a destination table once and reuse.

---

## C. Reduce output

### R14-MATERIALIZE-LARGE — 🟡 Medium
If a result exceeds ~10 GB compressed, write it to a destination table (`CREATE TABLE … AS SELECT`) instead of returning it inline.

**Break-even:** materialization itself consumes slot-ms + storage. Wins when (a) the result is consumed ≥ 2× downstream, or (b) inline return would otherwise fail / timeout. One-shot exploratory queries should stream, not materialize.

### R15-LIMIT-WITH-ORDER — 🟡 Medium
`ORDER BY` without `LIMIT` sorts the full result. If you only need top-N, add `LIMIT`.

```sql
-- ❌
SELECT user_id, score FROM `proj.ds.scores` ORDER BY score DESC;

-- ✅
SELECT user_id, score FROM `proj.ds.scores` ORDER BY score DESC LIMIT 100;
```

---

## D. Anti-patterns

### R16-NO-CROSS-JOIN — 🔴 High
Reject `CROSS JOIN` and implicit Cartesian products. Pre-aggregate or use a window function instead.

```sql
-- ❌
SELECT a.*, b.*
FROM `proj.ds.users` a
CROSS JOIN `proj.ds.products` b;

-- ✅  if you need pairwise scoring, aggregate first or use UNNEST/ARRAY_AGG
```

### R17-BATCH-DML — 🔴 High
BigQuery is OLAP, not OLTP. Single-row `UPDATE`/`INSERT`/`DELETE` in a loop is an anti-pattern — batch them.

```sql
-- ❌  one statement per row
UPDATE `proj.ds.t` SET status = 'X' WHERE id = 1;
UPDATE `proj.ds.t` SET status = 'X' WHERE id = 2;
-- …

-- ✅  one batched statement
UPDATE `proj.ds.t` SET status = 'X' WHERE id IN UNNEST([1, 2, 3, …]);
```

### R18-REPEAT-TRANSFORMS — 🟡 Medium
Don't recompute the same `TRIM` / `REGEXP_REPLACE` / `LOWER` per query. Materialize the cleaned column once.

---

## E. Supporting tactics

### R19-MATERIALIZED-VIEWS — 🟡 Medium
For high-frequency repeated queries on the same base table, create a `MATERIALIZED VIEW`. BigQuery serves matching queries from the cached MV transparently.

```sql
CREATE MATERIALIZED VIEW `proj.ds.daily_revenue_mv` AS
SELECT DATE(event_ts) AS day, SUM(amount) AS revenue
FROM `proj.ds.events`
GROUP BY day;
```

**Break-even:** MVs cost storage + auto-refresh slot-ms on every base-table change. Net win only when `hit_count × saved_slot_ms_per_hit  >  refresh_slot_ms + storage_cost`. Audit hit rate quarterly via `INFORMATION_SCHEMA.MATERIALIZED_VIEW_REFRESH_HISTORY`; drop MVs with low hit rate or rapidly churning base tables (the refresh cost will outrun the savings).

---

## F. Function-level slot pitfalls

### R20-APPROX-COUNT-DISTINCT — 🔴 High
Replace `COUNT(DISTINCT x)` with `APPROX_COUNT_DISTINCT(x)` unless exact counts are contractually required (audit, financial reporting). Exact distinct-counting forces every distinct value to be shuffled and held in memory across slots — slot-hours scale with cardinality. `APPROX_COUNT_DISTINCT` uses HyperLogLog++, ~99% accuracy, and in real workloads has cut slot consumption by **>90%** (e.g., 2000 → 135 slots on a 30-day distinct count).

```sql
-- ❌
SELECT DATE(event_ts) AS day, COUNT(DISTINCT user_id) AS daily_uniques
FROM `proj.ds.events`
WHERE event_ts >= TIMESTAMP('2026-01-01')
GROUP BY day;

-- ✅
SELECT DATE(event_ts) AS day, APPROX_COUNT_DISTINCT(user_id) AS daily_uniques
FROM `proj.ds.events`
WHERE event_ts >= TIMESTAMP('2026-01-01')
GROUP BY day;
```

For rolling / incremental distinct counts (last 7 / 30 / 90 days), build HLL sketches once then merge:

```sql
-- Pre-compute daily sketches
CREATE TABLE `proj.ds.user_sketches_daily` AS
SELECT DATE(event_ts) AS day, HLL_COUNT.INIT(user_id) AS sketch
FROM `proj.ds.events`
GROUP BY day;

-- Then query rolling windows cheaply
SELECT HLL_COUNT.MERGE(sketch) AS uniques_last_30d
FROM `proj.ds.user_sketches_daily`
WHERE day >= CURRENT_DATE() - 30;
```

**Break-even / safety:** HLL gives ~1% error. **Forbidden** for financial reporting, audit, regulatory KPIs, billing reconciliation, or any metric that gets multiplied downstream — the 1% error compounds. Safe for product analytics, A/B test sizing, dashboard headlines, capacity planning.

### R21-LIKE-OVER-REGEXP — 🟡 Medium
Replace `REGEXP_CONTAINS(s, 'foo')` with `s LIKE '%foo%'`, `STARTS_WITH`, `ENDS_WITH`, or `CONTAINS_SUBSTR` when the pattern has no character classes (`[abc]`), alternation (`a|b`), quantifiers (`*`/`+`/`?`), or anchors (`^`/`$`). The regex engine compiles per row per slot worker — measurable on string-heavy WHERE/JOIN paths.

```sql
-- ❌  regex when plain substring search would do
WHERE REGEXP_CONTAINS(url, 'checkout');

-- ✅
WHERE CONTAINS_SUBSTR(url, 'checkout');
-- or: WHERE url LIKE '%checkout%';

-- ✅  keep regex when you actually need its power
WHERE REGEXP_CONTAINS(referrer, '^https?://(www\\.)?example\\.com');
```

### R22-APPROX-QUANTILES — 🟡 Medium
Replace `NTILE(n) OVER (ORDER BY x)` with `APPROX_QUANTILES(x, n)` for percentile / decile / quartile bucketing. `NTILE` forces a global `ORDER BY` over the partition — single-slot bottleneck on large data, often the source of "Resources exceeded during query execution" errors. `APPROX_QUANTILES` distributes the computation across slots.

```sql
-- ❌  NTILE — global sort, single-slot bottleneck
SELECT user_id, NTILE(10) OVER (ORDER BY lifetime_value) AS decile
FROM `proj.ds.user_metrics`;

-- ✅  compute thresholds once, bucket with RANGE_BUCKET
WITH thresholds AS (
  SELECT APPROX_QUANTILES(lifetime_value, 10) AS q
  FROM `proj.ds.user_metrics`
)
SELECT u.user_id,
       RANGE_BUCKET(u.lifetime_value, (SELECT q FROM thresholds)) AS decile
FROM `proj.ds.user_metrics` u;
```

### R23-SQL-UDF-OVER-JS — 🟡 Medium
Port JavaScript UDFs to SQL UDFs whenever the logic is expressible in SQL. Each JS UDF call spawns a V8 subprocess on the slot worker — context-switch + per-row serialization overhead. SQL UDFs participate in the planner's normal optimization (inlining, predicate pushdown, expression folding) and have zero IPC cost. Keep JS UDFs only for genuinely non-SQL transformations.

```sql
-- ❌  JavaScript UDF for something SQL handles natively
CREATE TEMP FUNCTION extract_domain(url STRING)
RETURNS STRING
LANGUAGE js AS r"""
  return url.split('/')[2];
""";

SELECT extract_domain(url), COUNT(*) FROM `proj.ds.events` GROUP BY 1;

-- ✅  SQL UDF — optimizer-friendly, no subprocess
CREATE TEMP FUNCTION extract_domain(url STRING) AS (
  SPLIT(url, '/')[SAFE_OFFSET(2)]
);

SELECT extract_domain(url), COUNT(*) FROM `proj.ds.events` GROUP BY 1;
```

For logic shared across queries, create **persistent** UDFs in a shared dataset so the optimizer can reuse them.

### R24-NATIVE-JSON — 🟡 Medium
Use the native `JSON` data type plus `JSON_VALUE` (scalars) and `JSON_QUERY` (objects/arrays) instead of `JSON_EXTRACT` on a `STRING` column. `JSON_EXTRACT` is the legacy function — it parses stringified JSON on every row and supports no predicate pushdown. The native `JSON` type stores parsed JSON in columnar layout, enables predicate pushdown, and avoids per-row parse work.

```sql
-- ❌  legacy string-JSON, parses every row, no pushdown
SELECT user_id, JSON_EXTRACT(payload, '$.event.type') AS event_type
FROM `proj.ds.events_raw`         -- payload column is STRING
WHERE JSON_EXTRACT(payload, '$.event.type') = '"login"';

-- ✅  native JSON column + modern functions
SELECT user_id, JSON_VALUE(payload, '$.event.type') AS event_type
FROM `proj.ds.events`             -- payload column is JSON
WHERE JSON_VALUE(payload, '$.event.type') = 'login';
```

Migration: convert STRING-JSON columns to native JSON via `CREATE TABLE … AS SELECT SAFE.PARSE_JSON(payload) AS payload, …` and swap (same backfill-and-swap pattern as in `table-layout-rules.md` § Backfilling). Caveat: `SAFE.PARSE_JSON` returns `NULL` on malformed rows — verify the conversion before swapping.

**Break-even:** the one-time backfill scans the entire STRING-JSON column. Pays back fast on hot tables (queried daily) — typically within ~10–20 reads on a frequently filtered column. Skip on cold archive tables where the legacy `JSON_EXTRACT` cost is negligible.

---

## Tier assignment cheatsheet

When in doubt, downgrade rather than upgrade the tier:

- 🔴 **High** if the rule directly multiplies bytes scanned or row counts: R01, R02, R03, R06, R07, R16, R17, R20.
- 🟡 **Medium** for query-shape inefficiencies that the planner partially mitigates: R04, R05, R08, R09, R10, R11, R13, R14, R15, R18, R19, R21, R22, R23, R24.
- 🟢 **Low** for polish and future-proofing: R12.
