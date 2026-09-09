# Homebrew reaches PATH only through /etc/paths.d/homebrew, and macOS path_helper
# (/etc/zprofile) rebuilds PATH with /etc/paths FIRST and appends paths.d after it.
# Net effect: /opt/homebrew/bin lands behind /usr/bin (so system openssl, python3
# and pip3 shadow the brew ones) and /opt/homebrew/sbin never appears at all,
# despite formulae like gnupg and unbound installing there.
#
# Re-prepend both here: conf.d runs after path_helper, and 15- sorts before
# 20-path.zsh so the mise shims still get prepended in front of Homebrew.
# `typeset -gU path` in .zshrc keeps the leftmost copy, so the duplicate
# /opt/homebrew/bin further down is dropped automatically.
#
# Do NOT replace this with brew's suggested `echo >> ~/.zshrc` one-liner: .zshrc is
# a stow symlink, and appending would land after mise activate, letting Homebrew
# shadow the mise-managed node/python/go/gh/terraform.
if [[ -x /opt/homebrew/bin/brew ]]; then
  path=(/opt/homebrew/bin /opt/homebrew/sbin $path)
fi
