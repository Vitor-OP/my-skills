# Framework: dbt

Reference loaded on-demand by `SKILL.md` Step 1 when `dbt_project.yml` is detected at the repo root.

## Detection
Signal: `dbt_project.yml` at the repo root.

## File extensions
`-name '*.sql'`

## Model identification
A file is a **dbt model** if `dbt_project.yml` exists AND the file sits under a path listed in the project's `model-paths` field (default: `models/`).

Files under `analyses/`, `tests/`, `macros/`, `snapshots/` are not models for audit-ranking purposes, but they still get audited.

## Templating
Markers: `{{ ... }}` and `{% ... %}` (Jinja).

- Treat `{{ ref(...) }}`, `{{ source(...) }}`, `{{ var(...) }}`, `{{ this }}` as opaque placeholders for table refs or values.
- For `{% if %}` / `{% for %}` blocks, audit the SQL on either side of the templating, not the templating syntax itself.
- **Common false-positive trap:** `{{ dbt_utils.star(except=[...]) }}` reads like `SELECT *` in source but expands to explicit columns. Flag findings as *"possible false positive — macro likely expands to explicit columns"* rather than confidently.

## Skip blocks
None. The entire file is SQL + Jinja.

## Dry-run gate
**Skip** every file that:
- Contains Jinja markers (`{{` or `{%`), OR
- Is a dbt model (per the path check above), even without visible Jinja.

Report tag: `dry-run skipped — dbt model (would need 'dbt compile' to resolve macros)`.

**Suggest to the user:** run `dbt compile` (or `dbt parse` — faster, no DB connection) to unlock dry-run coverage. Compiled SQL lands in `target/compiled/<project>/<path>.sql`. Re-running the skill after compile gives full coverage.

## Ref extraction
Priority order — fall through only when the previous tier doesn't apply:

1. **Dry-run output** (only when Step 3e succeeded for the file): `.statistics.query.referencedTables[]`.
2. **`target/manifest.json`** — if present, read each node's `depends_on.nodes` and resolve via `nodes[<id>].relation_name` for the physical FQN.
3. **`target/compiled/<project>/<path>.sql`** — if present for the file being audited, prefer it over the raw source. Refs are already resolved into backticked FQNs there.
4. **Regex fallback:**
   ```bash
   grep -rhEo "ref\(\s*['\"][^'\"]+['\"](\s*,\s*['\"][^'\"]+['\"])?\s*\)" --include='*.sql' .
   grep -rhEo "source\(\s*['\"][^'\"]+['\"]\s*,\s*['\"][^'\"]+['\"]\s*\)" --include='*.sql' .
   ```
   Resolve `ref('name')` / `ref('package', 'name')` against `profiles.yml` (active target's `project:` + `dataset:` / `schema:` plus any per-model schema override).
   Resolve `source('src', 'name')` against `models/**/sources.yml` (`database` / `schema` / `name`).

Mark refs that can't be resolved as **unresolved** and surface them in the final report.

## Owned-project detection
- `dbt_project.yml` → top-level `database:` field, OR
- `profiles.yml` → active target's `project:` field.
