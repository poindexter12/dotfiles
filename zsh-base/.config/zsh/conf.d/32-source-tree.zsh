export SOURCE_ROOT="${SOURCE_ROOT:-$HOME/src}"

if [[ -z "${DOTFILES_DIR:-}" ]]; then
  DOTFILES_DIR="$SOURCE_ROOT/home/github.com/poindexter12/dotfiles"
  # Keep the wrapper usable until this machine's existing tree is migrated.
  [[ -d "$DOTFILES_DIR" ]] || DOTFILES_DIR="$HOME/Code/github.com/poindexter12/dotfiles"
  export DOTFILES_DIR
fi

dots() {
  command stow --dir="$DOTFILES_DIR" --target="$HOME" --no-folding "$@"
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
