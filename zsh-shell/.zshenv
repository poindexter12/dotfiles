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
  # .gitconfig names its excludes file as ~/.gitignore.global, and git
  # resolves that against the real home; a relative path does not help, as
  # git reads it against the repository, not the config file (measured). So
  # name the overlay's copy through git's environment config instead, once:
  # a child shell inherits the pair, and an excludes file already given
  # this way is left alone. Environment config outranks a repository's own
  # core.excludesFile, which is rare; .git/info/exclude is unaffected.
  if [[ -n "${GIT_CONFIG_GLOBAL:-}" && -f "$ZDOTDIR/.gitignore.global" ]]; then
    typeset -i _dots_n=${GIT_CONFIG_COUNT:-0} _dots_i _dots_have=0
    for (( _dots_i = 0; _dots_i < _dots_n; _dots_i++ )); do
      [[ "${(L)${(P)${:-GIT_CONFIG_KEY_$_dots_i}}}" == core.excludesfile ]] && _dots_have=1
    done
    if (( ! _dots_have )); then
      export "GIT_CONFIG_KEY_$_dots_n=core.excludesFile"
      export "GIT_CONFIG_VALUE_$_dots_n=$ZDOTDIR/.gitignore.global"
      export GIT_CONFIG_COUNT=$(( _dots_n + 1 ))
    fi
    unset _dots_n _dots_i _dots_have
  fi
  if [[ -d "$ZDOTDIR/.poindexter/docker" ]]; then
    export DOCKER_CONFIG="$ZDOTDIR/.poindexter/docker"
  fi
  if [[ -d "$ZDOTDIR/.local/bin" ]] && (( ! ${path[(Ie)$ZDOTDIR/.local/bin]} )); then
    path=("$ZDOTDIR/.local/bin" $path)
  fi
fi
