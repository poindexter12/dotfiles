---
name: pr-respond
description: Reference material for PR feedback workflows — GitHub PR API, bot detection rules, and address plan schema. Loaded by pr-address-feedback, not triggered independently.
disable-model-invocation: true
---

# pr-respond (skill reference)

PR-specific reference material loaded by `pr-address-feedback`. Not triggered independently.

## Non-goals

- Does not trigger on user queries — the command owns the trigger boundary

## Environment assumptions

- Git repository with a remote pointing to GitHub
- `gh` CLI authenticated with repo scope
- Current branch should be the PR's head branch

## Platform

GitHub only — use `references/github-pr.md`.

## Bot detection

See `references/bot-detection.md` for classification rules. Default: if uncertain, treat as human (requires approval). In `--auto` mode, uncertain classifications are skipped.

## Address plan format

See `references/plan-format.md` for the `.pr-address-plan.json` schema written and consumed by `/devx:pr-address-feedback`.
