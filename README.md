# poindexter12 dotfiles

Personal-identity configuration. Deliberately separate from the work dotfiles
(`joese-iarx/dotfiles`): neither repo references the other's accounts, so a
machine can have either, both, or one without the other.

## Layout

| Path | Stows to | Purpose |
|---|---|---|
| `mise/.config/mise/config.poindexter.toml` | `~/.config/mise/` | Personal agent-CLI accounts, activated with `MISE_ENV=poindexter` |
| `trees/github.com/poindexter12/.mise.toml` | *symlinked manually* | Same accounts, selected automatically by directory |

```sh
stow -t ~ mise
ln -sfn ~/Code/github.com/poindexter12/dotfiles/trees/github.com/poindexter12/.mise.toml \
        ~/Code/github.com/poindexter12/.mise.toml
```

`trees/` is not stowed because those files live under `~/Code/`, outside
stow's target root.

## Related

- `poindexter12/agent-accounts` — the `p-*`/`w-*` launchers and the trap
  table for each CLI. Logic, shared by both identities.
- `joese-iarx/dotfiles` — work identity, and the shared shell/mise/Claude
  configuration.

## Secrets

`.secrets.toml` files are gitignored. They hold real tokens and are loaded by
mise via `_.file`; the values belong in 1Password per the storage convention
in the global `CLAUDE.md`.
