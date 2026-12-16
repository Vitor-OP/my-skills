---
name: bq-slot-advisor
description: "Audits a project's SQL files against BigQuery slot-consumption best practices and proposes per-query optimizations ranked by impact. Use when the user wants to optimize BigQuery queries, reduce or lower BigQuery slot consumption, cut BigQuery cost, review SQL performance, audit a SQL codebase for slot/cost efficiency, identify expensive queries, or mentions BigQuery slot reservations. Triggers regardless of the language the request is asked in."
---

# BigQuery Slot Advisor

This skill audits every SQL file in the current repository against the BigQuery slot-consumption best practices, reports findings ranked by impact, and proposes optimizations. The exact file extensions and conventions (templating, ref resolution, model identification) are auto-detected per build framework — see Step 1. **Never rewrite files yourself — propose, let the user apply.**

**Language Instruction:** This skill file is written in English. Detect the language the user used to trigger the skill and translate every label, template, summary, announcement, and proposed snippet into that language before showing it to the user. Leave verbatim: SQL code, file paths, command syntax, rule IDs (e.g., `R01-SELECT-STAR`), and the names of CLI tools.

**Scope:** All SQL files in the repo, with extensions picked up per the loaded framework reference (`framework-dbt.md` → `.sql`; `framework-dataform.md` → `.sqlx` + `.sql`; `framework-raw-sql.md` → `.sql`). Templated files (Jinja, Dataform `${...}`) are audited in-place via the rules in each framework reference. **Out of scope:** SQL embedded inside Python (Airflow operators, BigQuery client calls) — flag these as skipped at the top of the report. Generated/vendored directories (`target/`, `dbt_packages/`, `node_modules/`, etc.) are excluded.

## Workflow

Copy this checklist into your response and check items off as you complete each step:

```
Audit Progress:
- [ ] Step 1: Load rules + detect framework + load matching framework reference
- [ ] Step 2: Discover files (per framework), classify Active vs Orphan, handle templating in-place, validate with user
- [ ] Step 3: Auto dry-run per file (gate templated files per framework reference)
- [ ] Step 4: Static audit per file against the rules list
- [ ] Step 5: Build table inventory from SQL/dbt/Dataform refs; split Owned (this project) vs External
- [ ] Step 6: Inspect each **Owned** table via `bq show` (size, partitioning, clustering)
- [ ] Step 7: Propose partition/cluster for **Owned** tables > 50 GB
- [ ] Step 8: Emit final report
- [ ] Step 9: Save to tmp/bq/ (with .gitignore guard)
- [ ] Step 10: Wrap up with top fixes
```

### Step 1: Load context and detect framework

1. Read `references/bq-slot-rules.md` — the rules list rulebook with before/after snippets.
2. **Defer** loading `references/table-layout-rules.md` until reaching Step 7 — skip entirely if Step 7 is skipped (no `bq` auth or no Owned candidates).
3. **Detect the build framework** and load the matching reference. This file becomes the source of truth for all framework-specific decisions in Steps 2–5 (file extensions, model identification, templating, dry-run gate, ref extraction, owned-project detection). Check in order:
   - `workflow_settings.yaml` OR `dataform.json` at repo root → load `references/framework-dataform.md`.
   - `dbt_project.yml` at repo root → load `references/framework-dbt.md`.
   - Otherwise → load `references/framework-raw-sql.md`.

   If BOTH dbt and Dataform are detected (rare, multi-team monorepo), **ask the user which framework to audit under** — do not assume. Templating and ref-resolution rules between the two are mutually exclusive.

### Step 2: Discover and classify SQL files

#### 2a. Find candidate files

Use the file-extension pattern from the loaded framework reference's **File extensions** section. Apply the generic excludes:

