# poindexter12 dotfiles

Personal-identity configuration. Deliberately separate from the work dotfiles
(`joese-iarx/dotfiles`): neither repo references the other's accounts, so a
machine can have either, both, or one without the other.

## Current (mise-based)

| Path | Stows to | Purpose |
|---|---|---|
| `mise/.config/mise/config.poindexter.toml` | `~/.config/mise/` | Personal agent-CLI accounts, activated with `MISE_ENV=poindexter` |
| `trees/github.com/poindexter12/.mise.toml` | *symlinked manually* | Same accounts, selected automatically by directory |

```sh
stow -t ~ mise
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
- `joese-iarx/dotfiles` — work identity, plus the shared shell/mise/Claude
  configuration.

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
