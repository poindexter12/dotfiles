# Sourced by every Zsh process; keep this file minimal.
export ZDOTDIR="${ZDOTDIR:-$HOME}"

if [[ -z "${ZSH_CONFIG_ROOTS+x}" ]]; then
  typeset -ga ZSH_CONFIG_ROOTS
  ZSH_CONFIG_ROOTS=("$HOME/.config/zsh")

  [[ -d "$HOME/.config/zsh-work" ]] && ZSH_CONFIG_ROOTS+=("$HOME/.config/zsh-work")
  [[ -d "$HOME/.config/zsh-local" ]] && ZSH_CONFIG_ROOTS+=("$HOME/.config/zsh-local")
fi
