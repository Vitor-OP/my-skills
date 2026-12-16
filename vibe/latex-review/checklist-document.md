# Document-level checklist

Run after the per-section pass, over the whole document map, the .bib
file(s) if present, and the figures. These checks see only what single-section
review cannot.

## Argument flow across sections

- Chain: motivation → question → method → results → conclusion. Each link
  present and in order? A section that answers a question never asked, or a
  question never answered, is **major** (blocker if the core question is
  unanswered).
- Abstract vs. body: does the abstract's stated contribution match what the
  paper actually delivers? Does the conclusion answer the introduction?
- Repetition vs. buildup: repeated background is a **minor** consolidation
  finding; content introduced but never used is **major**.
- Forward/backward references: promises ("we show in §5") kept? Unkept
  promises are **major**.

## Terminology & notation consistency

- Same concept, one name: build a quick synonym list while reading (e.g.
  "model"/"network"/"architecture"); flag families of synonyms as **minor**,
  **major** if ambiguity could mislead (two different things sharing a name is
  **major**).
- Notation table sanity: symbols reused with different meanings across
  sections are **major**.
- Capitalization/hyphenation consistency of key terms.

## References, labels, integrity

- Every `\ref`/`\cite`/`\cref`/`\eqref` has a defining `\label`/bib entry;
  every `\label` is eventually referenced. Duplicate labels are **blocker**
  (breaks compilation); unmatched refs are **major** with the exact key named.
- Citation coverage: for each section, does the .bib contain the entries the
  text invokes? Cited-but-missing-from-bib keys are **blocker**;
  bib entries never cited are **minor**.
- Citation style instances: author-year vs. numeric mixed usage, etc. —
  **nit**/**minor** range, batch them.

## Figures across the document

- Duplicate or near-duplicate figures reused across sections: **minor**.
- Consistent figure style conventions (same fonts/size family where
  determinable from captions): **nit**.
- Figures loaded but never referenced anywhere: **minor**.

## Front matter & completeness

- Title accurate for the actual content; keywords reflect real contributions.
- Sectioning absent/degenerate (e.g. empty section shells): **minor**;
- Version hygiene: no commented-out blocks large enough to hide scaffolding
  without mention — report as part of the "known incomplete" list.

## Coverage honesty

Record explicitly in the report: sections not found, figures not openable,
bibliography absent. A reviewer that hides coverage gaps produces false
confidence.
