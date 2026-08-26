---
name: pr-converge
description: Drive a single GitHub PR to all-green by autonomously resolving Copilot review threads, CI failures, and code-scanning alerts in a push-review-fix loop until converged or blocked.
argument-hint: "[--pr <id|url>] [--max-iterations <n>] [--fix-policy submissive|guarded] [--on-block issue|stop|continue-silent] [--reviewer <login>] [--pre-review review|review-deep|none] [--verify <cmd>] [--ci-timeout <dur>]"
allowed-tools: Bash, Read, Edit, Write, Glob, Grep, Skill
---

# pr-converge

Drive ONE GitHub PR to all-green. Push → wait for CI → re-request the AI reviewer (Copilot) → wait for a fresh review on the head SHA → collect every signal → fix submissively → reply + resolve → loop until converged or blocked.

This is the reusable **atom**. It is stack-blind and merge-blind — it converges a single PR and nothing else. `/pr-merge-train` calls it once per branch.

## Arguments

| Flag | Default | Description |
|------|---------|-------------|
| `--pr <id\|url>` | Detect from current branch | PR number or URL. Blank → the PR whose head is the current branch. |
| `--max-iterations <n>` | `5` | Hard cap on push→review→fix loops before declaring `maxed-out`. |
| `--fix-policy submissive\|guarded` | `submissive` | `submissive`: fix everything Copilot/CI flags. `guarded`: fix only clear-cut items, flag judgment calls instead of guessing. |
| `--on-block issue\|stop\|continue-silent` | `issue` | What to do when blocked: `issue` logs a GitHub issue and returns; `stop` halts and reports; `continue-silent` records in the return payload only. |
| `--reviewer <login>` | `copilot` | The bot login whose fresh review on the head SHA is the convergence signal. Re-requested each iteration. |
| `--pre-review review\|review-deep\|none` | `review` | Local pre-flight on the diff **before the first push only**. Invokes `/review` (fast) or `/review-deep` (4-model). Graceful skip if the Copilot CLI is absent. |
| `--verify <cmd>` | none | Optional fast local check run before each commit (e.g. `"cargo test"`, `"npm test"`). **CI is the real gate** — this only saves a cloud round. No stack is assumed. |
| `--ci-timeout <dur>` | `30m` | Max wait for a CI rollup (or a reviewer response) before treating the PR as blocked. |

## Prerequisites

- Git repository whose remote points to GitHub.
- `gh` CLI authenticated with `repo` + `workflow` scope, configured as the git credential helper so pushes authenticate non-interactively (a plain `git push` over an SSH remote fails in a headless run — route it through the `gh` helper).
- An **existing, open PR** for the target branch. This command does not create PRs.
- **Clean working tree** — refuse to start if there are uncommitted changes.

## Convergence criteria (fixed — not configurable)

A PR is **converged** when ALL hold on the current head SHA:
1. Every CI check has concluded `SUCCESS` (or `NEUTRAL`/`SKIPPED`).
2. Zero unresolved review threads — query `isResolved == false` **only**. Do NOT filter `isOutdated`; outdated-but-open Copilot threads are real feedback.
3. Zero open, attributable CodeQL / Dependabot / code-scanning alerts introduced by this PR.

## Behavior

Load the `p-pr-respond` skill before starting — it is the per-iteration fix+reply+resolve engine; this command supplies the loop around it. (GitHub-only.)

### Phase 0 — Resolve target & pre-flight

1. Resolve `--pr` (blank → current branch's PR). Validate it exists and is open; if not, **bail immediately** — caller error, not a convergence block.
2. Refuse if the working tree is dirty.
3. If `--pre-review` ≠ `none`: run `/review` (or `review-deep`) on the diff. If the Copilot CLI is not installed, print `Copilot CLI not installed — skipping pre-review` and continue. Apply the local findings (per `--fix-policy`), commit.

### Phase 1 — Converge loop (max `--max-iterations`)

Each iteration:

1. **Push** the branch headlessly via the `gh` credential helper.
2. **Wait for the CI rollup to COMPLETE** (up to `--ci-timeout`). Timeout → blocked.
3. **Re-request** the `--reviewer` review on the current head SHA (requested-reviewers API). On the first iteration, verify the re-request actually triggers a review before trusting it on later iterations.
4. **Wait** for the reviewer's review to land on the current head SHA (up to `--ci-timeout`). Timeout / reviewer never responds → blocked.
5. **Collect**: CI conclusions, unresolved threads (`isResolved == false`, including outdated), open attributable alerts.
6. **Converged?** (all three criteria) → return `converged`.
7. **Else fix** per `--fix-policy` using `p-pr-respond`: change code, run `--verify` if set, commit. Push back ONLY when a fix would violate a LOCKED decision, a documented invariant, a `specs/` contract, or weaken a security control — on pushback, reply with rationale, do **not** resolve the thread, treat as a block. Reply to fixed threads only **after** the push lands, then resolve. Loop.

### Phase 2 — Resolution

- **Converged** → return status `converged` with the head SHA and a one-line summary.
- **Blocked** (timeout, or a fix needs a genuine logic/security decision) → apply `--on-block`. For `issue`: open a GitHub issue titled `pr-converge blocked: PR #<n> — <reason>`, body = the specific threads/checks/decision that blocked it, label it, link the PR; then return `blocked(#<issue>)`. **Move on — never hang or guess.**
- **Max iterations hit** without converging → return `maxed-out` (and log an issue if `--on-block issue`).

## Return value

A structured status the caller (you, or `/pr-merge-train`) can branch on:

```
status:   converged | blocked | maxed-out
pr:       <number>
head:     <sha>
issue:    <number|null>     # set when --on-block issue fired
reason:   <one line>        # set when not converged
```

## Failure modes

- **Reviewer never reviews / re-request silently no-ops** → caught by `--ci-timeout`; returns `blocked`, not an infinite wait. Verify the trigger on iteration 1.
- **Flapping CI** (passes then fails on retry) → each iteration re-reads the rollup; a genuinely flaky check that won't settle inside `--max-iterations` returns `maxed-out`.
- **Fix oscillation** (Copilot re-flags a just-"fixed" thread) → the iteration cap bounds it; oscillation surfaces as `maxed-out` with the thread cited.
- **Resolving threads before the fix lands** → forbidden; reply+resolve happen only after the push succeeds.

## Non-goals

- **Does not merge the PR.** Convergence ≠ merge.
- **Does not rebase or manage stacked-branch bases.** Single PR, stack-blind — that's `/pr-merge-train`'s job.
- **Does not create the PR or branch.** Operates on an existing, open PR only.

## Rationale

A command, not a skill, because it force-pushes commits and writes review replies — irreversible, outward-facing actions that must never auto-fire on context detection. Distinct from `/pr-address-feedback` (a human-in-the-loop **single snapshot** pass): this is the autonomous **loop** around that pass, gated on CI rollup and a fresh AI-reviewer verdict per iteration. Both share the `p-pr-respond` engine; only the control flow differs. The verify gate is CI rather than a hardcoded toolchain so the command is stack-agnostic and redistributable.
