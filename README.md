# skills

Personal agent skills for Mistral Vibe (and other agent CLIs that read
`~/.agents/skills/`).

- `vibe/` — Vibe skills, symlinked to `~/.vibe/skills/`
- `agents/` — shared agent skills, symlinked to `~/.agents/skills/`

## Restore on a new device

```bash
git clone https://github.com/Vitor-OP/my-skills ~/skills
ln -s ~/skills/vibe ~/.vibe/skills
ln -s ~/skills/agents ~/.agents/skills
```

## Skills

| Skill | Scope | Loads when |
|-------|-------|------------|
| bq-slot-advisor | vibe | Auditing SQL files against BigQuery slot-consumption best practices; per-query optimizations ranked by impact, framework-aware (dbt, Dataform, raw SQL). |
| git-commit-generator | vibe | Generating atomic, conventional, context-aware git commit suggestions from the current diff; suggestion-only, never runs git write commands. |
| git-docs | vibe | Documenting current changes (commit or branch diff) as ADRs or README updates in one consistent docs/ format. |
| git-pr-description | vibe | Suggesting pull request titles and structured descriptions from git history, ready to paste into GitHub. |
| git-report | vibe | A structured GitHub PR digest for a time window: delivered, merged, in flight, risks, stale branches; anonymous, read-only. |
| humanizer | vibe | Rewriting AI-sounding prose so it reads like the writer: removes AI tells (staged phrasing, inflated claims, stock words, chatbot residue) without changing what the text says. |
| latex-no-first-person | vibe | Removing first person ("we", "our", "I") from a LaTeX document and rewriting it impersonally; walks every \input/\include file and verifies. |
| latex-review | vibe | Reviewing a work-in-progress LaTeX paper from its sources: walks every section, views the figures, writes a structured review report. Never compiles. |
| latex-writing-env | vibe | Setting up an environment to write a new LaTeX paper (report/ structure), or writing any section of a paper with a WRITING.md memory of scientific-writing best practices. |
| ponytail | vibe | Any coding task: lazy senior dev mode — the smallest change that fully solves the task, in a reply readable in one pass. |
| ponytail-audit | vibe | Whole-repo quality audit: bugs, security holes, what breaks under load, risky untested code, bloat. Ranked, one-shot report. |
| ponytail-debt | vibe | Listing every `shortcut:` comment as a debt ledger of deferred work. One-shot report. |
| ponytail-gain | vibe | Showing ponytail's measured savings (code, cost, speed) from the benchmark. One-shot display. |
| ponytail-help | vibe | Quick reference for ponytail levels, skills and commands. |
| ponytail-review | vibe | Quality review of a change: logic, safety, behavior under load, test coverage of risky code, speed — reads the connected code, not only the diff. |
| skills-repo-update | vibe | Updating this repository: commits modified/added/deleted skills, updates only their README index rows, pushes. |
| icm-architect | agents | Designing a process, idea, or body of knowledge into an ICM workspace where folder structure is the agent architecture; restructuring a repo/vault into one. |

Rows are maintained by the `skills-repo-update` skill: only changed skills'
rows are updated.

## Layout

Each skill is a directory with a `SKILL.md` (YAML frontmatter + Markdown
instructions), possibly with support files. See Vibe's skill-creator docs for
the format.
Upstream: https://github.com/RinDig/icm-architect @ 8bc2f5610d3843b3ffa31a142effe6b6337fef3c
Upstream: https://github.com/blader/humanizer @ a7d8ee075f06e624024beac0d4485b179a5e16ab (v5.0.0, MIT)
