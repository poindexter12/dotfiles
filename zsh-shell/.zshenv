# Sourced by every Zsh process; keep this file minimal.
export ZDOTDIR="${ZDOTDIR:-$HOME}"

if [[ -z "${ZSH_CONFIG_ROOTS+x}" ]]; then
  typeset -ga ZSH_CONFIG_ROOTS
  ZSH_CONFIG_ROOTS=("$ZDOTDIR/.config/zsh")

  [[ -d "$ZDOTDIR/.config/zsh-work" ]] && ZSH_CONFIG_ROOTS+=("$ZDOTDIR/.config/zsh-work")
  [[ -d "$ZDOTDIR/.config/zsh-local" ]] && ZSH_CONFIG_ROOTS+=("$ZDOTDIR/.config/zsh-local")
fi
