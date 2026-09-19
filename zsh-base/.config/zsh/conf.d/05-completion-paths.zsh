[[ -d "$HOME/.docker/completions" ]] && fpath=("$HOME/.docker/completions" $fpath)

# Cache dir for completions we generate ourselves rather than eval at startup
# (see 30-shell.zsh). It must go on fpath HERE, before oh-my-zsh runs compinit
# in 10-oh-my-zsh.zsh -- anything added after that is never scanned.
_zsh_comp_cache="${XDG_CACHE_HOME:-$HOME/.cache}/zsh/completions"
[[ -d "$_zsh_comp_cache" ]] && fpath=("$_zsh_comp_cache" $fpath)
