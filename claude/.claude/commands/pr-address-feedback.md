---
name: pr-address-feedback
description: Analyze unresolved PR review comments with the engineer, decide how to address each, then apply fixes, reply, and resolve in one atomic pass.
argument-hint: "[--pr <id|url>] [--auto]"
allowed-tools: Bash, Read, Edit, Write, Glob, Grep, AskUserQuestion
---

# pr-address-feedback

Analyze unresolved PR review comments, discuss each with the engineer, then execute all decisions: apply fixes, commit, push, reply, and resolve threads. Replies land alongside the code, not before it.

## Arguments

| Flag | Default | Description |
|------|---------|-------------|
| `--pr` | Detect from current branch | PR number or URL |
| `--auto` | Off | Skip discussion — analyze and execute without pausing for decisions |

## Prerequisites

- Git repository with a remote pointing to GitHub
- `gh` CLI authenticated with repo scope
- Current branch should be the PR's head branch
- Working tree is clean (no uncommitted changes)

## Behavior

Load the `p-pr-respond` skill and its reference files before proceeding. (GitHub-only.)

### Resume detection

Before starting, check for an existing `.pr-address-plan.json`:

- If found and all entries have decisions recorded → offer: "Found a plan from a previous run with N pending actions. **Resume execution** or **start fresh**?"
- If found with no decisions → stale or failed Phase 1. Offer: "Found an incomplete plan. **Discard and start fresh**?"
- If not found → start from Phase 1.

---

### Phase 1 — Discuss

This phase has no side effects. No replies are sent, no code is changed, no threads are resolved.

#### 1.1 Resolve the PR

Load `skills/p-pr-respond/references/github-pr.md`. (GitHub only — `gh` CLI authenticated with repo scope.)

Resolve the PR number:
- If `$ARGUMENTS` contains `--pr` with a URL, extract the PR number
- If `--pr` is a number, use directly
- If not provided: `gh pr view --json number -q .number`

#### 1.2 Fetch unresolved threads

Use the GraphQL query from `skills/p-pr-respond/references/github-pr.md` to fetch all review threads.

Filter to unresolved, non-outdated threads only.

If no threads found, report and stop.

Display: "Found N unresolved comments on PR #NUMBER (TITLE)"

#### 1.3 Classify commenters

For each thread's author, classify as bot or human using `skills/p-pr-respond/references/bot-detection.md`.

Display classification summary:
```
Bot comments: N (copilot[bot]: 3, dependabot[bot]: 1)
Human comments: M (username1: 2, username2: 1)
```

#### 1.4 Analyze and discuss each comment

For each comment, in order of appearance:

**1.4a. Gather context**
- Read the file at the referenced path and lines
- Read the comment body and diff hunk for context

**1.4b. Analyze**
Evaluate whether to fix or push back.

**Fix** when:
- Suggestion improves quality, readability, or correctness
- Fix is low-risk and straightforward
- Missing error handling, null checks, edge cases
- Style/naming aligns with project conventions

**Push back** when:
- Fix would break functionality or introduce a bug
- Conflicts with project conventions or architecture
- Misunderstands intent or context
- Adds unnecessary complexity
- False positive from static analysis

**1.4c. Present for decision (unless --auto)**

If `--auto` is NOT set, present each comment:

```
## Comment N/TOTAL from @AUTHOR [bot|human] on FILE:LINE

> [reviewer's comment text]

**Analysis:** [what the comment is asking for and whether it's valid]
**Recommendation:** Fix | Push back
**If fix:** [description of proposed code change]
**If pushback:** [draft reply explaining why current code is correct]

→ Fix / Push back / Skip?
```

Wait for user decision on each comment. User can:
- **Fix** — accept the proposed change (or describe a different fix)
- **Push back** — accept the draft reply (or edit it)
- **Skip** — ignore this comment entirely

If `--auto` IS set, use the analysis recommendation without pausing. Treat uncertain classifications as "skip" in auto mode (safer than guessing).

#### 1.5 Write plan

Write `.pr-address-plan.json` to the repo working directory using the schema from `skills/p-pr-respond/references/plan-format.md`.

Display summary before proceeding:
```
Plan written:
  Fix: N comments (code changes needed)
  Push back: M comments (replies only)
  Skipped: K comments

Proceed to apply? (yes / review plan / abort)
```

If `--auto`, proceed without pausing. Otherwise wait for confirmation.

---

### Phase 2 — Address

This phase has side effects: code changes, commits, pushes, API calls.

#### 2.1 Verify working tree

Check `git status` — working tree must be clean. If dirty:
> Working tree has uncommitted changes. Commit or stash before proceeding.

#### 2.2 Apply code fixes

For each entry in the plan where `decision` is `"fix"` and `status` is `"pending"`:

1. Read the file at the specified path and lines
2. Apply the change described in `proposed_change`
3. Keep changes minimal and focused — address exactly what the comment asked for
4. Update the plan entry `status` to `"applied"` and write plan to disk (crash-safe)

#### 2.3 Commit and push

If any fixes were applied:

1. Stage only the modified files (specific paths, not `git add -A`)
2. Commit with message:
   ```
   Address PR review feedback

   - [brief description of fix 1] (comment by @author on file:line)
   - [brief description of fix 2] (comment by @author on file:line)
   ```
3. Push to the remote branch

#### 2.4 Reply and resolve

After the push succeeds (so reviewers see the code when they read the reply):

**For each "fix" entry:**
1. Reply to the thread: "Fixed — [brief description of what changed]."
2. Resolve the thread via platform API.

**For each "pushback" entry:**
1. Reply to the thread with the approved pushback text.
2. Do NOT resolve — leave for the reviewer to accept or continue discussion.

Update plan entries to `status: "replied"`.

#### 2.5 Cleanup and summary

Delete the plan file.

Display a combined summary:

| # | File | Line | Author | Type | Decision | Status |
|---|------|------|--------|------|----------|--------|
| 1 | src/api/handler.ts | 42 | copilot[bot] | bot | Fix | Applied + resolved |
| 2 | src/utils/transform.ts | 18 | reviewer | human | Pushback | Replied |
| 3 | src/config/parser.ts | 10 | reviewer | human | Skip | — |

```
Fixed: N comments across M files
Pushed back: K comments (threads left open for reviewer)
Skipped: J comments
Committed and pushed to BRANCH.
```

## Failure modes

| Failure | Phase | Detection | Response |
|---------|-------|-----------|----------|
| `gh` not authenticated | 1 | GraphQL returns 401 | Tell user: `gh auth login` |
| Remote not GitHub | 1 | No GitHub remote | Tell user this command is GitHub-only |
| No unresolved threads | 1 | Empty thread list | Report and stop |
| Dirty working tree | 2 | `git status` shows changes | Tell user to commit or stash |
| Push fails (auth) | 2 | Git push error | Tell user to re-authenticate |
| Push fails (protected branch) | 2 | Branch protection error | Tell user to check branch settings |
| Push succeeds but reply fails | 2 | API error on reply | Report which threads need manual reply. Code is already pushed. |
| Partial fix application | 2 | Error during code edit | Plan tracks per-entry status. Re-run to resume from failed entry. |
| Plan exists from prior run | 1 | `.pr-address-plan.json` found | Offer resume or fresh start |

## Non-goals

- Does NOT modify code without engineer approval (unless `--auto`)
- Does NOT resolve pushback threads — reviewer decides whether to accept
- Does NOT create new PR reviews — only responds to existing threads
- Does NOT handle merge conflicts — if the branch is behind, tell the user to rebase first

$ARGUMENTS
