---
name: git-docs
description: "Documents the current changes (commit or branch diff) by writing into a single docs/ folder using one consistent format — as an ADR when the change is a notable architecture decision, or by updating the root README when project setup/usage changes. Trigger when the user finishes a feature, asks to document recent work, update the docs or README, write an ADR, or runs /git-docs."
---

# Docs Skill

This skill turns the **current changes** (a commit, a staged diff, or a branch vs its base) into documentation written into a single `docs/` folder, using one consistent format. Notable architecture decisions go into `docs/adr/` using the ADR template instead, and project-wide setup/usage changes update the root `README.md`.

This is **not** tied to MkDocs or any site generator — it produces plain markdown files under `docs/` that any tool can later render.

**Language Instruction:** Write all output, announcements, and proposed file content in the same language the user used to trigger this skill.

## Workflow

### Step 1: Determine the scope of changes

Figure out what to document from git:

- If the user named a scope (a commit, a range, "this branch", "staged"), use it.
- Otherwise default to the current branch vs its base (`git merge-base`), e.g. `main` or `develop`:
  ```bash
  git diff --stat $(git merge-base HEAD origin/main)..HEAD
  git diff $(git merge-base HEAD origin/main)..HEAD
  git log --oneline $(git merge-base HEAD origin/main)..HEAD
  ```
- If nothing relevant changed, report it and stop. Do not invent work to document.

Summarize the changes to the user before proceeding.

### Step 2: Classify the documentation

From the diff, decide which destination(s) the change warrants (it can be several):

1. **Standard doc** → a markdown file in `docs/` (default for anything user-facing or worth recording: new behavior, API, usage, config). Use the **Standard doc format** below.
2. **ADR** → a markdown file in `docs/adr/`, **only** when the change reflects a *notable architecture decision* — a choice that affects structure, dependencies, or interfaces and is costly to reverse. Use the **ADR format** below.
3. **README** → the repo root `README.md`, when the change affects how someone sets up, runs, or understands the project as a whole (new setup step, new command, new env, changed entrypoint). Use the **README format** below.

If the change has no documentation value (refactor, typo, internal cleanup), say so and stop.

### Step 3: Propose and write

Draft the file(s) and show them to the user for approval **before writing**.

- Keep the format consistent with existing files already in `docs/` — read a neighboring file first and mirror it.
- Standard docs are **about behavior and usage**, not implementation detail.
- Fill content from the actual diff/code, not from assumptions.
- Present all drafts in one review batch, then write the approved ones. Bias toward action — no one-question-at-a-time loop.

### Step 4: Final summary

Report compactly:
- Scope documented (commit / range / branch)
- `docs/` files created or updated
- ADRs created (with their number)
- `README.md` updated (which sections)

## Standard doc format

Every standard doc file lives in `docs/` (subfolders allowed for grouping, e.g. `docs/api/`, `docs/guides/`). Filename is kebab-case: `docs/{topic}.md`. Use this exact structure:

```markdown
# {Title}

> **Status**: up to date · **Last updated**: {YYYY-MM-DD}

## Purpose

{What it does and for whom, in 2-3 sentences. Usage-oriented, not implementation.}

## Usage

{How to use it: commands, endpoints, steps, concrete examples.}

## Details

{Notable points: limits, configuration, edge cases. Optional.}

## Links

{Related ADRs, external resources. Optional.}
```

Update an existing doc in place (refresh the `Last updated` date) rather than creating a duplicate when the topic already exists.

## ADR format

ADRs go in `docs/adr/`, organized into thematic folders when relevant (e.g. `docs/adr/infra/`, `docs/adr/data/`). File named `{NNNN}-{title-kebab}.md`, `{NNNN}` = next zero-padded sequence (starts at `0001`).

```markdown
# {NNNN}. {Short title of the decision}

> 📅 **Date**: {YYYY-MM-DD}
> 👷 **Decided by**: {person(s) / team}
> **Status**: Accepted

## Context

{Make sure everyone understands the problem the same way. The situation, the constraint, what triggers the decision.}

## Options considered 💡

### Option 1 — {name}
- ✅ {pro}
- 🚫 {con}

### Option 2 — {name}
- ✅ {pro}
- 🚫 {con}

## Decision 🏆

{Chosen option + the criteria that justify the choice.}

## Consequence

{Impact on the backlog and future work: what becomes easier, what becomes harder, the induced tasks.}
```

### ADR conventions

- **Status**: `Draft` (on feature branch) → `Accepted` (merged on main) → `Suspended` or `Deprecated`.
- **Immutability**: never change a past decision — update it. Either continue the file, or create a new entry that references the previous one and marks the old one `Deprecated`. Never delete.
- **After the fact**: a past decision can be recorded later; note it (e.g. "This decision is recorded a few months after the fact").
- **When to write one**: any decision that required more than 5 min of discussion or that comes up regularly.

## README format

The repo root `README.md` is the front door: how someone sets up, runs, and understands the project. Generic sections below — omit the ones that don't apply, never leave an empty section. Fill from the real code, no invention; update in place.

1. **Title + pitch** — name + 1-2 sentences: what it does, for whom.
2. **Prerequisites** — versions, tools, required access.
3. **Installation** — reproducible commands, from clone to first run.
4. **Usage** — how to launch, concrete examples.
5. **Architecture** *(if relevant)*.
6. **Environments** — deployment targets.
7. **Support / Contact** — owner + help channel.

```markdown
# {Project name}

{1-2 sentences: what it does, for whom.}

## Prerequisites

{Versions, tools, required access.}

## Installation

```bash
{reproducible commands, from clone to first run}
```

## Usage

{How to launch, concrete examples.}

## Architecture

{Overview of components and their interactions. Optional.}

## Environments

{Deployment targets: rec / pre-prod / prod, GCP projects, URLs. Optional.}

## Support

{Owner + help channel.}
```

## Rules

- Documentation lives under `docs/` — standard docs in `docs/`, decisions in `docs/adr/`. Project-wide setup/usage goes in the root `README.md`. No MkDocs assumption.
- Document from the actual git changes, never from assumptions or invented work.
- One consistent format per type: Standard doc, ADR, or README template.
- ADRs are for notable decisions only, never for every change.
- Never delete an ADR — always supersede.
- README updates are in place — refresh affected sections, don't rewrite the whole file.
- Always show drafts for approval before writing.
- Match the existing style in `docs/` (or the existing `README.md`) when files already exist.
