---
name: git-report
description: "Generates a structured GitHub PR digest for a time window — what was delivered (functional summary), what shipped (merged PRs), what's in flight (open PRs), what deserves attention (risks, hotspots, direct pushes, stale branches). Covers PRs targeting protected branches (main/master, develop, release). Anonymous: never names authors. Triggers regardless of the language the request is asked in. Use when the user asks for a git report, PR digest, weekly recap, sprint summary, branch activity recap, or runs /git-report."
---

# Git Report Skill

Produce a structured digest of GitHub PRs merged or in flight against a project's protected branches (`main` or `master`, `develop`, `release`), scoped to a time window. The report opens with a **functional summary** (what was delivered for the business), then details merged PRs, in-flight PRs, points of attention, and concrete suggestions.

**Language Instruction:** This skill file is written in English. Detect the language the user used to trigger the skill and translate every heading, label, callout, narrative paragraph, table column header, status value, save-confirmation line, and any other fixed copy into that language before showing it to the user. Default to English if the user's language is unclear. **Leave verbatim:** file paths, branch names, tag names, commit SHAs, PR titles (exactly as they appear, only stripping `@mentions` and `Co-Authored-By:` lines), CLI command syntax, conventional-commit prefixes (`feat:`, `fix:`, etc.), script names, and section markers like `===MERGED===`.

## Hard Rules — read first

- **NEVER name people.** No author, reviewer, approver, mention. Identity fields are stripped by the fetch script via `jq`, but also strip any `@mention` from PR titles or descriptions before quoting.
- **NEVER push, commit, or modify refs.** This skill is read-only. No `gh pr create/update/close/merge`, no `gh issue create`, no `git push/commit/merge/rebase/reset/tag`.
- **Only PRs targeting `main` / `master` / `develop` / `release`** are reported. PRs to or from any other branch are dropped silently.
- **NEVER fabricate.** No numbers, themes, dates, or context that aren't in the fetched data.
- If the repo has zero PR activity in the window (no merged and no open PRs against protected branches), say so explicitly and stop.

## Workflow

Copy this checklist into your response and check items off as you complete each step. **Translate the checklist labels into the user's language per the Language Instruction.**

```
- [ ] Step 1: Resolve time window
- [ ] Step 2: Verify gh CLI is installed and authenticated
- [ ] Step 3: Fetch PR + branch + tag data via fetch-prs.sh
- [ ] Step 4: Classify and risk-scan
- [ ] Step 5: Render report
- [ ] Step 6: Save to tmp/git/ (with .gitignore guard)
```

### Step 1: Resolve the time window

Parse the user's phrasing into an absolute `SINCE` / `UNTIL` pair (ISO `YYYY-MM-DD`). Today's date is in the environment.

Match the **semantic intent** of the user's phrasing, regardless of the language used. The examples are illustrative — interpret equivalents in any language.

| Semantic intent | Resolution | Example phrasings (any language) |
|---|---|---|
| Last 7 days | `SINCE = today − 7d`, `UNTIL = today` | "last week" · "dernière semaine" · "última semana" · … |
| Last 30 days | `SINCE = today − 30d`, `UNTIL = today` | "last month" · "dernier mois" · … |
| Last sprint | Default 14 days; ask once if sprint length unknown | "last sprint" · "dernier sprint" · … |
| Since a specific date | `SINCE = <date>`, `UNTIL = today` | "since X" · "depuis X" · "desde X" · … |
| Between two dates | `SINCE = d1`, `UNTIL = d2` | "between A and B" · "entre A et B" · … |
| Nothing specified | Ask once, propose "last 7 days" as the default | — |

Echo the resolved window in one line **before** running anything else, in the user's language. English default: `📅 Period analyzed: YYYY-MM-DD → YYYY-MM-DD`.

### Step 2: Verify the `gh` CLI

This skill requires `gh` — there is no local-git fallback in this version.

```bash
command -v gh >/dev/null 2>&1 || { echo "missing"; }
gh auth status >/dev/null 2>&1 || { echo "unauthenticated"; }
```

- If `gh` is not installed: point the user to https://cli.github.com and stop.
- If `gh` is installed but unauthenticated: propose `gh auth login` and stop.

Both messages should be rendered in the user's language.

### Step 3: Fetch PR + branch + tag data

