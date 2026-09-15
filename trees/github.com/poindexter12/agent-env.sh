#!/bin/sh
# shellcheck shell=sh
# shellcheck disable=SC2317  # the exit guards read as unreachable to shellcheck
# Resolve this tree's agent-CLI identity from accounts.d/poindexter.conf, so the
# credential paths are written in ONE place instead of three. Sourced by the
# sibling .mise.toml via `_.source`.
#
# Three properties of `_.source` shaped this file, all verified on mise 2026.9.3:
#
#   1. mise resolves a RELATIVE `_.source` against the directory of the config
#      as addressed -- i.e. the symlink at ~/Code/github.com/poindexter12/, not
#      this file's real home in the dotfiles repo. Hence the caller uses an
#      absolute path; this script and the .mise.toml that needs it then cannot
#      be installed apart from each other.
#   2. A missing source script is SILENT. No warning, no error, no variables.
#      That is the same failure shape this whole repo exists to prevent -- an
#      agent quietly running as the wrong identity -- so anything that can fail
#      here fails loudly instead.
#   3. mise runs this as `bash --noprofile -c '. script; export -p'`, which is
#      why the guards below say `exit` and not the usual sourced-script
#      `return 1 2>/dev/null || exit 1`. A `return` hands control back to that
#      wrapper, `export -p` still runs, and mise exits 0 -- it prints the
#      warning to stderr and then applies the rest of the config with the
#      identity variables simply absent, which falls through to the ambient
#      (work) values. `exit` aborts the whole config with a nonzero status,
#      which is the only outcome that actually stops a wrong-identity shell.
#
# account-cli is called by absolute path deliberately: bare `account-cli` works
# in an interactive zsh only because 20-path.zsh prepends ~/.local/bin before
# activating mise. That ordering belongs to the rc file, not to mise. A
# GUI-launched editor, a launchd job or a CI runner may evaluate this config
# with a PATH that has never seen ~/.local/bin.
CLI="$HOME/.local/bin/account-cli"

if [ ! -x "$CLI" ]; then
	echo "agent-env.sh: $CLI missing or not executable; agent identity NOT set" >&2
	exit 1
fi

_agent_env=$("$CLI" env poindexter) || {
	echo "agent-env.sh: '$CLI env poindexter' failed; agent identity NOT set" >&2
	exit 1
}

eval "$_agent_env"
unset _agent_env

# Named explicitly rather than exported wholesale: if account-cli ever grows a
# variable this tree should not take, that is a decision to make here, not one
# to inherit silently. opencode is absent on purpose -- its lever is
# XDG_DATA_HOME, which is everyone's variable, not its own (see the conf).
#
# Checked non-empty before exporting: `export FOO` on an unset FOO is a no-op in
# some shells and an empty export in others, and an empty CLAUDE_CONFIG_DIR is a
# third distinct keychain slot rather than an error.
for _v in CLAUDE_CONFIG_DIR CODEX_HOME COPILOT_HOME CURSOR_CONFIG_DIR PI_CODING_AGENT_DIR; do
	eval "_val=\${$_v:-}"
	if [ -z "$_val" ]; then
		echo "agent-env.sh: account-cli did not set $_v; agent identity NOT set" >&2
		unset _v _val
		exit 1
	fi
done
unset _v _val

export CLAUDE_CONFIG_DIR CODEX_HOME COPILOT_HOME CURSOR_CONFIG_DIR PI_CODING_AGENT_DIR
