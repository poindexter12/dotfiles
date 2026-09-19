HISTSIZE=100000
SAVEHIST=100000
setopt HIST_IGNORE_DUPS
setopt HIST_IGNORE_SPACE
setopt SHARE_HISTORY
setopt INC_APPEND_HISTORY
setopt EXTENDED_HISTORY

ulimit -n 4096 2>/dev/null

# `just --completions zsh` prints a 5-line #compdef stub, and that stub's own
# `source <(JUST_COMPLETE=zsh just)` fires the moment it is eval'd -- so the
# documented `eval "$(just --completions zsh)"` ran just TWICE on every single
# shell start. Measured at ~1.4s of a ~3s startup, the largest item by far.
#
# The stub is static, so cache it as a real fpath file (dir added in
# 05-completion-paths.zsh) and let compinit autoload it only when something
# actually completes `just`. Startup now runs just zero times.
#
# Regenerated when the binary is newer than the cache; a freshly written cache
# is picked up by the NEXT shell, since compinit has already run by now.
if (( ${+commands[just]} )); then
  _just_comp="${XDG_CACHE_HOME:-$HOME/.cache}/zsh/completions/_just"
  if [[ ! -s "$_just_comp" || "$commands[just]" -nt "$_just_comp" ]]; then
    mkdir -p "${_just_comp:h}"
    just --completions zsh >| "$_just_comp" 2>/dev/null || rm -f "$_just_comp"
  fi
  unset _just_comp
fi

ASYNCAPI_AC_ZSH_SETUP_PATH="$HOME/Library/Caches/@asyncapi/cli/autocomplete/zsh_setup"
[[ -f "$ASYNCAPI_AC_ZSH_SETUP_PATH" ]] && source "$ASYNCAPI_AC_ZSH_SETUP_PATH"
