# Sourced by every Zsh process; keep this file minimal.
export ZDOTDIR="${ZDOTDIR:-$HOME}"

if [[ -z "${ZSH_CONFIG_ROOTS+x}" ]]; then
  typeset -ga ZSH_CONFIG_ROOTS
  ZSH_CONFIG_ROOTS=("$ZDOTDIR/.config/zsh")

  [[ -d "$ZDOTDIR/.config/zsh-work" ]] && ZSH_CONFIG_ROOTS+=("$ZDOTDIR/.config/zsh-work")
  [[ -d "$ZDOTDIR/.config/zsh-local" ]] && ZSH_CONFIG_ROOTS+=("$ZDOTDIR/.config/zsh-local")
fi

# A set stowed into an overlay (~/.dotfiles/<name>.home, ZDOTDIR) rather than
# the real home: point the tools whose config the set carries at the overlay,
# since they would otherwise read the real home and miss it. Skipped when the
# set is stowed into $HOME, where the tools already find it. Each is set only
# if the set actually stows it.
#
# DOCKER_CONFIG matches the folder marker trees/github.com/poindexter12/
# .mise.toml, which resolves the same dir from STOW_TARGET, so mise switching
# it inside that tree changes nothing. The overlay's .local/bin holds the
# bin package, including the docker credential helper that config names.
if [[ "${ZDOTDIR:A}" != "${HOME:A}" ]]; then
  if [[ -f "$ZDOTDIR/.gitconfig" ]]; then
    export GIT_CONFIG_GLOBAL="$ZDOTDIR/.gitconfig"
  fi
  if [[ -d "$ZDOTDIR/.poindexter/docker" ]]; then
    export DOCKER_CONFIG="$ZDOTDIR/.poindexter/docker"
  fi
  if [[ -d "$ZDOTDIR/.local/bin" ]] && (( ! ${path[(Ie)$ZDOTDIR/.local/bin]} )); then
    path=("$ZDOTDIR/.local/bin" $path)
  fi
fi
