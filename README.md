# poindexter12 dotfiles

Personal-identity configuration. Deliberately separate from the work dotfiles
(`joese-iarx/dotfiles`): neither repo references the other's accounts, so a
machine can have either, both, or one without the other.

## Current (mise-based)

| Path | Stows to | Purpose |
|---|---|---|
| `mise/.config/mise/config.poindexter.toml` | `~/.config/mise/` | Personal mise profile and isolated agent-CLI toolchain |
| `opencode/.config/opencode/config.poindexter.json` | `~/.config/opencode/` | Personal OpenCode provider routing overlay |
| `zsh-base/.config/zsh/` | `~/.config/zsh/` | Personal/base Zsh root for multi-root runtime composition |
| `trees/github.com/poindexter12/.mise.toml` | *symlinked manually* | Same accounts, selected automatically by directory |

```sh
stow -t ~ mise
stow -t ~ opencode
stow -t ~ zsh-base
# --no-folding: ~/.config/llm-council/config/ collects this repo's base files
# plus joese-iarx/dotfiles' conf.d/iarx.yaml, so the dir must stay real.
stow -t ~ --no-folding llm-council
ln -sfn ~/Code/github.com/poindexter12/dotfiles/trees/github.com/poindexter12/.mise.toml \
        ~/Code/github.com/poindexter12/.mise.toml
```

`trees/` is not stowed because those files live under `~/Code/`, outside
stow's target root.

### Related

- `poindexter12/agent-accounts` — the `p-*`/`w-*` launchers and the per-CLI
  trap table. Logic, shared by both identities.
- `joese-iarx/dotfiles` — work identity, plus the Zsh bootstrap and work root.

## Agent CLIs

The personal mise profile provisions an isolated toolchain under
`~/.poindexter/mise`:

- `opencode`
- `claude`
- `antigravity`
- `codex`
- `copilot`

`agent-accounts` provides the account-specific `p-*` launchers. Run
`p-agent-setup` after installing or changing the profile to refresh the
launchers and check for missing tools or broken symlinks.

Set `MISE_ENV=poindexter` before starting the shell (or use the existing
account selector) so mise activation uses `~/.poindexter/mise/shims`.

Personal OpenCode commands and plugins use `~/.config/opencode-poindexter`; the
work OpenCode instance does not load them. The council installer must run with
the personal profile active.

Google Antigravity's current terminal client is provisioned as `antigravity`.
Its `p-antigravity` launcher is explicit but cannot isolate credentials because
Antigravity currently uses shared credentials.

## Zsh Multi-Root Semantics

The active shell bootstrap lives in `joese-iarx/dotfiles`, but the personal/base
Zsh root lives here under `zsh-base/.config/zsh/`.

See `zsh-base/.config/zsh/README.md` for the root contract and ownership ranges.

- `conf.d/` fragments are additive across all enabled roots.
- Fragment names must use `NN-name.zsh` and are sourced in one merged global
  filename order.
- Duplicate numeric prefixes across enabled roots are lint errors.
- `functions/` and `completions/` use normal Zsh `fpath` precedence:
  machine-local > work > personal > system.
- Machine-local overrides live outside git at `~/.config/zsh-local/`.

### Secrets

`.secrets.toml` files are gitignored. They hold real tokens, are loaded by
mise via `_.file`, and the values belong in 1Password per the storage
convention in the global `CLAUDE.md`.

---

## Legacy (2022, unreviewed)

Everything below predates the above and has not been touched since August
2022. It is a fork of [haacked/dotfiles](https://github.com/haacked/dotfiles),
itself derived from holman/dotfiles, and uses a `script/bootstrap` +
`*.symlink` convention rather than stow. **It is not currently installed on
any machine** — see the open issue for auditing what is still worth keeping.

# haacked dotfiles

Your dotfiles are how you personalize your system. These are mine.

They're so personal I copied much of them from https://github.com/holman/dotfiles/edit/master/README.md including the approach to install them.

## Install

Run this:

```sh
git clone https://github.com/haacked/dotfiles.git ~/.dotfiles
cd ~/.dotfiles
script/bootstrap
```

This will symlink the appropriate files in `.dotfiles` to your home directory.
Everything is configured and tweaked within `~/.dotfiles`.

The main file you'll want to change right off the bat is `zsh/zshrc.symlink`,
which sets up a few paths that'll be different on your particular machine.

`dot` is a simple script that installs some dependencies, sets sane macOS
defaults, and so on. Tweak this script, and occasionally run `dot` from
time to time to keep your environment fresh and up-to-date. You can find
this script in `bin/`.

### ZSH

Add the following to the bottom of your `~/.zshrc` file:

```bash
if [ -f ${HOME}/.dotfiles/zsh/.bash_exports ]; then
  . ${HOME}/.dotfiles/zsh/.bash_exports
fi
```