```bash
# Replace EXTENSIONS with the pattern from the loaded framework reference, e.g.:
#   dbt / raw-sql:  -name "*.sql"
#   Dataform:       \( -name "*.sqlx" -o -name "*.sql" \)
find . -type f EXTENSIONS \
  -not -path "./.git/*" \
  -not -path "*/node_modules/*" \
  -not -path "*/.venv/*" \
  -not -path "*/venv/*" \
  -not -path "*/dist/*" \
  -not -path "*/build/*" \
  -not -path "*/.tox/*" \
  -not -path "*/target/*" \
  -not -path "*/dbt_packages/*"
```

#### 2b. Classify each file as Active or Orphan

For each candidate file, check whether it is actually called by a scheduler, application, or build tool. A file is **Active** if at least one of:

- It is identified as a model by the loaded framework reference's **Model identification** section, OR
- Its basename is referenced from a non-SQL file:
  ```bash
  filename=$(basename path/to/file.sql)
  grep -rln "$filename" . \
    --include='*.py' --include='*.yaml' --include='*.yml' \
    --include='*.json' --include='*.sh' --include='*.tf' \
    --include='*.java' --include='*.kt' --include='*.scala' \
    --include='*.toml' --include='*.ini' --include='*.conf' \
    --exclude-dir=.git --exclude-dir=target --exclude-dir=dbt_packages
  ```

Otherwise mark it **Orphan** and record a one-line reason explaining what was checked and why it failed (e.g., *"not identified as a model by the loaded framework reference AND basename not referenced anywhere"*). This reason is shown next to the file in the discovery summary so the user can verify the heuristic.

Audit **both** Active and Orphan files, but in the final report (Step 8) show Active files first and tag Orphans clearly so the user can deprioritize them.

#### 2c. Handle templating in-place

Apply the **Templating** and **Skip blocks** rules from the loaded framework reference. Do **not** skip templated files — audit them in place.

General pattern (regardless of framework):

