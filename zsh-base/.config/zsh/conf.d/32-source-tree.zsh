export SOURCE_ROOT="${SOURCE_ROOT:-$HOME/src}"

# The clone lives at ~/.dotfiles/<name>, the name chosen per machine. Rather
# than record it, find it: this file is stowed as a link into the clone, so
# resolving its own path (:A) lands at <clone>/zsh-base/.config/zsh/conf.d.
if [[ -z "${DOTFILES_DIR:-}" ]]; then
  export DOTFILES_DIR="${${(%):-%x}:A:h:h:h:h:h}"
fi

# STOW_TARGET, not $HOME: a machine that stows this repo somewhere else (the
# jacaranda ops box uses ~/poindexter12, so the non-default target is exercised
# continuously rather than discovered broken on the day it is needed) could not
# use this wrapper at all while the target was hardcoded. Defaults to $HOME, so
# a Mac is unchanged.
#
# Two subcommands manage which set a plain `zsh` loads, through the block that
# scripts/dots-zshenv keeps in the user's own ~/.zshenv:
#   dots use <name>   point it at ~/.dotfiles/<name>.home
#   dots doctor       check that block, and this set's global gitignore block
# and one manages this set's block in git's global ignore file:
#   dots gitignore [write|check|update-upstream <commit> [macos|linux]]
dots() {
  case "${1:-}" in
    use)
      if (( $# != 2 )); then
        print -u2 'usage: dots use <name>'
        return 64
      fi
      "$DOTFILES_DIR/scripts/dots-zshenv" write "$HOME/.dotfiles/$2.home"
      ;;
    gitignore)
      shift
      "$DOTFILES_DIR/scripts/dots-gitignore" "${@:-write}"
      ;;
    doctor)
      local rc=0
      if [[ -z "${ZDOTDIR:-}" ]]; then
        print -u2 'dots doctor: ZDOTDIR is not set'
        rc=1
      elif "$DOTFILES_DIR/scripts/dots-zshenv" check "$ZDOTDIR"; then
        print -r -- "dots doctor: ~/.zshenv points at $ZDOTDIR"
      else
        rc=1
      fi
      if "$DOTFILES_DIR/scripts/dots-gitignore" check; then
        print -r -- 'dots doctor: global gitignore block is current for this OS'
      else
        rc=1
      fi
      return $rc
      ;;
    *)
      command stow --dir="$DOTFILES_DIR" --target="${STOW_TARGET:-$HOME}" --no-folding "$@"
      ;;
  esac
}

clone() {
  if (( $# != 2 )); then
    print -u2 'usage: clone <work|home|scratch> <git-url>'
    return 2
  fi

  local context="$1" url="$2" repo_path target
  case "$context" in
    work|home|scratch) ;;
    *)
      print -u2 "clone: invalid context: $context"
      return 2
      ;;
  esac

  repo_path="${url#ssh://}"
  repo_path="${repo_path#https://}"
  repo_path="${repo_path#http://}"
  repo_path="${repo_path#git@}"
  if [[ "$repo_path" == *:* ]]; then
    repo_path="${repo_path%%:*}/${repo_path#*:}"
  fi
  repo_path="${repo_path%.git}"
  repo_path="${repo_path#*@}"
  repo_path="${repo_path#personal-github/}"
  repo_path="${repo_path#github-work/}"
  if [[ "$url" == *personal-github* || "$url" == *github-work* ]]; then
    repo_path="github.com/$repo_path"
  fi

  target="$SOURCE_ROOT/$context/$repo_path"
  command mkdir -p "${target:h}"
  command git clone "$url" "$target"
}
