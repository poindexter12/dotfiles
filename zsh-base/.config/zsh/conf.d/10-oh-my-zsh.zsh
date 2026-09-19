export ZSH="$HOME/.oh-my-zsh"
ZSH_THEME="powerlevel10k/powerlevel10k"
# `mise` is deliberately NOT in this list. Its only job is
# `eval "$(mise activate zsh)"`, which 20-path.zsh already does -- and does
# better, because it first puts the right shims dir on PATH for the account.
# Activating twice does not double-register the hooks (add-zsh-hook dedupes),
# but each activate fires its own forced hook-env: measured 4 `mise hook-env`
# calls per startup with the plugin, 2 without. In the poindexter tree, where
# hook-env also runs account-cli through `_.source`, each call is ~0.7s.
# Completions are unaffected -- compinit finds the cached _mise either way.
plugins=(git docker 1password fzf zsh-autosuggestions zsh-syntax-highlighting)
[[ -r "$ZSH/oh-my-zsh.sh" ]] && source "$ZSH/oh-my-zsh.sh"
