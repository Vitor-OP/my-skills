---
name: skills-repo-update
description: Load this skill when the user wants to update, sync, or back up the personal skills repository (~/skills, pushed to github.com/Vitor-OP/my-skills) — e.g. "update my skills repo", "back up my skills", "publish the new skill". Detects modified, added, and deleted skills since the last commit, updates only their rows in the README skills index, commits, and pushes. Never reviews or rewrites unchanged skills.
---

# Skills repo update

Incremental maintenance of the personal skills repo: `~/skills` (branch
`main`, remote `origin` → github.com/Vitor-OP/my-skills), containing:

- `vibe/` — Vibe skills, symlinked to `~/.vibe/skills/`
- `agents/` — shared agent skills, symlinked to `~/.agents/skills/`

Touch only what changed. Unchanged skills are never read, re-formatted, or
re-committed.

## Step 1 — Find what changed

```bash
cd ~/skills && git fetch origin && git status --porcelain --branch
```

- **Clean and in sync** → nothing to do; stop and say so.
- **Behind only** (`## main...origin/main [behind N]`, no local changes) →
  `git pull --ff-only`, report, stop.
- **Local changes** → map every changed path to its skill: walk up from the
  path to the nearest ancestor directory containing `SKILL.md`; that
  directory (e.g. `vibe/latex-review`) is the unit of change. A change to a
  root file (e.g. `README.md`) maps to the index itself, not to any skill.

Collect three lists: **added**, **modified**, **deleted** skills. A skill
counts as modified if any file inside its directory changed.

## Step 2 — Read only the changed skills' frontmatter

For each added or modified skill, read its `SKILL.md` frontmatter (`name`,
`description`). Do not read the bodies of changed skills and do not open
unchanged skills at all. A missing description becomes `(no description)` —
flag it in the final report; do not invent one.

## Step 3 — Update the README index, row by row

The README has a `## Skills` section with a table sorted by scope, then
name:

```markdown
| Skill | Scope | Loads when |
|-------|-------|------------|
| latex-review | vibe | <description> |
```

- **Added** skill → append its row in sorted position.
- **Modified** skill → replace only its row (match on the Skill column);
  leave every other row and the rest of the README byte-identical.
- **Deleted** skill → remove its row.
- Unlisted rows must never be rewritten, reordered, or reworded.

## Step 4 — Commit and push only what changed

Stage the changed skills' directories and `README.md` — nothing else:

```bash
git add <changed skill dirs> README.md
git commit -m "<Add|Update|Remove> skill(s): <names>"
git push origin main
```

- The commit message names the skills, e.g.
  `Add skill: latex-writing-env, update latex-review`.
- Never stage unrelated files, build artifacts, or anything outside the
  changed skill dirs. If unrelated changes exist, leave them uncommitted
  and mention them in the report.
- Invoking this skill authorizes exactly this one push to `origin/main`.

## Step 5 — Report

One short summary: added / modified / deleted skills, the index rows
touched, the commit hash, and the push result. No long diffs.
