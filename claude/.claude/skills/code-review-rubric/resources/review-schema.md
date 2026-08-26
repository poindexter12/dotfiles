# GSD REVIEW.md output schema + synthesis rules

The `--deep` synthesis step merges four models' `SEVERITY/FILE/ISSUE/FIX` blocks into ONE report in this exact format. The `gsd-code-fixer` parses it, so do not deviate.

## Synthesis rules

1. **Dedupe across models** by `(file, line, same defect)`. The same bug described differently by two models is ONE finding — fuzzy-match the issue text.
2. **Consensus → confidence.** Count how many of the four models raised each finding; record the agreeing models in a `**Confidence:**` line. 2+ models = high confidence.
3. **Verdict → severity.** If models agree on severity, use it. On disagreement, decide on inspection of the payload and note the split in `## Model Notes`. **Performance findings are always INFO.**
4. **Drop findings clearly wrong** on inspection of the payload. Distill each to one line of issue + a concrete fix — never paste model prose verbatim.
5. **Assign IDs per severity, in order:** `CR-01, CR-02, …` (Critical), `WR-01, …` (Warning), `IN-01, …` (Info). Use the `CR-`/`WR-`/`IN-` prefixes ONLY — never "blocking/should-fix/ship-it".

## Frontmatter (keys exactly as below)

```yaml
---
phase: <SCOPE_LABEL>            # phase mode: NN-name; diff mode: the scope string
reviewed: <ISO-8601 UTC>        # e.g. 2026-06-08T14:00:00Z
depth: <quick|standard|deep>
files_reviewed: <N>
files_reviewed_list:            # REQUIRED — copy every line from $WORK_DIR/files.txt
  - path/one.ext
  - path/two.ext
findings:
  critical: <N>
  warning: <N>
  info: <N>
  total: <N>
status: <clean|issues_found|skipped>
---
```

- `status`: `clean` = reviewed, zero findings; `issues_found` = ≥1 finding; `skipped` = no reviewable files (only via the Step 1 empty-scope path).
- `files_reviewed_list` is REQUIRED — downstream `--fix` re-scoping depends on it. In diff mode with no file list, use the files named in the diff hunks.

## Body (this structure, in this order)

```markdown
# Code Review Report — <SCOPE_LABEL>

**Reviewed:** <timestamp>
**Depth:** <depth>
**Files Reviewed:** <N>
**Models:** <resolved codex>, <resolved gpt>, <resolved opus>, <resolved sonnet>
**Status:** <clean|issues_found|skipped>

## Summary

<2-4 sentences: what was reviewed, headline risk. If clean: "All reviewed files meet quality standards. No issues found.">

## Critical Issues

<omit this whole section if none>

### CR-01: <title>

**File:** `path/to/file.ext:42`
**Issue:** <one sentence>
**Confidence:** models: codex, opus (2/4)
**Fix:**
```language
<concrete snippet>
```

## Warnings

<omit if none>

### WR-01: <title>

**File:** `path/to/file.ext:88`
**Issue:** <description>
**Confidence:** models: gpt (1/4)
**Fix:** <suggestion>

## Info

<omit if none>

### IN-01: <title>

**File:** `path/to/file.ext:120`
**Issue:** <description>
**Fix:** <suggestion>

## Model Notes

- disagreements: <model A said X, model B not-X — your call>
- failures: <any model that returned empty/error>
- scope: <N files / diff lines, truncated?>, scope = <SCOPE_LABEL>

## PR comments considered

<INCLUDE this section ONLY when $WORK_DIR/pr-comments.txt exists and is non-empty; otherwise OMIT it entirely. Each bullet is one open PR comment AS CAPTURED in that file — whitespace already collapsed and truncated (~300 chars/comment on GitHub, output-capped on ADO; up to 60 comments). Reproduce the lines as-is; do not re-expand or re-fetch. Append the corresponding finding ID and disposition where one applies.>

- `path:line` author: <comment text> — <confirmed as WR-02 | refuted: <why> | still open: not addressed by the diff | already addressed>

---

_Reviewed: <timestamp>_
_Reviewer: devx:review --deep (codex + gpt + opus + sonnet → Sonnet synthesis)_
_Depth: <depth>_
```

## Hard requirements (the fixer depends on these)

- Finding headings match `### CR-\d+` / `### WR-\d+` / `### IN-\d+`.
- Each finding has a `**File:** path:line` line and an `**Issue:**` line.
- Every CR/WR finding has a concrete `**Fix:**` (code snippet when possible); INFO fixes may be brief.
- The `**Fix:**` section runs until the next `### ` heading or the `---` footer — keep any code fences balanced.
