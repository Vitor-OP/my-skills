---
name: latex-writing-env
description: Load this skill when the user wants to set up an environment to write a new LaTeX paper, report, or thesis with the report/ structure (main.tex + numbered sections/ + references.bib + figures/), or when writing or editing any section of a paper that has a WRITING.md memory file. Scaffolds the document, seeds a local WRITING.md memory of scientific-writing best practices (impersonal voice, concision, no invented data or citations, no self-flattery), and keeps the memory growing during writing.
---

# LaTeX writing environment

Two modes. Detect which one applies before doing anything:

- **Setup mode**: the user wants to start a new LaTeX document, or points at a
  directory without a root `.tex` file. → Steps 1–5.
- **Writing mode**: a `WRITING.md` exists next to the paper (or the user asks
  to write/edit sections). → Steps 6–8. Never re-scaffold an existing paper.

Write all chat replies in the language the user writes in; the paper itself
follows the user's stated language for the document (default: English).

## Step 1 — Locate or choose the paper directory

The user gives a directory (default: `report/` under the project root, or the
directory they named). If it already contains a `main.tex` or equivalent root
document, this is **writing mode** — do not scaffold, go to Step 6. Never
overwrite an existing document; only add files that do not exist yet.

## Step 2 — Scaffold the document

Create the structure below, modeled on the standard report layout. The root
file is a copy of this skill's `template-main.tex` with the placeholders
(`<PAPER TITLE>`, `<Author Name>`, etc.) filled in from what the user said;
ask only for what cannot be guessed (title and author are usually known;
subtitle, supervisor, and date may need one question — ask all missing items
in a single question, or leave the placeholder and say so).

```
<paper-dir>/
├── main.tex              ← from template-main.tex, placeholders filled
├── sections/
│   ├── 00_abstract.tex
│   ├── 01_introduction.tex
│   ├── 02_problem.tex
│   ├── 03_related_work.tex
│   ├── 04_method.tex
│   ├── 05_improvement.tex
│   ├── 06_experimental_setup.tex
│   ├── 07_results.tex
│   ├── 08_discussion.tex
│   ├── 09_conclusion.tex
│   └── 10_appendix_reproducibility.tex
├── references.bib
├── figures/
└── WRITING.md            ← Step 3
```

Section numbering is semantic, not arbitrary: 02 is the problem statement
(rename `02_problem.tex`'s title to match the domain if the user wants), 05
the improvement/contribution, 06–07 setup and results, 08 discussion, 10 the
reproducibility appendix. Adapt names and titles to the project — keep the
`NN_` prefixes and the order.

Each section file starts as a minimal stub:

```latex
\section{Introduction}
\label{sec:intro}

% TODO: content
```

with `\label{sec:...}` prefixes (`sec:`, `fig:`, `tab:`, `eq:` throughout).
The appendix section uses `\label{app:...}`. `00_abstract.tex` has no
`\section` (the abstract environment wraps it). `references.bib` starts with
a header comment and no entries — entries are added only when actually
cited and verified (Step 7 rules). `10_appendix_reproducibility.tex` starts
with subsections for repository layout, pinned dependencies, fixed seeds,
and one script per table/figure — the standard reproducibility statement.

Also create a `.gitignore` in the paper directory covering LaTeX build
artifacts (`*.aux`, `*.bbl`, `*.blg`, `*.log`, `*.out`, `*.toc`, `*.pdf`
unless the user commits PDFs) and the `figures/` directory only if the
project's own rules demand binary assets stay out of git.

## Step 3 — Seed the local memory

Copy this skill's `writing-rules.md` to `<paper-dir>/WRITING.md`, replacing
`<paper title>` in the heading. This file is the paper's **local memory**: it
holds the scientific-writing rules every session must follow, and it grows
with the project. Steps 6–8 describe how it is used and updated.

## Step 4 — Record the project's grounding files

Scientific writing in this environment is evidence-based: numbers come from
files. Ask the user (or discover from the repo) where the ground truth lives
— logs, results tables, scripts — and append a `## Ground truth files`
section to `WRITING.md` listing them (one `- path — what it grounds` bullet
per file). Every number later written into any section must trace to one of
these files. If none exist yet, write the section header with a note that it
must be filled before any quantitative claim is written.

## Step 5 — Verify the scaffold compiles

If `pdflatex` is available, run `pdflatex main` (then `bibtex main`, twice
`pdflatex`) in the paper directory and fix scaffold-level errors (missing
packages, bad placeholders). Stubs must produce a PDF with a cover page,
empty abstract, and table of contents. If LaTeX is not installed, skip and
say so explicitly. Never leave the scaffold unverified silently.

## Step 6 — Writing mode: read the memory first

Before writing or editing any section, read `<paper-dir>/WRITING.md` — all
of it. Its rules are binding for every sentence written. If the paper has no
`WRITING.md` (it predates this skill), offer to create it from
`writing-rules.md` plus Step 4's ground-truth section, then proceed.

## Step 7 — Write following the rules

Apply every rule in `WRITING.md`. The non-negotiables:

- Impersonal voice only — no first/second person anywhere (the
  `latex-no-first-person` skill does the cleanup pass).
- Direct, concise, one idea per paragraph; concrete numbers over vague
  qualifiers.
- **Never invent data**: every number traces to a ground-truth file listed
  in `WRITING.md`, read during this session. Numbers from memory of a
  previous session are re-verified before reuse.
- **Never invent sources**: a `\cite` key must exist in `references.bib`
  with fields verified against the real publication. An uncited claim that
  needs a source gets a `[VERIFY]` placeholder, never a fabricated or
  guessed citation.
- Describe the work plainly; no self-praise adjectives; limitations stated
  explicitly; negative results reported as they are.

When a claim cannot be grounded now, write the placeholder and collect all
open placeholders into the session summary — do not silently skip them.

## Step 8 — Grow the memory

After a writing or editing session (or when the user, a review, or a
correction reveals a recurring writing problem), append a dated one-line
lesson to the `## Lessons learned` section of the paper's `WRITING.md`:
what went wrong, and the rule that prevents it. Rules that proved wrong or
too strict for this project are annotated, not deleted. The memory is what
makes the next paper in this environment start smarter than this one.

## Related skills

- `latex-no-first-person` — cleanup pass when first person slipped in.
- `latex-review` — structured review pass over the finished draft.
