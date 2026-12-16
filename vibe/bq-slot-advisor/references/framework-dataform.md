# Framework: Dataform

Reference loaded on-demand by `SKILL.md` Step 1 when `workflow_settings.yaml` or `dataform.json` is detected at the repo root.

## Detection
Signal: `workflow_settings.yaml` (current) or `dataform.json` (legacy) at the repo root.

## File extensions
`\( -name '*.sqlx' -o -name '*.sql' \)`

(`.sql` files are rare in Dataform projects but valid — they get the raw-SQL behavior; `.sqlx` files get the rules below.)

## Model identification
A file is a **Dataform model** if it lives under `definitions/` AND starts with a `config { type: "..." }` block.

Distinguish by `type`:
- `type: "table"` / `"view"` / `"incremental"` → model (primary audit target).
- `type: "operations"` → operation (audit, but tag as such — these are arbitrary SQL ops, not query results).
- `type: "assertion"` → validation query (audit, but be lenient on full-scan patterns — assertions are *supposed* to scan).

## Templating
Markers: `${...}` (JavaScript expressions, interpolated by the Dataform compiler).

- Treat `${ref(...)}`, `${self()}`, `${ctx.ref(...)}` as opaque placeholders for table refs.
- Treat `${when(cond, "sqlA", "sqlB")}` as a conditional — audit both SQL branches but flag findings as *"possible false positive — branch depends on JS runtime context"*.
- Treat helper calls like `${myHelper(arg)}` (defined in `includes/*.js`) as opaque expansions — cannot resolve without compiling.

## Skip blocks
**Strip these blocks before applying SQL rules** to the rest of the file:
- `config { ... }` at the top — Dataform metadata, not SQL.
- `assertions { ... }` — declarative validation declarations.

**Audit these as separate SQL units** (apply rules, but report findings under the parent file):
- `pre_operations { ... }`
- `post_operations { ... }`

## Dry-run gate
**Skip** every `.sqlx` file — `bq query --dry_run` cannot resolve `${...}` macros without Dataform compile.

Report tag: `dry-run skipped — Dataform .sqlx (would need 'dataform compile --json' to resolve macros)`.

**Suggest to the user:** run `dataform compile --json > compiled.json` to unlock dry-run coverage via the compiled SQL. Re-running the skill after compile gives full coverage.

Plain `.sql` files (rare in Dataform projects) follow the raw-SQL gate — attempt dry-run.

## Ref extraction
Priority order — fall through only when the previous tier doesn't apply:

1. **Dry-run output** (rare for `.sqlx`, normal for `.sql`): `.statistics.query.referencedTables[]`.
2. **`dataform compile --json` output** — if a `compiled.json` artifact exists, read:
   - `compiledGraph.tables[].target` / `compiledGraph.operations[].target` for the action's own FQN.
   - `compiledGraph.tables[].dependencyTargets[]` for its refs.
3. **Regex fallback:**
   ```bash
   grep -rhEo '\$\{ref\(\s*"[^"]+"(\s*,\s*"[^"]+")?\s*\)\}' --include='*.sqlx' .
   grep -rhEo '\$\{source\(\s*"[^"]+"\s*,\s*"[^"]+"\s*\)\}' --include='*.sqlx' .
   ```
   Resolve `${ref("name")}` against `workflow_settings.yaml` (`defaultProject` + `defaultDataset`/`defaultSchema`).
   Resolve `${ref("schema", "name")}` similarly with the explicit schema override.

Mark refs that can't be resolved as **unresolved** and surface them in the final report.

## Owned-project detection
- `workflow_settings.yaml` → `defaultProject:` field, OR
- `dataform.json` → `defaultDatabase:` field (legacy).
