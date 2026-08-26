---
name: code-review-rubric
description: Shared adversarial code-review rubric, per-model output contract, and GSD REVIEW.md output schema. Reference material loaded by the devx review command and reusable by other review workflows. Not a user command.
disable-model-invocation: true
---

# code-review-rubric

Single home for the devx code-review **brain**. Authored once here, consumed by `/devx:review` (both the fast single-model pass and the `--deep` multi-model pass) so the rubric never drifts between modes.

## Resources

| File | Used by | Purpose |
|------|---------|---------|
| `resources/reviewer-rubric.md` | per-model prompt | Adversarial stance, issues-to-detect, severity classes, hard rules. The static "brain" prepended to every reviewer prompt. |
| `resources/output-contract.md` | per-model prompt | The exact `SEVERITY/FILE/ISSUE/FIX` block each model must emit (or `NO FINDINGS`). Keeps model output parseable for synthesis. |
| `resources/review-schema.md` | synthesis step | The exact GSD `REVIEW.md` frontmatter + body schema (CR-/WR-/IN- IDs) plus the consensus→confidence / verdict→severity synthesis rules. Consumed by `gsd-code-fixer`. |

## How the command assembles a prompt

```
reviewer-rubric.md
+ "## Depth = <quick|standard|deep>" + depth instruction
+ "## Language-aware checks" (only languages present in scope)
+ "## Project conventions" (from ./CLAUDE.md, when present)
+ "## Project skills present" (from .claude/skills, when present)
+ "## Structural findings" (from fallow/semgrep --structural, when present)
+ output-contract.md
+ === BEGIN CODE === <diff or file contents> === END CODE ===
```

The dynamic sections (depth, language set, project context, payload) are built by the command in bash; the static sections live in `resources/` so editing the rubric is a one-file change.

## Severity vocabulary

Fixed three-tier — `CRITICAL` / `WARNING` / `INFO` — mapping to GSD finding IDs `CR-` / `WR-` / `IN-`. Performance findings are always `INFO` (out of v1 fix scope). The legacy "blocking / should-fix / ship-it" vocabulary is intentionally dropped so the `gsd-code-fixer` parser can consume the output.
