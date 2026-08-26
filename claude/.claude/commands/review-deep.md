---
name: review-deep
description: (Deprecated) Merged into /review --deep. Prints a deprecation notice and directs you to the merged command. Use /review --deep instead.
argument-hint: [git-diff-args] [--depth quick|standard|deep] [--phase N] [--files a,b,c] [--structural]
model: claude-sonnet-4-6
allowed-tools: Read
---

# review-deep (deprecated)

> ⚠️ **Deprecated.** `review-deep` has merged into `/review --deep`. The four-model parallel fan-out, the shared adversarial rubric, and the GSD `REVIEW.md` output all live there now.

This alias does **not** run the review itself — it only redirects, so it is intentionally `Read`-only.

**Tell the user**, verbatim, then stop:

> ⚠️ `/review-deep` is deprecated and has merged into `/review --deep`. Re-run as `/review --deep <args>` (it takes the same `--depth`, `--phase`, `--files`, `--structural`, and git-diff arguments). This alias no longer executes the review.

Do not attempt to execute the review flow from here — all review logic is owned by `review.md` and the `code-review-rubric` skill. Running it requires the Bash/Write/Glob tools that `/review` declares; this stub deliberately does not.
