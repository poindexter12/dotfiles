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

# gh identity. gh is not an agent-accounts tool, so account-cli supplies none
# of this. An env token outranks any gh login, and the parent
# ~/Code/github.com/.secrets.toml exports the WORK token as GITHUB_TOKEN, so
# without this a gh that skipped GH_TOKEN, or any tool reading GITHUB_TOKEN,
# ran as the work user here. Both variables are FILLED with the personal
# token, not unset: other tools read them too, and mise cannot unset an
# inherited variable anyway.
#
# The token is the file-stored login in ~/.poindexter/gh (see
# docker-credential-gh-poindexter for how it was created), asked for by NAME
# and checked against the API, as that helper does. gh's keychain entry is
# shared across GH_CONFIG_DIRs: from this dir, `gh auth token -u <work user>`
# hands back the work token (verified, gh 2.101.0), so a bare lookup is not
# an identity check. The check costs a round trip, so the hash of the last
# token that passed is kept next to the login and the call is skipped while
# the token is unchanged.
#
# gh is a mise shim, and a shim evaluates this config -- this script
# included -- before running the real binary. Called bare from here, gh
# re-enters this block, whose gh re-enters it again, without end (verified:
# hundreds of nested shells from one `mise env`). _AGENT_ENV_GH marks the
# nested evaluation, which skips the block and leaves the outer one to set
# the values.
#
# Failure does NOT exit. Aborting here would also drop the agent dirs above
# and land the shell on the work identity, the outcome this file exists to
# prevent. Instead both tokens are blanked: gh treats an empty token as unset
# and falls back to the GH_CONFIG_DIR login, which is personal.
GH_CONFIG_DIR="$HOME/.poindexter/gh"
if [ -z "${_AGENT_ENV_GH:-}" ]; then
	_gh_user=poindexter12
	_gh_ok="$GH_CONFIG_DIR/.verified-token-sha256"
	_gh_token=$(env -u GH_TOKEN -u GITHUB_TOKEN _AGENT_ENV_GH=1 GH_CONFIG_DIR="$GH_CONFIG_DIR" \
		gh auth token -h github.com -u "$_gh_user" 2>/dev/null) || _gh_token=
	if [ -n "$_gh_token" ]; then
		_gh_sum=$(printf '%s' "$_gh_token" | shasum -a 256 | cut -d' ' -f1)
		if [ "$(cat "$_gh_ok" 2>/dev/null)" != "$_gh_sum" ]; then
			_gh_login=$(env -u GITHUB_TOKEN _AGENT_ENV_GH=1 GH_TOKEN="$_gh_token" GH_CONFIG_DIR="$GH_CONFIG_DIR" \
				gh api user --jq .login 2>/dev/null) || _gh_login=
			if [ "$_gh_login" = "$_gh_user" ]; then
				printf '%s\n' "$_gh_sum" >"$_gh_ok"
			else
				echo "agent-env.sh: gh token resolves to '${_gh_login:-?}', not $_gh_user; GH_TOKEN/GITHUB_TOKEN blanked" >&2
				_gh_token=
			fi
		fi
	else
		echo "agent-env.sh: no $_gh_user gh login in $GH_CONFIG_DIR; GH_TOKEN/GITHUB_TOKEN blanked" >&2
	fi
	GH_TOKEN=$_gh_token
	GITHUB_TOKEN=$_gh_token
	unset _gh_user _gh_ok _gh_token _gh_sum _gh_login
	export GH_TOKEN GITHUB_TOKEN
fi
export GH_CONFIG_DIR

# Sidequest board store. The personal boards were moved out of the store
# shared with the work account (sidequest move-board, 2026-10-27). The jacaranda monorepo
# overrides this with its own store in jacaranda/.mise.toml. The settings.json
# pin to the work store (~/.iarx/claude/sidequest) would override both, so the poindexter account no
# longer carries it.
SIDEQUEST_HOME="$HOME/.poindexter/claude/sidequest"
export SIDEQUEST_HOME
