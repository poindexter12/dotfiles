# Bot Detection Rules

Classify each comment author as **bot** or **human**. Bots get auto-handled; humans get draft+approve.

## Layer 1: Known bots (definite)

GitHub logins containing any of these (case-insensitive):
- `copilot`
- `dependabot`
- `renovate`
- `codecov`
- `sonarcloud`
- `snyk`
- `github-actions`
- `mergify`
- `greenkeeper`

## Layer 2: Structural signals (definite)

- GitHub: login ends with `[bot]` suffix → definite bot
- GitHub: `gh api users/LOGIN -q '.type'` returns `"Bot"` → definite bot

## Layer 3: Inference heuristics (probable)

If layers 1-2 don't match, check:

- Is the author a repo collaborator? (`gh api repos/OWNER/REPO/collaborators`) → likely human
- Is the author in the org? → likely human
- Was the author added as a PR reviewer by a human? → likely human
- Does the author have zero public repos and a generated-looking username? → possibly bot

## Uncertain classification

If no layer produces a confident result:
- Default to **human** (safer — requires approval)
- Surface to user: "Not sure if [author] is a bot or human. Treating as human. Pass `--auto` to override."
- Let user confirm or reclassify before proceeding
