---
name: pr-merge-train
description: Drive a stack of dependent GitHub PRs to merged bottom-up — rebase the stack, converge each PR via /pr-converge, then squash-merge in order, retargeting each child's base as the one below lands.
argument-hint: "[<top-pr>] [--base <branch>] [--confirm-merge] [--max-iterations <n>] [--fix-policy submissive|guarded] [--reviewer <login>]"
allowed-tools: Bash, Read, Edit, Write, Glob, Grep, Task, Skill, AskUserQuestion
---

# pr-merge-train

Drive a **linear stack** of dependent GitHub PRs to merged, bottom-up. Rebase the stack, converge each PR, then squash-merge in order — retargeting each child's base onto `--base` (default `main`) as the one below it lands.

This is the **orchestrator**. It owns rebasing, ordering, and merging only. It delegates 100% of Copilot/CI/alert feedback to `/pr-converge` and reads back its status. Feedback and rebase conflicts are different layers and are never conflated.

## Arguments

| Flag | Default | Description |
|------|---------|-------------|
| `<top-pr>` | Current branch's PR | The top of the stack. Its base-chain is walked down to `--base` to derive the full ordered stack. |
| `--base <branch>` | `main` | The branch the stack ultimately lands on; the bottom of the walk. |
| `--confirm-merge` | off | Pause for `y/n` before each squash-merge. Off → **full auto-merge** (default). |
| `--max-iterations <n>` | `5` | Passed through to each `/pr-converge`. |
| `--fix-policy submissive\|guarded` | `submissive` | Passed through to each `/pr-converge`. |
| `--reviewer <login>` | `copilot` | Passed through to each `/pr-converge`. |

## Prerequisites

- Git repository whose remote points to GitHub.
- `gh` CLI authenticated with `repo` + `workflow` scope, configured as the git credential helper so pushes authenticate non-interactively in a headless run. When force-pushing a rebased branch, use `--force-with-lease` (never `--force`).
- A **clean linear stack**: each PR's base is the branch of the PR directly below it, down to `--base`. Independent or branching PR sets are rejected.

## Rebase conflict policy (the train's ONLY own failure surface)

Intra-stack conflicts are owned by you — you wrote both sides — so **auto-resolve aggressively: prefer the branch's own version for code it owns.** Do NOT halt on a conflict the stack created.

Halt and surface **only** a genuine semantic collision with a change that landed in `--base` **underneath** the stack — an external change requiring a real logic decision. That is the rare exception, not a routine branch.

## Behavior

### Phase A — Derive & rebase the stack (SERIAL)

1. Resolve `<top-pr>` (blank → current branch's PR). Walk its base-chain down to `--base`, building the ordered stack `[bottom … top]`. If any base points somewhere unexpected (not the PR below it, not `--base`), **bail** — not a clean linear stack.
2. In order, rebase each child onto its parent's current tip, **keeping base = parent** (stacked, not `main`). Apply the conflict policy above. Push each with `--force-with-lease` via the `gh` credential helper.
3. If a rebase surfaces a genuine external-decision conflict → log a GitHub issue, mark that PR and everything above it `blocked-by-dependency`, stop the rebase walk there, report.

### Phase B — Converge each PR (PARALLEL)

Fan out one **background agent per branch** (Task tool), each invoking `/pr-converge --pr <n> --max-iterations <n> --fix-policy <p> --reviewer <login>`, pinned to that branch's current remote tip. Collect each returned status (`converged | blocked | maxed-out`). A PR that returns non-converged keeps its `--on-block issue` GitHub issue; mark it and its dependents accordingly. (If worktrees prove unwieldy, fall back to sequential.)

### Phase C — Merge train (SERIAL, bottom-up)

Starting at the bottom of the stack, for each PR in order:

1. If the PR is `converged`: `gh pr merge <n> --squash --delete-branch` (title/body derived from the PR). If `--confirm-merge`, ask `y/n` first.
2. Retarget the next PR's base to `--base` (`gh pr edit <next> --base <base>`), rebase it onto `--base` (conflict policy as Phase A), push, re-run `/pr-converge` to re-green against the new base, then merge.
3. Repeat up the stack.

**Halt-above / merge-below (physics, not policy):** if PR N is `blocked`/`maxed-out`, merge everything that converged below N, then stop — PRs above N literally cannot merge onto an unmerged parent. Mark them `blocked-by-dependency` and report. Good work below the blocker is never thrown away.

## Return value

A per-PR report:

```
#<n> <branch>  →  merged | converged-not-merged | blocked(#issue) | blocked-by-dependency
```

…plus a one-line train summary (how far it got, where it stopped, why).

## Failure modes

- **Base-chain isn't linear** → bailed in Phase A before any mutation.
- **External change snuck into `--base`** → the one rebase conflict that halts; logged as an issue, train stops above it.
- **A PR won't converge** → its `pr-converge` issue is already filed; the train merges below it and marks dependents blocked-by-dependency.
- **Retarget/rebase onto `--base` reintroduces conflicts** in Phase C → same conflict policy; a genuine-decision conflict halts the train at that PR.

## Non-goals

- **Does not resolve Copilot/CI feedback itself** — delegates entirely to `/pr-converge`.
- **Does not handle non-linear or independent PR sets** — linear stacks only; bails otherwise.
- **Does not create PRs or branches** — operates on an existing stack.

## Rationale

A command, not a skill, because squash-merging into `main` is irreversible and must never auto-fire. Separate from `/pr-converge` so the two failure types stay in their own layers: feedback (inner command) vs. rebase conflicts and merge ordering (this command). Default full auto-merge matches the original hands-off workflow; `--confirm-merge` is the safety toggle for the one irreversible step. The `pr-` name prefix groups it with the other PR commands in `devx`.
