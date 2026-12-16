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
contents mirror `$HOME`; `README.md`, `setup.sh`, `machines/`, `templates/`, and `trees/` are
orchestration rather than packages.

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
dotfiles/` must update the `_.source` line.

`agent-env.sh` resolves the four agent-CLI credential paths from
`accounts.d/poindexter.conf` through `account-cli`, so they are written once
rather than copied into the tree config and the global `config.poindexter.toml`
as well. If `account-cli` is missing or the account will not resolve, the script
aborts the whole mise config with a nonzero status rather than letting the shell
fall through to the ambient work identity.

Then run `p-agent-setup` after installing or changing the personal mise profile
to refresh account-specific launchers.

## Multiple Sets

A machine can hold several dotfiles sets side by side by stowing each into its
own overlay target instead of the real home:

```text
~/.dotfiles/<name>/        the clone
~/.dotfiles/<name>.home/   its stow target, ZDOTDIR and STOW_TARGET
```

```bash
STOW_TARGET=~/.dotfiles/poindexter.home MACHINE=home \
  ~/.dotfiles/poindexter/setup.sh
~/.dotfiles/poindexter/scripts/dots-zshenv write ~/.dotfiles/poindexter.home
```

A plain `zsh` learns which set to load from one managed block in the user's own
`~/.zshenv`. With `ZDOTDIR` unset, zsh reads `~/.zshenv` first; the block sets
`ZDOTDIR` and sources the set's `.zshenv`, and zsh then reads `.zshrc` and the
rest from the set:

```sh
# >>> dots (managed by dotfiles scripts/dots-zshenv; do not edit) >>>
export ZDOTDIR="/home/user/.dotfiles/poindexter.home"
export STOW_TARGET="$ZDOTDIR"
[ -r "$ZDOTDIR/.zshenv" ] && . "$ZDOTDIR/.zshenv"
# <<< dots <<<
```

`scripts/dots-zshenv` is not a stow package: it runs from the clone, so it
works before any zsh config exists. `write <target>` creates or replaces the
block, keeps everything else in the file, and prints `changed` or `unchanged`.
`check <target>` exits 0 only if the block points at that target. `write`
refuses (exit 3) when `~/.zshenv` is a symlink, since it then belongs to
another repo, and (exit 2) when the target is missing or has no `.zshrc`.

From a loaded shell, `dots use <name>` switches to `~/.dotfiles/<name>.home`
for new shells, and `dots doctor` checks the block against the current
`ZDOTDIR` (and the global gitignore block, below).

When `ZDOTDIR` is an overlay (not `$HOME`), the set's `.zshenv` also points
the tools it carries config for at that overlay, each only if the set stows
it: `GIT_CONFIG_GLOBAL=$ZDOTDIR/.gitconfig`,
`DOCKER_CONFIG=$ZDOTDIR/.poindexter/docker`, and `$ZDOTDIR/.local/bin` on
`PATH` (the `bin` package, which holds docker's credential helper). Stowed into
`$HOME`, none of this applies. `GIT_CONFIG_GLOBAL` replaces `~/.gitconfig`
and `~/.config/git/config` entirely, so machine-only git settings (an editor,
a credential helper) go in `$ZDOTDIR/.gitconfig.local`.

### Global gitignore

No dotfiles set owns the global ignore file. This set's `.gitconfig` names no
`core.excludesfile`, so git reads its default, `~/.config/git/ignore` (or
`$XDG_CONFIG_HOME/git/ignore`), always in the real home. Each set on the
machine keeps one marked block there, and lines outside the blocks are yours:

```text
# >>> dotfiles:poindexter (managed, do not edit) >>>
...
# <<< dotfiles:poindexter <<<
```

`scripts/dots-gitignore` (`dots gitignore`, also run by `setup.sh`) writes the
parts from `git/gitignore.d/` for this OS, in this order:

| Part | OS | Content |
|---|---|---|
| `general` | all | nothing yet |
| `macos` / `linux` | Darwin / Linux | vendored from github/gitignore |
| `claude` | all | Claude Code per-machine state (`.claude/worktrees/`, `.claude/settings.local.json`) |
| `env` | all | dotenv files holding real values: `.env`, `.env.local`, `.env.*.local`, `.env.secrets` |

`env` matches only files that hold real values. Templates such as
`.env.example` and `.env.secrets.example` are deliberately not matched, so
they stay trackable with a plain `git add`. That is done by the choice of
patterns, not by a `!.env.example` exception, because negations are refused
(below).

`macos` and `linux` are vendored verbatim
from [github/gitignore](https://github.com/github/gitignore) at a pinned
commit, named in each file's header; the macOS file has two lines that end in
a carriage return byte, part of the filename, kept as is.
`dots gitignore update-upstream <commit> [macos|linux]` re-vendors them for you
to review with `git diff`; nothing updates them on its own. `dots doctor`
checks the block is present and current. Block content may not contain a line
starting with `!`: in a shared file one set's negation would undo another's
ignore. `gitignore.d/` is kept out of the stow by `git/.stow-local-ignore`.

Another set copies two scripts and one directory: `scripts/dots-block`
unchanged, `scripts/dots-gitignore` with its `SET` and `REFRESH` lines
changed, and `git/gitignore.d/` (with a `.stow-local-ignore` in its
package if that package is stowed). The block's markers are:

```text
# >>> dotfiles:<set> (managed, do not edit) >>>
# <<< dotfiles:<set> <<<
```

`dots-gitignore write | check | update-upstream <commit> [macos|linux]`:
the file is `${XDG_CONFIG_HOME:-$HOME/.config}/git/ignore`, the OS is
`uname -s` (override with `DOTS_OS`), the parts are read from
`../git/gitignore.d` relative to the script, and the exit codes are
`dots-block`'s.

`scripts/dots-block` is the block writer, also used by `dots-zshenv`. POSIX
sh, no dependencies beyond awk, cmp and mktemp:

```text
dots-block write|check <file> <begin-marker> <end-marker> [content-file...]
```

Content is the files concatenated in order, or stdin when none are named,
with bytes kept as they are (a missing final newline is added). `write`
creates or replaces the first block in place, drops later copies, keeps
everything else, creates the file (0644) and its directory if missing,
keeps an existing file's mode, and prints exactly `changed` or `unchanged`.
`check` writes nothing and passes only when exactly one block is present
and current.

Spacing: `write` leaves exactly one blank line before the begin marker and
one after the end marker, never inside the block, and none at the top or
bottom of the file. Blank lines (empty, or spaces and tabs only) already
touching the block collapse into that one, so two sets' adjacent blocks end
up separated by one blank line whichever writes last, and a rerun prints
`unchanged`. `check` compares only the block's own lines, so a block written
without the spacing still passes; the next `write` adds it.

| Exit | Meaning |
|---|---|
| 0 | written, unchanged, or check passed |
| 1 | check: file or block missing, duplicated, or not current |
| 3 | write: the file is a symlink or not a regular file |
| 4 | the file holds an unterminated block for these markers |
| 5 | content refused: a line starting with `!`, or a marker line |
| 64 | usage, an unreadable content file, or a backslash in a marker |

### Machine-local hooks

Two optional files in the **real** home, so they belong to the machine and
survive switching sets. Both are silent no-ops when absent, which is the normal
case.

| File | Sourced by | When |
|---|---|---|
| `~/.config/zsh-local/zprofile.zsh` | the set's `.zprofile` | every login shell, including `zsh -lc CMD` |
| `~/.config/zsh-local/zshrc.zsh` | the end of the set's `.zshrc` | every interactive shell, last of all, after every `conf.d` fragment and `mise activate`, so what it puts on `PATH` stays first |

An interactive login shell runs both, so hook content must be safe to source
twice. These are separate from the `~/.config/zsh-local/conf.d/` root the
loader reads, which lives under `ZDOTDIR` and so belongs to the set.

## Existing Machine Migration

Move repositories as complete directories so their `.git` metadata and local
state travel together. Move the dotfiles repository last, from outside it,
then restow packages from its new path. Update corresponding tree-marker
symlinks after all moves. Do not leave canonical clones under `~/Code`.

The Git config and `dots` wrapper contain a narrowly scoped fallback for the
current `~/Code/github.com/poindexter12` tree so identity remains safe during
the move. Remove those marked compatibility lines after migration is complete.

## Machine-local values

`setup.sh` copies `templates/homelab.env.example` to `~/.config/homelab/env`
on first run and never overwrites it. Fill in the real homelab endpoints there;
`zsh-base` exports them, and `llm-council`, `opencode` and mise read
`HOMELAB_LITELLM_URL` and `HOMELAB_INFERENCE_URL` instead of hardcoded hosts.

## Secrets

SSH private keys, tokens, credentials, and `.secrets.toml` files never enter
this repository. Stowed files may reference secret providers or machine-local
paths, but do not contain secret values.
