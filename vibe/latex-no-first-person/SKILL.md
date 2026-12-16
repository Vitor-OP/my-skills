---
name: latex-no-first-person
description: Load this skill when the user asks to remove first person ("we", "our", "us", "I", "my") from a LaTeX document, make a LaTeX paper impersonal or passive-voice, or run a professional-writing pass over one or more .tex files. Takes a path (file, main.tex, or directory), walks every section reached via \\input/\\include, finds every first/second-person occurrence, rewrites it impersonally, and verifies the result.
---

# LaTeX: no first person

Find and fix every first-person (and second-person) occurrence in a LaTeX document, rewriting each into impersonal / passive professional prose. Never leave "we", "our", "ours", "us", "I", "my", "you", "your" in the text — including inside quoted sentences, table captions, figure captions, footnotes, abstracts, and the title/author block.

## 1. Collect the files

- The user gives a path: a single .tex file, a main.tex, or a directory.
- If it is a main.tex (or any file with `\input`/`\include`), walk every referenced .tex file so nothing is missed.
- Include `\caption`, `\title`, `\author`, and paragraph text; also check the compiled `main.bbl` if present (titles can leak first person).

## 2. Sweep for violations

Run word-boundary greps (case-insensitive for prose words, case-sensitive where noted) over every collected file, including `\item` lines — filters that drop `\item` lines hide real hits:

```
grep -rn -i -o -E ".{0,40}\b(we|our|ours|us|ourselves|we're|we've|we'll|let's)\b.{0,40}" <files>
grep -rn -i -o -E ".{0,40}\b(you|your|yours|my|mine|myself)\b.{0,40}" <files>
grep -rn -o -E ".{0,45}\bI\b.{0,45}" <files>
```

Also check the diff context (if editing a git repo, `git diff` after fixes) for anything introduced.

## 3. Whitelist — these are NOT violations, never "fix" them

- Math variables: `$s(I \mid q)$`, `$\mathcal{R}(I)$`, `$I_1$`, etc.
- Enumeration markers: `(i)`, `(ii)`, `(iii)`.
- Abbreviations: `i.e.`, `e.g.`, `et al.`
- Third-person references to an end user: "the user", "a user".
- BibTeX/bibliography author names.
- Comments (`%` lines) only if the user asks; otherwise leave them but mention them in the report.

## 4. Rewrite each violation

Use the conversion patterns (adapt to the sentence, never a blind find-replace):

| Violation | Fix |
|---|---|
| "We first conducted..." / "We analyze..." | "A study ... is conducted first", "X is analyzed..." |
| "We use X" | "X is used" |
| "We ran X on our GPU" | "X was run on the project GPU" |
| "We propose X" | "A ... is proposed" / "X is proposed" |
| "We conclude with X" | "The report/paper concludes with X" |
| "Our proof of concept" | "The proof of concept" |
| "our hardware/GPU/scale" | "the project hardware / this project's scale" |
| "our baseline" / "our results" | "the baseline" / "the results reported here" |
| "we recommend X" | "X is recommended" / "it is recommended that..." |
| "the conclusion we draw" | "the conclusion drawn" |
| "(ours)" in tables/captions | the method name, e.g. "(CSLS)" |
| "my database" (in quotes too) | "a database" / "the database" |
| "you/your" | "the user" or passive construction |
| "we did not need X" | "X was not needed" |
| "unavailable to us" | "unavailable here" / "made unavailable by <constraint>" |

**Grammar check after every rewrite** — passive conversions break verb chains. Re-read the full sentence:
- Fix dangling verb chains ("X were downloaded and used the..." → split into two clauses, each with its own passive verb).
- Preserve list markers like `(ii)` when editing around them.
- Keep the author's tone: simple, direct, not more verbose than the original.

## 5. Verify

1. Re-run the sweeps from step 2 over all files: zero prose hits (whitelist only).
2. If the document compiles (pdflatex available and a main.tex exists), compile twice and check the log for new errors/warnings; confirm the PDF builds.
3. If in a git repo, review the full diff of changed lines once before reporting.

## 6. Report

Summarize concisely: number of fixes per file, the notable rewrites (old → new for the most important ones), whitelist hits left in place, compile result. Keep it short — the user asked for a fix pass, not an essay.
