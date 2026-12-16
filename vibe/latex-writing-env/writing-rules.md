# Writing memory — <paper title>

Local, per-paper memory of scientific-writing rules. Read before every writing
or editing session; append every new lesson at the bottom. Never delete a rule
without the user's say-so.

## Rules (always active)

### Voice: impersonal, never first person
- No "we", "our", "us", "I", "my", "you", "your" — in text, captions,
  footnotes, abstract, or title.
- Prefer passive or object-subject constructions: "X is used", "A study is
  conducted", "the results reported here".
- Full cleanup pass available: the `latex-no-first-person` skill.

### Style: direct and concise
- One idea per paragraph; the topic sentence states it, the rest supports it.
- Short declarative sentences beat stacked clauses. Cut adverbs and filler
  ("very", "quite", "in order to", "it should be noted that").
- State the point first, then the qualification — never the reverse.
- Concrete beats vague: a number or example beats "significantly better".

### Honesty: never invent data or sources
- Every number in the text must come from a file that exists and has been
  read (log, results table, script output). No number is ever typed from
  memory or estimated to look plausible.
- Every citation must point to a real publication, verified (title, authors,
  venue, year) against an actual source. Never invent a bib entry, a DOI,
  a page range, or a result "a paper probably reports".
- If a fact cannot be verified now, write a visible placeholder
  (`[VERIFY]` or a `% TODO` comment) — never a confident guess.
- Quantitative claims ("faster", "comparable", "state of the art") only with
  a measurement or a citation backing them, in the same sentence.

### Claims: acknowledge the work without self-flattery
- Describe what was done, not how impressive it is. Ban self-praise words:
  "outstanding", "novel", "revolutionary", "powerful", "elegant" (applied to
  the own work).
- Let numbers and comparisons carry the value judgment; "improves X from 29.5
  to 31.4" needs no adjective.
- State limitations explicitly and early (a limitations paragraph in the
  discussion is a strength, not a weakness).
- Credit others' work generously and precisely; credit the own work plainly.
- Negative and neutral results are reported as they are — a collapsed
  ablation is a finding, not a failure to hide.

### Human writing: avoid AI tells while writing
A fix-pass (`humanizer` skill) exists, but the rules below apply from the
first sentence, so the cleanup at the end is small:
- No inflated praise of any work, own or others': replace "outstanding",
  "excellent", "promising" with the result or measurement that earned them.
- No staging: not-X-but-Y framing, one-line closers ("That is the real
  win"), "it is worth noting", forced triads, announced structure
  ("First... Second... Finally").
- No stock AI vocabulary: delve, crucial, pivotal, landscape, tapestry,
  underscore, seamless, leverage, showcase, testament, robust (as praise).
- State the fact and stop: no moral drawn after an example or result.
- Keep the writer's genuine voice: a precise vivid phrase is welcome
  ("buy back the margin"); inflate nothing, flatten nothing.
- Final pass of a document: apply the `humanizer` skill in academic
  register (impersonal voice, prose only, protect math, citations and
  numbers).

### Consistency and mechanics
- One term per concept, everywhere (define macros in main.tex for recurring
  notation and dataset names).
- `\label` prefixes: `sec:`, `fig:`, `tab:`, `eq:`; every `\ref` resolves.
- Figure/table captions stand alone: readable without the surrounding text,
  stating what is shown and the key takeaway.
- The abstract must match what the paper actually claims; the conclusion
  must match the results, with no claim appearing in one that the other
  doesn't support.

## Lessons learned

<!-- Append new entries here, newest last, format:
- YYYY-MM-DD: <rule or lesson, one line, actionable>
-->
