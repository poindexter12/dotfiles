path=("$HOME/.local/bin" "$HOME/go/bin" $path)
path+=("/Applications/Visual Studio Code.app/Contents/Resources/app/bin")

if [[ "${MISE_ENV:-}" == poindexter ]]; then
  export MISE_DATA_DIR="$HOME/.poindexter/mise"
  path=("$MISE_DATA_DIR/shims" $path)
else
  path=("$HOME/.local/share/mise/shims" $path)
fi

if [[ -x "$HOME/.local/bin/mise" ]]; then
  eval "$($HOME/.local/bin/mise activate zsh)"
fi

[[ -n "${PIPELINE_GITHUB_TOKEN:-}" ]] && export MISE_GITHUB_TOKEN="$PIPELINE_GITHUB_TOKEN"
