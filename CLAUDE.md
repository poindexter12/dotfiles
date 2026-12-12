# poindexter12/dotfiles

Personal dotfiles. Work configuration lives in a separate repository and never
enters this one.

## No work identity, ever

This repo may become public. Nothing tied to the work account belongs in it.

- **Commit only as the personal identity.** Before every commit, check
  `git var GIT_AUTHOR_IDENT` and `git var GIT_COMMITTER_IDENT`; both must show
  `poindexter12@gmail.com`. An exported `GIT_AUTHOR_EMAIL`/`GIT_COMMITTER_EMAIL`
  outranks the repo's `includeIf` identity, so a session that started in a
  work tree can silently author here as the work account. If either is wrong,
  stop and fix the environment; do not commit.
- **Never write work account details into files, comments or commit
  messages**: work email addresses, work GitHub/Azure/SSO usernames, work org
  or tenant IDs, work hostnames. Describe them generically ("the work login",
  "the work address") instead.
- **Before pushing**, confirm nothing slipped in:
  `git log origin/main..HEAD --format='%ae %ce'` shows only the personal
  address, and `git diff origin/main..HEAD` adds no work identifiers.

Work addresses were scrubbed from history on 2026-12-12 (`filter-branch`, force
push). Do not reintroduce them.
