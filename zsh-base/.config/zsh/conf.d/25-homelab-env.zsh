# Machine-local homelab endpoints, laid down by setup.sh from
# templates/homelab.env.example. Exported so opencode and llm-council see them.
if [[ -r "$HOME/.config/homelab/env" ]]; then
  set -a
  source "$HOME/.config/homelab/env"
  set +a
fi
