# Framework: raw SQL (no build tool detected)

Reference loaded on-demand by `SKILL.md` Step 1 when neither dbt nor Dataform is detected.

## Detection
Fallback when `dbt_project.yml`, `workflow_settings.yaml`, and `dataform.json` are all absent at the repo root.

## File extensions
`-name '*.sql'`

## Model identification
No "model" concept. Every `.sql` file is audited equally; ranking falls back to dry-run bytes and rule density.

## Templating
None expected. Files should be pure SQL.

If a file unexpectedly contains `{{`, `{%`, or `${...}` markers, tag it `templating detected — framework auto-detection may have missed something; verify the repo layout`.

## Skip blocks
None.

## Dry-run gate
**Attempt** dry-run for every file.

Report tag on dry-run success: bytes processed; on failure: `dry-run error: <one-line reason>`.

## Ref extraction
Priority order — fall through only when the previous tier doesn't apply:

1. **Dry-run output** (`.statistics.query.referencedTables[]`).
2. **Regex fallback:**
   ```bash
   grep -rhEo '`[a-zA-Z_][a-zA-Z0-9_-]*\.[a-zA-Z_][a-zA-Z0-9_-]*\.[a-zA-Z_][a-zA-Z0-9_-]*`' --include='*.sql' .
   ```
   If a default project is known (e.g., from `.envrc`), also extract 2-part refs and qualify them:
   ```bash
   grep -rhEo '`[a-zA-Z_][a-zA-Z0-9_-]*\.[a-zA-Z_][a-zA-Z0-9_-]*`' --include='*.sql' .
   ```

Mark refs that can't be resolved as **unresolved**.

## Owned-project detection
Stop at the first signal that resolves unambiguously:

- Terraform `*.tf` → `provider "google" { project = "..." }` or `google_bigquery_dataset { project = "..." }`.
- Service-catalog `identity.yml` → listed GCP project(s).
- `.envrc`, `terraform.tfvars`, `.env.*` → `PROJECT_ID`, `GCP_PROJECT`, `GOOGLE_CLOUD_PROJECT` variables.
- Fallback: ask the user — *"Which GCP project(s) does this app own?"*
