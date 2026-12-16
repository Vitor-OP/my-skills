# Report template — reference

Loaded on-demand by `SKILL.md` Step 5. Defines the link conventions, omission rules, and the fixed structure of the rendered report. The Language Instruction in `SKILL.md` applies — translate every fixed heading, label, callout, and column header into the user's language; section emoji icons are language-neutral; file paths, branch names, tag names, commit SHAs, PR titles, CLI syntax, and conventional-commit prefixes stay verbatim.

## Link conventions

Every reference to a GitHub entity MUST be a clickable Markdown link `[label](url)` when the URL is available:

| Entity | Label | URL source |
|---|---|---|
| Repository (header `<repo>`) | repo name | `REPO_INFO.web_url` |
| Merged or open PR | `#<number>` | `<pr>.web_url` (from `MERGED` / `OPEN`) |
| Commit (direct-push line) | `` `<sha>` `` | `<commit>.web_url` (from `PROTECTED_COMMITS`) |
| Tag (last-deployment line) | `` `<tag>` `` | `<tag>.web_url` (from `LAST_PROD_TAG`) |
| Branch (inactive-branches line) | `` `<branch>` `` | `<branch>.web_url` (from `BRANCHES`) |
| File path (hotspots, infra/migrations, dependency changes) | `` `<file path>` `` | `<REPO_INFO.web_url>/blob/<REPO_INFO.default_branch>/<file path>` |

Target branch names in `→ \`<target>\`` notation are NOT linked (they appear too often; linking adds noise without much value). PR titles are quoted verbatim, never linked separately from the `#<number>` label.

## Omission rules

- **Omit** any subsection of "Attention points" whose list is empty.
- **Omit** the whole "Attention points" section if all subsections would be empty.
- **Omit** "In flight" if there are zero open PRs against protected branches.

## Template skeleton

```markdown
# 📊 Git Activity Report — [<repo>](<REPO_INFO.web_url>)

📅 Period: YYYY-MM-DD → YYYY-MM-DD
🌿 Branches covered: main · develop · release
🚢 Last production deployment: [`<tag>`](<LAST_PROD_TAG.web_url>) (<date>, <N> days ago | in the window)

## 📝 Period summary

<2–5 sentences in business/functional language, grouped by delivered theme>

## 🗺️ Overview

- **<N> merged PRs** · <N> open · <N> direct pushes (no merge)
- **Breakdown**: <N> feat · <N> fix · <N> refactor · <N> chore
- **Trend**: <one-line trend in observational phrasing>

## ✅ Delivered (<N>)

### 🚀 Features (<N>)
- [#<number>](<pr.web_url>) <title> → `<target_branch>`

### 🐛 Fixes (<N>)
- [#<number>](<pr.web_url>) <title> → `<target_branch>`

### 🔧 Refactor & chore (<N>)
- [#<number>](<pr.web_url>) <title> → `<target_branch>`

## 🔄 In flight (<N>)

Sorted **oldest-first by Last activity** — stalest PR at the top.

| PR                       | Status     | Target    | Opened | Last activity | Subject                     |
|--------------------------|------------|-----------|--------|---------------|-----------------------------|
| [#<number>](<pr.web_url>)   | in review  | main      | <N>d   | <N>d          | <title>                     |
| [#<number>](<pr.web_url>)   | draft      | develop   | <N>d   | <N>d          | <title>                     |

## ⚠️ Attention points

### 🧨 Breaking changes (<N>)
- [#<number>](<pr.web_url>) <title> — <short context derived from CHANGED_FILES or description>

### ⛔ Direct pushes to protected branches (<N>)
> Commits pushed directly to `main` / `develop` / `release` with no associated PR — the LLM cannot extract functional details (no PR description available).
- [`<sha>`](<commit.web_url>) (<date>) `<branch>` — *"<commit title>"*

### ↩️ Reverts / hotfixes (<N>)
- [#<number>](<pr.web_url>) <title>

### 🏗️ Infra / migrations (<N>)
- [#<number>](<pr.web_url>) — touches [`<example file path>`](<REPO_INFO.web_url>/blob/<default_branch>/<example file path>)

### 📦 Dependency changes (<N>)
- [#<number>](<pr.web_url>) — [`<manifest file>`](<REPO_INFO.web_url>/blob/<default_branch>/<manifest file>) modified

### 🔥 Hotspots (files modified in ≥ 3 PRs)
- [`<file path>`](<REPO_INFO.web_url>/blob/<default_branch>/<file path>) — <N> PRs

### 📝 Merged PRs without description (<N>)
> Description empty or too short — the LLM cannot extract functional details beyond the title.
- [#<number>](<pr.web_url>) <title> → `<target_branch>`

### 🕸️ Inactive branches (> 2 weeks, <N>)
> Non-protected branches with no recent activity — candidates for archival.
- [`<branch>`](<branch.web_url>) — last activity <date> (<N>d)

## 📌 Suggestions

3 to 5 concrete actions maximum, derived from the Attention points above.

- Audit ... before ...
- Test ... in staging before ...
- Close / rebase ...
```
