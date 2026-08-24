# Personal/Base Zsh Root

This is the lowest-precedence user root in the runtime multi-root Zsh setup.

Location when stowed:

```text
~/.config/zsh/
```

Semantics:

- `init.zsh` is the root entrypoint used by the top-level `~/.zshrc` bootstrap.
- `lib/loader.zsh` contains the multi-root loader and diagnostics.
- `conf.d/*.zsh` fragments are additive.
- Fragments must be named `NN-name.zsh`.
- Base ownership range is `00-39`.
- Functions and completions are lower precedence than work and local roots.

Order model:

- `conf.d`: later sourced fragment definitions win.
- `fpath`: first matching function/completion wins.

Expected sibling roots:

- `~/.config/zsh-work/`
- `~/.config/zsh-local/`
