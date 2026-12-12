# poindexter12 dotfiles

Personal configuration managed by GNU Stow. Source repositories mirror their
remote URL beneath a context root, so repository location determines Git
identity and account-aware tooling without per-repository setup.

## Source Tree

Canonical repository paths use this pattern:

```text
~/src/<context>/<host>/<organization-or-user>/<repository>
```

```text
~/src/
├── work/
│   ├── github.com/<org>/<repo>/
│   ├── dev.azure.com/<org>/<project>/<repo>/
│   └── gitlab.com/<org>/<repo>/
├── home/
│   ├── github.com/poindexter12/dotfiles/
│   └── gitlab.com/<org>/<repo>/
└── scratch/
```

Azure DevOps keeps its extra project level. Throwaway repositories belong
under `~/src/scratch`; canonical work and personal clones never do. Use the
`clone` shell function instead of choosing a destination manually:

```bash
clone home git@github.com:poindexter12/some-repo.git
clone work git@github.com:work-org/some-repo.git
```

The helper accepts `work`, `home`, or `scratch`, understands HTTPS and common
SSH clone URLs, creates parent directories, and normalizes the local
`personal-github` and `github-work` aliases back to `github.com` in the path.

## Git Identity

`git/.gitconfig` conditionally loads identity by source-tree context:

```ini
[includeIf "gitdir:~/src/work/"]
    path = ~/.gitconfig-work
[includeIf "gitdir:~/src/home/"]
    path = ~/.gitconfig-home
```

`git-home` contains the personal identity. Personal GitHub SSH URLs are
rewritten through the existing `personal-github` SSH host, whose key selection
remains in `~/.ssh/config.d`; private key paths and signing keys are
intentionally not stored here. Machine-only Git settings may go in the
optional, untracked `~/.gitconfig.local` included by the base config.

The work include target, `~/.gitconfig-work`, is owned and stowed exclusively
by the separate work dotfiles repository. This repository never stows work configuration.

## Packages

Every configuration directory at repository root is a Stow package. Its
contents mirror `$HOME`; `README.md`, `setup.sh`, `machines/`, `script/`, and
`trees/` are orchestration or legacy content rather than packages.

| Package | Purpose |
|---|---|
| `git` | Shared Git behavior and context includes |
| `git-home` | Personal identity and GitHub SSH routing |
| `zsh-base` | Composable personal Zsh runtime and source-tree helpers |
| `zsh-shell` | Top-level Zsh bootstrap for personal-only machines |
| `mise` | Personal mise profile and isolated agent toolchain |
| `opencode` | Personal OpenCode provider routing |
| `agent-accounts` | Personal agent-account definition |
| `bin` | Personal account setup commands in `~/.local/bin` |
| `docker` | Personal `DOCKER_CONFIG` (GHCR via the `gh-poindexter` credential helper) |
| `llm-council` | Personal council configuration |

`dots` is the shell wrapper for direct package operations:

```bash
dots zsh-base
dots -D zsh-base
dots -R zsh-base
```

It always uses `--no-folding`, leaving directories such as `~/.config` real so
other repositories and applications can safely add sibling files.

## MCP Servers

Both agent CLIs get the same servers, wired from one launcher per server in
`bin/.local/bin` so the tool configs carry a command name and nothing else.
`obsidian-mcp` runs `mcp-obsidian` against the vault mounted at
`~/Documents/Obsidian`, reading the Local REST API key the plugin minted on
this machine; no key lives in this repo.

| Tool | Source of truth | How it loads |
|---|---|---|
| OpenCode | `mcp` block in `opencode/.config/opencode/config.poindexter.json` | Natively, via `OPENCODE_CONFIG` |
| Claude Code | `claude/.claude/mcp.json` | `claude-mcp-sync` pushes it into the account's user scope |

Claude Code never reads `mcp.json` from its config directory; user-scope
servers live in `.claude.json`, live state no repo can own. After changing
`claude/.claude/mcp.json`:

```bash
CLAUDE_CONFIG_DIR=~/.poindexter/claude claude-mcp-sync
```

## Bootstrap

On a fresh personal-only machine:

```bash
mkdir -p ~/src/home/github.com/poindexter12
git clone https://github.com/poindexter12/dotfiles.git \
  ~/src/home/github.com/poindexter12/dotfiles
cd ~/src/home/github.com/poindexter12/dotfiles
MACHINE=home ./setup.sh
```

`setup.sh` creates `~/src/{work,home,scratch}`, pre-creates no-folding config
directories, locks down `~/.ssh`, then stows each package listed in
`machines/<machine>.txt`. Without `MACHINE`, the short hostname is used. Add a
manifest named for a new host when its package set differs from `home`.

`machines/mixed.txt` (`MACHINE=mixed ./setup.sh`) describes a mixed-context Mac. Its
shared Git package, top-level Zsh bootstrap, and work runtime come from the
separate work dotfiles repository, while this repository stows only
personal packages. Both repositories may target `$HOME` because they own
different files.

The organization-level mise marker remains in
`trees/github.com/poindexter12/.mise.toml`. Install it after cloning:

```bash
ln -sfn \
  ~/src/home/github.com/poindexter12/dotfiles/trees/github.com/poindexter12/.mise.toml \
  ~/src/home/github.com/poindexter12/.mise.toml
```

Only that one file is linked. Its sibling `agent-env.sh` stays in the repo and
is addressed by absolute path, because mise resolves a relative `_.source`
against the symlink's directory rather than the config's real one — and a source
script mise cannot find sets nothing and says nothing. That absolute path names
this clone's location, so a clone anywhere but `~/Code/github.com/poindexter12/
dotfiles/` must update the `_.source` line (the rest of the file already
hardcodes `/Users/joese`, so this changes nothing about portability).

`agent-env.sh` resolves the four agent-CLI credential paths from
`accounts.d/poindexter.conf` through `account-cli`, so they are written once
rather than copied into the tree config and the global `config.poindexter.toml`
as well. If `account-cli` is missing or the account will not resolve, the script
aborts the whole mise config with a nonzero status rather than letting the shell
fall through to the ambient work identity.

Then run `p-agent-setup` after installing or changing the personal mise profile
to refresh account-specific launchers.

## Existing Machine Migration

Move repositories as complete directories so their `.git` metadata and local
state travel together. Move the dotfiles repository last, from outside it,
then restow packages from its new path. Update corresponding tree-marker
symlinks after all moves. Do not leave canonical clones under `~/Code`.

The Git config and `dots` wrapper contain a narrowly scoped fallback for the
current `~/Code/github.com/poindexter12` tree so identity remains safe during
the move. Remove those marked compatibility lines after migration is complete.

## Secrets

SSH private keys, tokens, credentials, and `.secrets.toml` files never enter
this repository. Stowed files may reference secret providers or machine-local
paths, but do not contain secret values.

## Legacy

`script/`, the root-level `zsh/`, and several old utility files predate the
Stow setup and are retained only for reference. They are not listed in machine
manifests and must not be used for new installations.
