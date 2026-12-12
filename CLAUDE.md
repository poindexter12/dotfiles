# dotfiles

Personal dotfiles. Work configuration lives in a separate repository and never
enters this one.

## This is a public repository

Everything committed here is world-readable, including history. Keep private
details out of code, comments, docs, commit messages and file names:

- No secrets of any kind, and no 1Password `op://` paths, vault or item names.
- No internal IPs, LAN hostnames, or details of other projects' environments.
  Project-specific settings belong in that project's `.claude/`, not in the
  global `claude/` package.
- No hardcoded home directory: use `$HOME` in shell-run commands and
  `{{env.HOME}}` in mise config.
- Machine-specific values go in gitignored files (`CLAUDE.local.md`,
  `.secrets.toml`), never in tracked ones.

Existing exceptions, kept because the config needs them: the homelab
`*.home.arpa` endpoints in `llm-council` and `opencode` (llm-council does not
expand env vars in `base_url`), and the `jacaranda-inventory` marketplace
directory path in `claude/.claude/settings.json`. Do not add more.

## Environment-specific values live in CLAUDE.local.md

`CLAUDE.local.md` (gitignored, one per machine) holds the values this file
deliberately does not name: the personal commit identity, and the work
identifiers that must never appear here. Read it before committing. If it is
missing, stop and ask for those values; do not guess or commit without them.

@CLAUDE.local.md

## No work identity, ever

Nothing tied to the work account belongs in this repo.

- **Commit only as the personal identity** named in `CLAUDE.local.md`. Before
  every commit, check `git var GIT_AUTHOR_IDENT` and
  `git var GIT_COMMITTER_IDENT`. An exported `GIT_AUTHOR_EMAIL` or
  `GIT_COMMITTER_EMAIL` outranks the repo's `includeIf` identity, so a session
  that started in a work tree can silently author here as the work account. If
  either is wrong, stop and fix the environment; do not commit.
- **Never write work account details into files, paths, comments or commit
  messages**: work email addresses, usernames, org, repo or tenant names, work
  hostnames and machine names. Describe them generically ("the work login",
  "the work dotfiles repository", "the work account dir").
- **Before pushing**, grep what is outgoing for every forbidden identifier
  listed in `CLAUDE.local.md`:
  `git log -p origin/main..HEAD | grep -iE '<pattern>'` must print nothing,
  and `git log origin/main..HEAD --format='%ae %ce'` must show only the
  personal address.

History was scrubbed of work identifiers on 2026-12-12 (`filter-branch`, force
push). Do not reintroduce them.
