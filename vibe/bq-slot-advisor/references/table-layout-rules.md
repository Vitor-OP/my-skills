# Table Layout Rules — Partitioning & Clustering

Reference loaded on-demand by `SKILL.md` (Step 7). Drives partition/cluster recommendations for large BigQuery tables in the inventory.

## Size cutoff

Default: **50 GB** of BigQuery storage (`numBytes / 1e9` from `bq show`).

Below ~10 GB the win from partitioning is marginal and the maintenance cost (DDL changes, backfills, downstream rebuilds) outweighs it. Above ~50 GB pruning gains compound quickly and unpartitioned scans become real money. The 50 GB line is pragmatic, not a BigQuery requirement — recommend changes only for tables above it unless the user asks otherwise.

## Decision tree

For each table > 50 GB:

1. **Already partitioned correctly AND clustered?** → 🟢 OK, skip.
2. **Unpartitioned?** → propose partition column (see column selection below). After partitioning, also propose clustering keys.
3. **Partitioned but unclustered?** → propose 1–4 clustering keys.
4. **Wrongly partitioned** (partition column not used in WHERE across queries that hit this table)? → propose switching to a column that *is* used.

## Column selection heuristics

### Partition column

Prefer in this order:
1. A `DATE`/`TIMESTAMP` column **already filtered** in ≥50% of queries that read this table.
2. A `DATE`/`TIMESTAMP` event-time column (names like `event_ts`, `event_date`, `created_at`, `occurred_at`).
3. An ingestion timestamp (`ingestion_ts`, `loaded_at`).
4. `_PARTITIONTIME` (ingestion-time pseudo-column) — last resort when there is no natural date column.

Avoid:
- Columns rarely or never used in WHERE filters — no pruning benefit.
- Skewed or mostly-NULL columns.
- Sub-day-granularity `DATETIME` columns when the use case is daily (use `DATE_TRUNC` to derive a clean partition column first).

### Clustering columns

Up to 4. Order matters — BigQuery clusters lexicographically, so put the **most-filtered and most-selective** column first. Prefer:
1. Equi-join keys against neighboring tables.
2. Columns in WHERE `=` predicates.
3. Categorical columns used in GROUP BY.

Avoid clustering on:
- The partition column (redundant).
- Unique-per-row identifiers (UUIDs) — no block-pruning benefit.
- More than 4 columns (BigQuery hard limit) — pick the 4 most useful.

## Migration sketch

The skill **proposes only** — never executes.

### Adding partitioning + clustering on a new table

```sql
CREATE TABLE `proj.ds.new_table`
PARTITION BY DATE(event_ts)
CLUSTER BY customer_id, country
AS
SELECT … FROM `proj.ds.source_table`;
```

### Backfilling an existing table

BigQuery cannot retroactively add partitioning or change a partition column. Migrate via swap:

```sql
-- 1) Build the new layout
CREATE TABLE `proj.ds.events_v2`
PARTITION BY DATE(event_ts)
CLUSTER BY customer_id, country
AS
SELECT * FROM `proj.ds.events`;

-- 2) Verify rowcount / sample
-- 3) Swap
DROP TABLE `proj.ds.events`;
ALTER TABLE `proj.ds.events_v2` RENAME TO events;

-- 4) Update downstream views, scheduled queries, dbt sources pointing at the table.
```

Always warn the user that:
- The migration is **not zero-downtime** unless they double-write during the cutover.
- Materialized views, scheduled queries, dashboards, and dbt sources pointing at the table will break until updated.
- Streaming inserts: pause inserters during the swap to avoid lost rows.

## Output format for recommendations

For each table > 50 GB with a recommendation, emit a block like:

```markdown
### `proj.ds.events` — 142 GB

**Current:** no partitioning · no clustering
**Proposed:** `PARTITION BY DATE(event_ts) CLUSTER BY customer_id, country`
**Expected scan reduction:** 🔴 large — 4 of 5 callers filter on `event_ts` (last 1–7 days); today they scan all 142 GB; partitioning should bring most queries below 1 GB.
**Caveats:** Migration is not zero-downtime; 2 dbt models + 1 Looker dashboard reference this table (caller-detection from Step 2).
**Migration sketch:** see this file § Backfilling an existing table.
```

Use 🔴/🟡/🟢 tiers for expected scan reduction the same way as per-query findings.