- Treat templating markers (Jinja `{{ }}` / `{% %}`, Dataform `${...}`) as opaque placeholders for table refs or values.
- For conditional blocks (`{% if %}`, `${when(...)}`), audit each branch's SQL on either side, not the templating syntax itself.
- When a finding could be a false positive caused by templating (per the framework reference's notes — e.g., dbt's `{{ dbt_utils.star(except=[…]) }}` expanding to explicit columns), say so on the finding itself (*"possible false positive — macro likely expands to explicit columns"*) rather than flagging confidently.
- If the framework reference declares **Skip blocks** (e.g., Dataform's `config { }`, `assertions { }`), strip those sections before applying SQL rules to the rest of the file.

#### 2d. Discovery summary

**Emit the formatted summary block below as plain chat text in your reply.** Tool output from `find` / `grep` does NOT count as showing the user — many UIs (Gemini CLI, Cursor, others) collapse or hide tool results behind a "show more" toggle. The summary must appear in your message body, not in a tool-result panel.

List every file under its category. For each Orphan, append the one-line reason recorded in 2b. Translate labels to the user's language per the Language Instruction.

```
─────────────────────────────────────
🔍 Discovery
─────────────────────────────────────
Files found: {n}

✅ Active ({n}):
  - {path/to/active1.sql}
  - {path/to/active2.sql}
  - …

❓ Orphan ({n}):
  - {path/to/orphan1.sql} — {reason}
  - {path/to/orphan2.sql} — {reason}
  - …
─────────────────────────────────────
```

If 0 files are in scope: STOP and tell the user the skill has nothing to audit.

#### 2e. Validate discovery with the user (gate)

**Precondition:** the formatted summary block from 2d must already be visible in your chat reply (not just in a tool result). If it isn't, go back to 2d and emit it now — the user cannot validate what they cannot see.

Then **pause and wait for confirmation**. Caller-detection is heuristic — the user may know about callers the grep missed (dynamic loads, scheduled queries in the BQ console, CI configs) or files they want excluded (one-shot migrations, test fixtures).

Ask:

> Does this look right? Reply **`go`** to proceed, or describe any corrections.

Parse the user's reply in free form (reclassify / skip / abort). Apply the amendments to the in-memory file lists. Record them in the final report header so the audit is reproducible — e.g., *"User overrides: reclassified `path/x.sql` as Active; skipped `path/y.sql`."*

Do not proceed to Step 3 until the user responds.

### Step 3: Detect the `bq` CLI and run dry-run

#### 3a. Detect state

```bash
if ! command -v bq >/dev/null 2>&1; then
  echo "bq_not_installed"
elif ! bq ls --max_results=1 >/dev/null 2>&1; then
  echo "bq_not_authenticated"
else
  echo "bq_ready"
fi
```

`bq_not_installed` and `bq_not_authenticated` are both treated as `bq_not_ready` for downstream steps — they only differ in what to propose to the user.

#### 3b. If `bq_not_installed` — propose the install

`bq` ships with the Google Cloud SDK. Point the user to the official install guide: https://cloud.google.com/sdk/docs/install. Do not run the install yourself — it needs sudo on some systems and an interactive `gcloud init` afterward. After install, the user still needs to authenticate (3c). Continue this run in static-only mode (3d).

#### 3c. If `bq_not_authenticated` — propose the auth flow

`bq` is installed but cannot list datasets. Propose:

```bash
gcloud auth login
gcloud auth application-default login   # required for bq dry-run + bq show in some setups
gcloud config set project <PROJECT_ID>   # the GCP project where the audited queries run
```

Continue this run in static-only mode (see 3d).

#### 3d. Static-only mode (when `bq_not_ready`)

Skip the rest of this step plus Steps 6 and 7. Add to the report header:

> Dry-run + table inspection skipped — `bq` CLI <not installed | not authenticated>. Static analysis only.

Static analysis (Step 4) still runs on every file. Proceed to Step 4.

#### 3e. If `bq_ready` — pre-check each file before dry-run

`bq query --dry_run` parses SQL as-is and cannot resolve template macros — it would always fail on templated files. Apply the **Dry-run gate** rules from the loaded framework reference to decide per file:

| File condition (per framework reference) | Dry-run? | Tag in report |
|---|---|---|
| Framework says skip (e.g., dbt model, Dataform `.sqlx`, any file with templating markers) | **Skip** | Use the exact tag from the framework reference |
| Plain raw SQL (framework says attempt) | **Attempt** | Record bytes or the error |

For files that pass the pre-check, run (read SQL from stdin to avoid shell-quoting hazards on queries containing single quotes, `$`, or backticks):

```bash
bq query --use_legacy_sql=false --dry_run --format=json \
  < path/to/file.sql 2>/dev/null
```

Parse `.statistics.totalBytesProcessed` from the JSON. On error (missing table, syntax, permissions, etc.), record the file as `dry-run error: <one-line reason>` and continue with the static audit for that file.

Do not block on dry-run errors. Static analysis still runs for every file regardless of dry-run outcome.

### Step 4: Static audit per file

For each audited file, apply the rules list from `references/bq-slot-rules.md`. For every match, record:

- The rule ID (e.g., `R01-SELECT-STAR`)
- Impact tier: 🔴 high · 🟡 medium · 🟢 low (taken from the rulebook)
- The offending line number(s)
- A short before/after snippet (use the rulebook template, adapted to the actual code)
- A one-line rationale tied to the rule

Be conservative: flag a rule only when you can point to a concrete line, not on suspicion. False positives waste the user's review time.

### Step 5: Build the table inventory

Extract every table referenced by the in-scope SQL files, then split into Owned (tables in this project's BQ project) vs External. Steps 6–7 operate on Owned only.

#### 5a. Extract refs

Use the **Ref extraction** priority order from the loaded framework reference. The general layered approach (the framework reference customizes each tier's specifics):

1. **Dry-run output from Step 3e** — for files where `bq query --dry_run` succeeded, parse `.statistics.query.referencedTables[]`. BigQuery already resolved every ref; no further parsing needed.
2. **Compile output** — if the framework's compile artifacts exist (per the framework reference: dbt's `target/manifest.json` + `target/compiled/`, Dataform's `compiled.json` from `dataform compile --json`), prefer them over regex. Refs are already resolved by the build tool.
3. **Regex fallback** — apply the patterns specified by the framework reference and resolve refs per its instructions (e.g., `profiles.yml` for dbt, `workflow_settings.yaml` for Dataform).

Mark refs that can't be resolved as **unresolved** and list them in the final report.

Dedupe the union case-insensitively (BQ is case-insensitive on dataset/table). Tag each table with its in-scope call count — used to prioritize Step 7.

#### 5b. Detect the owned project(s)

Stop at the first signal that resolves unambiguously:

1. **Framework-native signal** — from the loaded framework reference's **Owned-project detection** section (e.g., dbt's `dbt_project.yml` / `profiles.yml`, Dataform's `workflow_settings.yaml`).
2. **Terraform `*.tf`** → `provider "google" { project = "..." }` or `google_bigquery_dataset { project = "..." }`.
3. **Service-catalog `identity.yml`** → listed GCP project(s).
4. **`.envrc`, `terraform.tfvars`, `.env.*`** → `PROJECT_ID`, `GCP_PROJECT`, `GOOGLE_CLOUD_PROJECT`.
5. **Fallback:** ask the user — *"Which GCP project(s) does this app own?"*

#### 5c. Split and route

- `project_id ∈ owned_projects` → **Owned** → goes to Step 6.
- Otherwise → **External** → listed once in the final report under *"Source tables (external — not inspected)"*; no `bq show`, no layout recommendation. The audited team doesn't have `ALTER` / `CREATE` / `DROP` rights on these.

If the Owned inventory is empty: skip Steps 6 and 7.

### Step 6: Inspect table physical layout

Requires `bq_ready` from Step 3. If `bq_not_ready` (CLI missing or not authenticated): skip Steps 6 and 7 entirely — the static-only mode header from Step 3d already covers the reason for the user.

Only process entries from the **Owned** bucket of the inventory (Step 5c). External tables are skipped here entirely — no `bq show` call. For each Owned entry:

```bash
bq show --format=prettyjson PROJECT:DATASET.TABLE 2>/dev/null
```

(Note: `bq show` uses `:` between project and dataset, not `.`.)

Parse from the returned JSON:
- `.numBytes` → table size (convert to GB).
- `.timePartitioning` → `{ type, field, expirationMs }` if time-partitioned.
- `.rangePartitioning` → if integer-range partitioned.
- `.clustering.fields` → ordered list of clustering columns.
- `.schema.fields[]` → all columns and types (used in Step 7 to find partition/cluster candidates).

Skip with a one-line note any table that errors (`Not found`, permission denied, etc.). Do not block.

Build a per-table record: FQN, `size_gb`, `partitioned_by`, `clustered_by`, `candidate_date_columns`, `candidate_id_columns`.

### Step 7: Propose partitioning/clustering (tables > 50 GB)

Apply the decision tree in `references/table-layout-rules.md` to every **Owned** inventory entry with **`size_gb > 50`**. Skip the rest silently — small tables can benefit too but the payoff/risk ratio rarely justifies proposing churn unless the user asks.

External tables (Step 5c) are **never** proposed against — the audited team does not own them and cannot `ALTER` / re-create them. Surface them in the report only.

For each candidate:

1. **Decide** using the reference's decision tree:
   - Already partitioned correctly AND clustered → mark `🟢 OK`, skip.
   - Unpartitioned → propose a partition column.
   - Partitioned but unclustered → propose 1–4 clustering keys.
   - Wrongly partitioned (partition column never used in WHERE) → propose switching.

2. **Drive column choice from real query usage.** For each candidate table, scan the in-scope SQL files that reference it and extract:
   - Columns in `WHERE col = ...`, `WHERE col IN (...)`, `WHERE col >= ...` → candidates for partitioning (if `DATE`/`TIMESTAMP`) and for the leading cluster key.
   - Columns in `JOIN ... ON t.col = ...` → strong cluster-key candidates.
   - Columns in `GROUP BY col` → secondary cluster-key candidates.

   Never recommend a partition or cluster column that the queries don't actually filter on or join against.

3. **Emit one recommendation block per candidate** using the output format defined at the bottom of `references/table-layout-rules.md` (current layout, proposed layout, scan-reduction tier, caveats, migration sketch reference).

Collected recommendations are rendered in Step 8 under the "Table layout recommendations" section.

### Step 8: Final report

ALWAYS use this exact template structure. The summary table goes first so the user can triage without scrolling:

```markdown
# BigQuery Slot Audit — <repo name>

> Dry-run: <enabled | skipped: reason> · Files audited: <n> · Tables inspected: <n> · Findings: 🔴 <n> 🟡 <n> 🟢 <n>

## 📊 Summary (sorted by impact)

| File | Bytes (dry-run) | 🔴 | 🟡 | 🟢 | Notes |
|------|-----------------|----|----|----|-------|
| path/to/heavy.sql | 1.2 TB | 3 | 2 | 1 | … |
| …    | …    | …  | …  | …  | …     |

## 🧱 Table layout recommendations (tables > 50 GB)

Skip this section entirely if Step 6 was skipped (no `bq` auth) or the inventory was empty. Otherwise emit one block per candidate using the format in `references/table-layout-rules.md` § Output format. Example:

### `proj.ds.events` — 142 GB

**Current:** no partitioning · no clustering
**Proposed:** `PARTITION BY DATE(event_ts) CLUSTER BY customer_id, country`
**Expected scan reduction:** 🔴 large — 4 of 5 callers filter on `event_ts`.
**Caveats:** Migration is not zero-downtime; 2 dbt models + 1 dashboard reference this table.
**Migration sketch:** see `references/table-layout-rules.md` § Backfilling.

If any inventory refs were unresolved (Step 5), list them under a sub-bullet `**Unresolved refs:**` so the user knows what was not inspected.

## 🌐 Source tables (external — not inspected)

Tables referenced by the project but stored in **other GCP projects** the audited team does not own. Listed here for awareness only; layout changes on these are out of scope.

- `vendor_proj.raw.events` — referenced by 3 queries.
- `partner_proj.public.transactions` — referenced by 1 query.
- …

Skip this section entirely if all referenced tables are Owned.

## 🔧 Per-file findings

### `path/to/heavy.sql` — _Active_

- 🔴 **R01-SELECT-STAR** (line 12) — `SELECT *` on a wide table.
  - ❌ Before: `SELECT * FROM dataset.events WHERE …`
  - ✅ After:  `SELECT user_id, event_ts, event_type FROM dataset.events WHERE …`
  - Why: full column scan even with `LIMIT`. See rule R01.
- 🟡 **R09-ORDER-BY-LAST** (line 48) — `ORDER BY` inside a subquery.
- …

### `path/to/orphan_migration.sql` — _Orphan (no caller detected)_
…

## 🧪 Verify a proposed change (dev safety net)

Before applying any rewrite or table-layout change in production, verify equivalence in dev. Skip this section if the audit produced zero findings.

1. **Refresh the dev target table using the OLD query** to establish a ground-truth baseline.
2. **Materialize the NEW (optimized) query as a temp table.**
3. **Diff** — run the symmetric-difference query below. **Zero rows = equivalent.**

```sql
-- 1) Baseline: refresh the dev table using the OLD (original) query
CREATE OR REPLACE TABLE `dev_proj.ds.existing_table` AS
<original query>;

-- 2) Optimized: materialize the NEW query as a temp table
CREATE TEMP TABLE new_result AS
<optimized query>;

-- 3a) Quick sanity check on row counts
SELECT
  (SELECT COUNT(*) FROM `dev_proj.ds.existing_table`) AS old_count,
  (SELECT COUNT(*) FROM new_result)                   AS new_count;