From the repo root (run the script from this skill's own directory — Vibe shows
it as the skill's base directory):

```bash
bash <skill-dir>/scripts/fetch-prs.sh "$SINCE" "$UNTIL"
```

The script is strictly read-only and emits **seven sections** separated by `===NAME===` markers:

| Section | Content |
|---|---|
| `REPO_INFO` | `{web_url, default_branch}` — used to construct clickable links in the rendered report. |
| `MERGED` | JSON array of PRs whose `merged_at` falls inside the window (i.e. actually delivered in the period). Each PR carries `web_url`. Identity fields stripped. |
| `OPEN` | JSON array of currently-open PRs (any age). Each PR carries `web_url`. Identity fields stripped. |
| `CHANGED_FILES` | Per-merged-PR file lists, one line each: `PR<TAB>number<TAB>file1,file2,...` |
| `BRANCHES` | All branches with `name`, `protected`, `last_commit_date`, `web_url`. |
| `PROTECTED_COMMITS` | Commits on `main`/`master`/`develop`/`release` in the window, with `parent_count` and `web_url` (used for direct-push detection + links). |
| `LAST_PROD_TAG` | `{name, date, web_url}` of the most recent tag whose name excludes `[-.](rc\|alpha\|beta\|pre\|snapshot\|dev)`. `{}` if none. |

### Step 4: Classify and risk-scan

All logic is model-side — no extra shell.

#### 4a. Filter PRs to protected target branches

Drop every PR whose `target_branch` does NOT match `^(main|master|develop|release)$`. The rest of Step 4 operates on the filtered set.

#### 4b. Classify each merged PR

- **Type** from the title prefix (conventional commits): `feat:` → feature, `fix:` → fix, `refactor:` → refactor, `chore:` → chore, `docs:` → docs, anything else → `other`.
- **Breaking** if the title matches `^[a-z]+(\([^)]+\))?!:` OR any label contains `breaking`.
- **Revert** if the title starts with `revert` (case-insensitive).
- **Hotfix** if the title starts with `hotfix` OR any label contains `hotfix`.
- **Missing description** if `description` is null, empty, or whitespace-only (< 10 non-whitespace chars).

#### 4c. Risk-scan via CHANGED_FILES

For each merged PR, check its file paths against these regexes:

- **Infra / migrations:** `Dockerfile`, `*.tf`, `terragrunt.hcl`, `.github/workflows/`, `migrations/`, `alembic/versions/`, `dbt_project.yml`, `schema.yml`.
- **Dependencies:** `pyproject.toml`, `requirements*.txt`, `package*.json`, `poetry.lock`, `uv.lock`, `Cargo.toml`, `Cargo.lock`, `go.mod`, `go.sum`, `Gemfile`, `Gemfile.lock`.

#### 4d. Hotspots

Aggregate file paths across all merged PR file lists. Files appearing in **≥ 3 distinct PRs** → hotspot.

**Exclude sync-merge PRs from the aggregation.** A protected-branch sync (e.g. `develop → main`, `main → develop`, "strategic ours merge", "resolve merge conflicts between develop and main") drags in every file from every prior PR and silently inflates every hotspot. Mark a PR as a sync-merge when:

- the title (case-insensitive) matches one of `^develop$`, `^merge\b`, `\bsync\b.*\b(develop|main|master)\b`, `\bours merge\b`, `\bresolve.*conflicts?\b`, `^chore: declare (develop|main) ahead`; OR
- the PR targets `main`/`master` and its source branch is `develop` (or vice-versa).

Drop sync-merge PRs from the hotspot aggregation (and note in the "Period summary" that they were excluded). They still appear in the Delivered list — only the hotspot signal is filtered.

#### 4e. Direct pushes to protected branches

Collect every `PROTECTED_COMMITS` row where `parent_count == 1` (non-merge commit). Cross-reference each row's `sha` against the union of two fields from every merged PR in the full `MERGED` JSON (not just the filtered set):

- `merge_commit_sha` — the commit that lands on the base branch when GitHub merges the PR. This covers merge commits, squash merges, and rebase merges alike (for rebase merges it points at the last rebased commit).
- `head_sha` — the source-branch HEAD at merge time. Fast-forward merges (e.g. via the "Rebase and merge" strategy without commit rewriting) can leave this as the commit that ends up on the protected branch, so it must be part of the cross-reference.

If the row's `sha` matches **any** of those (full or 8-char prefix), it's a merge-mediated commit → skip. Otherwise → direct push. Add to the "Direct pushes" finding.

#### 4f. Open PRs (in flight)

For each row in `OPEN` (filtered to protected target branches):
- **Opened** = today − `created_at` (in days) — how long the PR has been open.
- **Last activity** = today − `updated_at` (in days) — last push, comment, or label change. A draft opened 20 days ago but pushed-to yesterday is not actually aging; this column makes that visible.
- **Status**: `draft` if `draft: true`, else "in review" (or its translation in the user's language).

In the rendered "In flight" table, show both `Opened` and `Last activity` columns. Sort **oldest-first by `Last activity`** (stalest PR at the top) — those are the PRs that most likely need a finish-or-park decision.

#### 4g. Stale branches

For each row in `BRANCHES`:
- **Skip** if `name` matches `^(main|master|develop|release)$`.
- **Keep** if `last_commit_date < today − 14 days`.

#### 4h. Last production deployment

From `LAST_PROD_TAG`:
- If `{}` (empty), render a "No production tag found (excluding -rc/-alpha/-beta/-pre)" line, in the user's language.
- Else: compute relative days = today − `date`. If `date` is within `[SINCE, UNTIL]`, append "in the window" (translated). Otherwise append "N days ago" (translated).

### Step 5: Render report

#### 5a. "Period summary" — functional rule

Write **2–5 sentences** in **business / functional** language, grouped by **delivered theme** (not by PR type). Translate PR titles into user-facing / domain terms. Examples (English):

- `feat: persona household v2` → *"new household persona segmentation"*
- `fix: cannib distinct regression` → *"fix on cannibalisation distinct-count regression"*

Group PRs by functional area, inferred from title keywords AND file paths (e.g., PRs touching `dbt/.../cannib/` belong to the cannibalisation theme).

Use observational phrasing — describe what was *delivered*, not what was *intended*:

- ✅ *"delivered primarily improvements to three business modules"*
- ✅ *"4 fixes targeting the distinct-count regression"*
- ❌ *"the team stabilized the module"* (interpretive)
- ❌ *"preparing the year-end campaign"* (speculative)

**Never invent context.** If PR titles are too technical or generic (`chore: cleanup`, `chore: bump dep`), bucket them as "maintenance" / "infrastructure" rather than inventing meaning. Counts and type breakdowns belong in the **Overview** section — not here.

#### 5b. Load template and render

Read `references/report-template.md`. It contains:

- the **link conventions** (which URL source goes with which entity),
- the **omission rules** (when to drop a subsection or whole section), and
- the **full template skeleton**.

Apply the template using the data classified in Step 4. Substitute the placeholders:

- `<REPO_INFO.web_url>`, `<REPO_INFO.default_branch>` — from the `REPO_INFO` section of the fetch output.
- `<pr.web_url>` — from each PR in `MERGED` / `OPEN`.
- `<commit.web_url>` — from each commit in `PROTECTED_COMMITS`.
- `<tag>`, `<LAST_PROD_TAG.web_url>` — from `LAST_PROD_TAG`.
- `<branch.web_url>` — from each branch in `BRANCHES`.
- `<file path>` — from the per-PR file lists in `CHANGED_FILES` (URL constructed per the link conventions).
- Counts, titles, dates, ages — from the per-PR data + Step 4 classifications.

Translate every fixed string (headings, callouts, status values, column headers) into the user's language per the Language Instruction at the top of this file. Section emoji icons stay verbatim; file paths, branch names, tag names, commit SHAs, PR titles, CLI syntax, and conventional-commit prefixes also stay verbatim.

### Step 6: Output & persistence

**By default: print the report inline AND save it to disk.** Both happen on every run unless the user explicitly opts out.

**Opt-out detection (semantic).** If the user signals — in any language — that they do not want a file written, skip the save step. Examples of opt-out phrasings: *"inline only"*, *"don't save"*, *"no file"*, *"juste à l'écran"*, *"sans fichier"*, *"ne sauvegarde pas"*. Match the intent, not the literal wording.

**Otherwise, ensure persistence using the following declarative rules:**

1. **Protect the temporary directory:** Ensure that the `tmp/` directory is ignored by Git. If `tmp/` is not already covered by the repository's `.gitignore` file, append `tmp/` to it to prevent accidental commits of generated reports. Do not prompt the user for permission to do this, but notify them if you modified `.gitignore`.
2. **Save the report:** Save the generated Markdown report to a file inside the `tmp/git/` directory. Create the directory if it does not exist. Use a filename like `tmp/git/weekly-report_<UNTIL>_<window-slug>.md` (e.g., `tmp/git/weekly-report_2026-05-15_last-week.md`). Handle name collisions gracefully (e.g., append `-2`).
3. **Confirm execution:** Emit a single confirmation line in the user's language (e.g., `💾 Report saved: tmp/git/<file>.md`). Add a second line if you had to update `.gitignore`.

**Other output rules:**
- The report is the **only** thing displayed in the final answer (besides the `💾` save-confirmation line when applicable). No "Here is the report..." preamble.
- Truncate long lists (>10 items) with `... (+N)`. Never paste raw script output.
- Quote commit subjects / PR titles verbatim but strip any `Co-Authored-By:` lines and `@mention` tokens.

## Safety Rules — CRITICAL

- **Read-only.** No `git push`, `commit`, `merge`, `rebase`, `reset`, `tag`, `branch -D`, `gc`, `clean`, `restore`. No `gh pr create/update/close/merge`, no `gh issue create`, no `gh repo *` write commands.
- **No identities** in input flags, no identities in output text. The fetch script strips author/reviewer/approver fields; the model must not re-introduce them from PR titles, descriptions, or hallucination.
- If the user asks *"who did what"* (in any language), refuse politely and propose an anonymized alternative (e.g. *"X PRs merged in this area — would you like a per-file breakdown?"*).
- If a secret pattern appears in a PR title or description, flag the PR but **never paste the matched value** — describe it as `<REDACTED>`.