#!/usr/bin/env bash
set -euo pipefail

DOTFILES="$(cd "$(dirname "$0")" && pwd)"
MACHINE="${MACHINE:-$(hostname -s)}"
MANIFEST="$DOTFILES/machines/$MACHINE.txt"
# Where packages are stowed. $HOME unless STOW_TARGET names an overlay target
# (~/.dotfiles/<name>.home; see "Multiple sets" in README.md).
TARGET="${STOW_TARGET:-$HOME}"

if ! command -v stow >/dev/null 2>&1; then
  printf 'GNU Stow is required but was not found in PATH.\n' >&2
  exit 1
fi

mkdir -p "$HOME/src/work" "$HOME/src/home" "$HOME/src/scratch"
mkdir -p "$HOME/.config" "$HOME/.ssh"
chmod 700 "$HOME/.ssh"

# Machine-local values that must never be tracked. Laid down once from the
# template; an existing file is never overwritten.
HOMELAB_ENV="$HOME/.config/homelab/env"
if [[ ! -f "$HOMELAB_ENV" ]]; then
  mkdir -p "$(dirname "$HOMELAB_ENV")"
  install -m 600 "$DOTFILES/templates/homelab.env.example" "$HOMELAB_ENV"
  printf "created %s from the template; fill in the real endpoints\n" "$HOMELAB_ENV"
fi

if [[ ! -f "$MANIFEST" ]]; then
  printf "No manifest for machine '%s' at %s\n" "$MACHINE" "$MANIFEST" >&2
  printf 'Available manifests:\n' >&2
  for manifest in "$DOTFILES"/machines/*.txt; do
    [[ -e "$manifest" ]] || continue
    printf '  %s\n' "$(basename "$manifest" .txt)" >&2
  done
  exit 1
fi

mkdir -p "$TARGET"
while IFS= read -r pkg || [[ -n "$pkg" ]]; do
  [[ -z "$pkg" || "$pkg" == \#* ]] && continue
  if [[ ! -d "$DOTFILES/$pkg" ]]; then
    printf "Manifest package does not exist: %s\n" "$pkg" >&2
    exit 1
  fi
  stow --dir="$DOTFILES" --target="$TARGET" --no-folding "$pkg"
  printf 'stowed: %s\n' "$pkg"
done < "$MANIFEST"

# This set's block in git's global ignore file (~/.config/git/ignore), which
# other sets on the machine share; see scripts/dots-gitignore.
# An assignment, so set -e stops the run if the write is refused.
gitignore_result=$("$DOTFILES/scripts/dots-gitignore" write)
printf 'gitignore block: %s\n' "$gitignore_result"
