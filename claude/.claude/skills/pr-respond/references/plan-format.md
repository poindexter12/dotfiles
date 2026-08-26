# Address Plan Format

`/pr-address-feedback` writes a JSON plan to `.pr-address-plan.json` in the repo working directory. The plan captures decisions from Phase 1 (Discuss) and tracks execution in Phase 2 (Address).

## Schema

```json
{
  "pr": 147,
  "platform": "github",
  "repo": "owner/repo",
  "pr_url": "https://github.com/owner/repo/pull/147",
  "generated_at": "2026-05-28T14:32:00Z",
  "entries": [
    {
      "thread_id": "PRRT_abc123",
      "file": "src/api/handler.ts",
      "line": 42,
      "start_line": 40,
      "author": "copilot[bot]",
      "author_type": "bot",
      "comment_summary": "Missing null check before .data access",
      "analysis": "Valid — response.data can be undefined when the API returns 204 No Content.",
      "recommendation": "fix",
      "decision": "fix",
      "proposed_change": "Add null coalescing before destructuring response.data",
      "reply_draft": "Fixed — added null guard before destructuring.",
      "status": "pending"
    },
    {
      "thread_id": "PRRT_def456",
      "file": "src/utils/transform.ts",
      "line": 18,
      "author": "reviewer-human",
      "author_type": "human",
      "comment_summary": "This catch block is too broad",
      "analysis": "Intentional — this is the top-level error boundary per ADR-007.",
      "recommendation": "pushback",
      "decision": "pushback",
      "proposed_change": null,
      "reply_draft": "Intentional — top-level error boundary per ADR-007. Narrowing this would let unhandled errors leak to the caller.",
      "status": "pending"
    },
    {
      "thread_id": "PRRT_ghi789",
      "file": "src/config/parser.ts",
      "line": 10,
      "author": "reviewer-human",
      "author_type": "human",
      "comment_summary": "Rename this variable",
      "analysis": "Style preference, not a defect.",
      "recommendation": "skip",
      "decision": "skip",
      "proposed_change": null,
      "reply_draft": null,
      "status": "skipped"
    }
  ]
}
```

## Field definitions

### entries[] fields

| Field | Type | Description |
|-------|------|-------------|
| `thread_id` | string | Platform thread/comment ID for replying and resolving |
| `file` | string | Relative file path |
| `line` | int | Primary line number |
| `start_line` | int/null | Start of range if multi-line |
| `author` | string | Comment author login |
| `author_type` | string | `"bot"` or `"human"` |
| `comment_summary` | string | What the reviewer asked for |
| `analysis` | string | Assessment of the comment's validity and context |
| `recommendation` | string | `"fix"`, `"pushback"`, or `"skip"` — what the analysis suggests |
| `decision` | string/null | `"fix"`, `"pushback"`, or `"skip"` — what the engineer chose. `null` if Phase 1 was interrupted before this entry. |
| `proposed_change` | string/null | Description of code change (only for `"fix"` decisions) |
| `reply_draft` | string/null | Reply text to post (for `"fix"` and `"pushback"` decisions) |
| `status` | string | `"pending"`, `"applied"`, `"replied"`, `"skipped"` |

### Status transitions

| Decision | Status flow |
|----------|-------------|
| `fix` | `pending` → `applied` (code changed) → `replied` (reply sent + thread resolved) |
| `pushback` | `pending` → `replied` (reply sent, thread left open) |
| `skip` | `skipped` (no action taken) |

## Lifecycle

1. Phase 1 writes `.pr-address-plan.json` with decisions and drafts
2. Engineer optionally reviews/edits the plan file directly
3. Phase 2 reads the plan, applies fixes, commits, pushes, then replies and resolves
4. Phase 2 updates `status` after each action (crash-safe)
5. On completion, the plan file is deleted
6. On re-run with existing plan, offers to resume Phase 2 or start fresh