-- 3b) Symmetric diff — 0 rows means the two queries are equivalent
SELECT 'in_old_only' AS source, *
FROM (
  SELECT * FROM `dev_proj.ds.existing_table`
  EXCEPT ALL
  SELECT * FROM new_result
)
UNION ALL
SELECT 'in_new_only' AS source, *
FROM (
  SELECT * FROM new_result
  EXCEPT ALL
  SELECT * FROM `dev_proj.ds.existing_table`
);
```

**Caveats:**
- `EXCEPT ALL` is **positional** — both sides must project columns in the same order and type. If the rewrite reorders columns, align both sides with an explicit `SELECT col1, col2, ...` projection.
- `EXCEPT ALL` preserves duplicate counts — if the old query returns a row twice and the new returns it three times, the diff catches it. Use `EXCEPT DISTINCT` only if you don't care about row multiplicities.
- For **intentionally approximate** rewrites (R20-APPROX-COUNT-DISTINCT, R22-APPROX-QUANTILES, R23 JS-UDF edge cases), a non-zero diff is expected. Validate it stays within the documented error bound (HLL ~1%; quantiles within bucket boundaries).
- Run on a representative partition (e.g., last 7 days) rather than the full table — the verification itself should stay cheap.

### Step 9: Output & persistence

**By default: print the report inline AND save it to disk.** Both happen on every run unless the user explicitly opts out.

**Opt-out detection (semantic).** If the user signals — in any language — that they do not want a file written, skip the save step.

**Otherwise, ensure persistence using the following declarative rules:**

1. **Protect the temporary directory:** Ensure that the `tmp/` directory is ignored by Git. If `tmp/` is not already covered by the repository's `.gitignore` file, append `tmp/` to it to prevent accidental commits of generated reports. Do not prompt the user for permission to do this, but notify them if you modified `.gitignore`.
2. **Save the report:** Save the generated Markdown report to a file inside the `tmp/bq/` directory. Create the directory if it does not exist. Use a filename like `tmp/bq/slot-audit_<YYYY-MM-DD>.md`. Handle name collisions gracefully (e.g., append `-2`).
3. **Confirm execution:** Emit a single confirmation line in the user's language (e.g., `💾 Report saved: tmp/bq/slot-audit_<date>.md`). Add a second line if you had to update `.gitignore`.

### Step 10: Wrap up

End with one short paragraph: total findings per tier across the audit, the top 3 files to fix first (by combined impact), and the count of table layout proposals (if any). The "propose only, never rewrite" rule is already stated in the intro and the Rules section — do not repeat it here.

## Rules

- **Never rewrite or edit SQL files** (`.sql`, `.sqlx`). Propose diffs in the report; the user applies them.
- **Never invoke real BigQuery jobs.** Only `bq query --dry_run` and read-only inspection (`bq show`, `bq ls`) are allowed, and only when `bq` is already authenticated. No `bq query` without `--dry_run`. No `bq cp`, `bq load`, `bq rm`, `bq update`. Migration sketches in Step 7 are proposals only — never execute them, never write `CREATE/DROP/ALTER` DDL to the warehouse.
- **Do not skip templated files.** Apply the loaded framework reference's templating rules — treat markers as opaque placeholders, audit each branch of conditionals, and flag macro-driven false positives (e.g., dbt's `dbt_utils.star`, Dataform's `${when(...)}`).
- **Classify each file as Active or Orphan** (Step 2). Audit both, but prioritize Active in the report; Orphans (no detected caller) are likely one-shot migrations or dead code and deserve lower urgency.
- **Do not invent slot numbers.** Use `totalBytesProcessed` from dry-run when available, qualitative tier (🔴/🟡/🟢) otherwise — never fabricate slot-ms or euro figures.
- **Recurring audits (optional, project team's call):** projects that want a weekly hygiene check can schedule `/bq-slot-advisor` as a recurring agent task. Suggest it once at the end of the report only if the audit found ≥3 🔴 findings; do not configure it unilaterally.
