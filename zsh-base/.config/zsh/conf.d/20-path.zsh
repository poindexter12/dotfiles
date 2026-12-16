path=("$HOME/.local/bin" "$HOME/go/bin" $path)
path+=("/Applications/Visual Studio Code.app/Contents/Resources/app/bin")

if [[ "${MISE_ENV:-}" == poindexter ]]; then
  export MISE_DATA_DIR="$HOME/.poindexter/mise"
  path=("$MISE_DATA_DIR/shims" $path)
else
  path=("$HOME/.local/share/mise/shims" $path)
fi

# ~/.local/bin/mise first, so a machine that has it activates exactly as it
# always did; otherwise whichever mise is on PATH (a package install, such as
# /usr/bin/mise on a server), which the old -x test silently skipped.
# Activating again later (a machine-local hook) is harmless: the hooks are
# registered through add-zsh-hook, which dedupes.
if [[ -x "$HOME/.local/bin/mise" ]]; then
  eval "$("$HOME/.local/bin/mise" activate zsh)"
elif (( $+commands[mise] )); then
  eval "$("${commands[mise]}" activate zsh)"
fi

[[ -n "${PIPELINE_GITHUB_TOKEN:-}" ]] && export MISE_GITHUB_TOKEN="$PIPELINE_GITHUB_TOKEN"
