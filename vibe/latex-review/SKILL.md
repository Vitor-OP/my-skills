---
name: latex-review
description: Load this skill when the user asks to review a (work-in-progress) LaTeX paper, thesis, or report, or wants an automated review pass over a LaTeX project. Takes the path to a main.tex, walks every section .tex file reached via \input/\include, actually reads the figures referenced by \includegraphics, and writes a structured review report. Source-only: the paper is never compiled.
---

# LaTeX Review

Perform a structured review of a LaTeX paper from its sources only. The output
is a review file on disk plus a short chat summary. Never compile the paper and
never edit the paper's .tex sources — the deliverable is the review report.

## Language (applies everywhere)

Write every chat message and the entire review report in the language the user
writes in during the conversation. The paper's language does NOT set yours —
reviewing a French or Chinese paper for an English-speaking user is still done
in English. Never switch languages mid-review; if the language of the user's
messages is unclear, continue in their most recent message's language.

## Work in progress that must terminate in a report (applies everywhere)

- Before Step 1, create a todo list: one item per step below, plus one item per
  section file, plus one item for the figure pass. Update it as you complete
  each item. This is what keeps the review from stopping mid-way.
- Keep running notes per section (severity, location, finding) as you go, so a
  later step never needs to re-read earlier sections from scratch.
- The turn must NOT end before the report file of Step 5 exists on disk. If you
  are running out of context or time, shrink scope — write the report with what
  you have and record what was not performed in the `Scope:` line. A partial
  review on disk is acceptable; no review on disk is a failed run.

## Step 0 — Locate the document

Accept the path to `main.tex` (or any root .tex file) as input. If the user
gives only a directory, find the root document: the .tex file containing
`\documentclass`. If several candidates exist, prefer one named `main.tex`,
`paper.tex`, or matching the directory name; if still ambiguous, ask.

## Step 1 — Map the document

Before reading any section content, build a document map:

1. Parse the root file's preamble: document class, packages, `\graphicspath`,
   `\bibliographystyle`, `\bibliography` / `\addbibresource`.
2. Resolve `\input{...}` and `\include{...}` **recursively** (handles nested
   structure). Resolve paths relative to the root file's directory, with and
   without the `.tex` extension.
3. Produce an ordered list of section files. This order is the document's
   reading order and drives the per-section review.

If a file in the map does not exist, note it as a **blocker** finding and
continue with what is readable.

## Step 2 — Map the figures

Scope is strictly the figures the document actually includes. Collect only the
`\includegraphics[...]{...}` occurrences in the mapped .tex files (plus graphics
macros the preamble explicitly defines as wrappers around `\includegraphics`).
Do NOT open, enumerate, list, or review any other image file in the repository —
even siblings in the same figures directory, unused versions, old drafts, or
images referenced in commented-out code. The repository may contain hundreds of
images; the ones the .tex does not include are out of scope entirely.

For every collected reference, record:

1. The source location (file + the `\includegraphics` line).
2. The candidate paths: apply each `\graphicspath` entry and try the stated
   extension, then `.pdf`, `.png`, `.jpg`, `.jpeg`, `.eps`.
3. Its caption text and its status: `unviewed`, `viewed`, or `not viewable`.

Do not read image files in this step — mapping only. Each figure is viewed
later, while reviewing the section it appears in.

### Viewing a figure (during Step 3)

You may open each figure **exactly once**, with this procedure:

1. Decide the single candidate path you will open (best graphicspath +
   extension match), and confirm it exists with one filesystem listing (`ls` on
   the resolved path or its directory) — never probe by attempting `read_file`
   on several candidate paths in a row.
2. `read_file` the one confirmed path once. Note what the image shows
   immediately in your findings.
3. If the read fails, or the file is not something you can visually inspect
   (e.g. PDF/EPS), mark the figure **not viewable** and move on. One retry
   after correcting an obvious path typo is allowed; beyond that, stop.

Hard rules — violations here are what turn a review into hallucination:

- Never re-read the same figure path twice.
- Never `read_file` image paths in bulk "to have them handy" — view a figure
  only when reviewing the section that references it, one at a time.
- Never retry a failed read on adjacent or similar filenames hoping something
  opens; that behavior looks like a stuck loop and feeds the context garbage.
- Never describe the content of a figure you did not see. A finding about an
  unviewable figure says only "unviewable — assessed via caption and text".

## Step 3 — Review each section

Walk the section files in reading order. For each file, apply the passes in
`checklist-section.md`, in that order (structure first, mechanics last). Also
read the surrounding context you need: the section does not stand alone, so
peek at what came before it before judging flow.

While reviewing a section, view the figures referenced by its mapped
`\includegraphics` occurrences using the "Viewing a figure" procedure from
Step 2 — one figure, one read, observations recorded at once. After the last
section, check the figure map: every figure should be `viewed` or
`not viewable`, never `unviewed`.

While reviewing, remain WIP-aware:

- `% TODO`, `\todo{}`, `[CITE]`, placeholder text → report once, as **minor**,
  collected in a single "known incomplete" list rather than per occurrence.
- Do not flag missing polish (wording, citation formatting) on rough sections.
- Do flag structural holes, unsupported claims, and missing content — those are
  the point of reviewing a draft.

## Step 4 — Cross-document passes

After the per-section pass, apply `checklist-document.md` over the whole
document map plus the .bib file(s): argument flow across sections, terminology
consistency, `\label`/`\ref` integrity, citation coverage, abstract↔conclusion
alignment, and figures↔text agreement.

## Step 5 — Write the report

Write the full review to `REVIEW.md` in the same directory as the root file.
If `REVIEW.md` already exists, write `REVIEW-YYYYMMDD.md` instead (today's
date) so old reviews are preserved. Do not ask for confirmation before
writing; this is the skill's normal output.

Report structure — in this exact order:

```markdown
# Review: <paper title or root filename>
Date: YYYY-MM-DD · Scope: source review of N sections, M figures · Compiled check: not performed

## Top priority (max 5)
Numbered list of the 5 highest-impact actions overall.

## Document-level findings
(only findings that span sections or concern the paper as a whole)

## Findings by section
### <title> (<relative path>)
| Severity | Location | Finding |
|----------|----------|---------|

## Known incomplete (placeholders counted, not itemized)
## What works well
(3–5 bullets; a review without this reads as pure demolition)
```

Severity definitions, used consistently everywhere:

- **blocker** — must be fixed before the paper can be evaluated: broken
  `\input`, missing files, document that cannot be assembled, unanswered
  research question.
- **major** — weakens the argument or credibility: unsupported claims, logic
  gaps, figure/text mismatch, methodology–question mismatch.
- **minor** — should be fixed but doesn't mislead: clarity, consistency,
  weak transitions, captions that don't stand alone.
- **nit** — polish: wording, style, formatting. Report sparingly and only for
  sections whose content is otherwise stable.

Finding rows reference locations as `path/to/file.tex` plus, when helpful, a
`\label{...}` name or a short quoted fragment — line numbers drift in WIP files.

## Step 6 — Summarize in chat

End with a short chat summary — in the user's language per the Language rule —
covering: paper, section count, figure count (viewed / not viewable), counts
per severity, the top-3 priorities, and the path of the written review file. No
long paste of the report; the file carries the detail. If any review pass was
skipped due to running out of time or context, say so explicitly here.
