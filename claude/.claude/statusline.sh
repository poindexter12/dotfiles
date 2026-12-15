#!/usr/bin/env bash
# Personal Claude Code status line: git, model/route, GSD, GitHub PR, budget.
# Installed as $HOME/.poindexter/claude/statusline.sh (manual symlink) and
# wrapped by `baude statusline --wrap`.
#
# Layout (3 lines):
#   L1 identity : repo  branch(dirty)  model+effort  -> actual upstream backend
#   L2 work     : GSD phase/status/progress  |  GH PR + checks
#   L3 budget   : context% bar  |  session cost  |  5h limit bar + reset
#
# Design rules:
#   - Never block. All network data (gh) is read from a cache that is
#     refreshed by a detached background job, debounced by CACHE_TTL.
#   - Degrade silently. Missing tool / no auth / non-GSD repo -> segment vanishes.
#   - jq is the only hard dependency. git/gh are optional.

set -uo pipefail

# ---------- config ----------
CTX_WINDOW=200000                       # tokens; used only if JSON omits context_window
CACHE_TTL=60                            # seconds between gh refreshes
DANGER_BRANCHES='^(main|master|develop|release/.*)$'
ROUTER_CONFIG="$HOME/.claude-code-router/config.json"
CACHE_DIR="${TMPDIR:-/tmp}/cc-statusline-poindexter"   # gh runs as a different user per account
[ -d "$CACHE_DIR" ] || mkdir -p "$CACHE_DIR"

# ---------- ansi ----------
DIM=$'\033[2m'; RST=$'\033[0m'; B=$'\033[1m'
RED=$'\033[31m'; GRN=$'\033[32m'; YEL=$'\033[33m'
BLU=$'\033[34m'; MAG=$'\033[35m'; CYN=$'\033[36m'; GRY=$'\033[90m'
SEP="${GRY} | ${RST}"

c() { printf '%s%s%s' "$1" "$2" "$RST"; }   # color text
bar() { # bar PCT WIDTH  -> filled/empty blocks, color by threshold
  local pct=$1 w=${2:-10} f col
  (( pct<0 )) && pct=0; (( pct>100 )) && pct=100
  f=$(( pct*w/100 ))
  if   (( pct>=75 )); then col=$RED
  elif (( pct>=50 )); then col=$YEL
  else col=$GRN; fi
  printf '%s' "$col"
  local i; for ((i=0;i<w;i++)); do (( i<f )) && printf '█' || printf '░'; done
  printf '%s' "$RST"
}

# ---------- read stdin ----------
IN=$(</dev/stdin)

# One jq pass for every stdin field. This runs on each render, and a per-field
# helper meant eight jq processes every time; under several concurrent sessions
# that was measurable on the load average. Defaults are set first so that a jq
# failure leaves the vars empty rather than unset, which `set -u` would treat
# as fatal.
CWD= MODEL= MODEL_ID= COST= TRANSCRIPT= CTX_PCT= RL_PCT= RL_RESET=
eval "$(jq -r '
  def f: . // "" | tostring;
  @sh "CWD=\((.workspace.current_dir // .cwd) | f)",
  @sh "MODEL=\(.model.display_name | f)",
  @sh "MODEL_ID=\(.model.id | f)",
  @sh "COST=\(.cost.total_cost_usd | f)",
  @sh "TRANSCRIPT=\(.transcript_path | f)",
  @sh "CTX_PCT=\(.context_window.used_percentage | f)",
  @sh "RL_PCT=\(.rate_limits.five_hour.used_percentage | f)",
  @sh "RL_RESET=\(.rate_limits.five_hour.resets_at | f)"
' <<<"$IN" 2>/dev/null)"

cd "$CWD" 2>/dev/null || true

# ============================================================
# L1  identity
# ============================================================
L1=""

# repo + branch + dirty
#
# ONE git process per render. This block used to run seven (two rev-parse,
# symbolic-ref, two diff, two rev-list), and every one is a process launch in
# every open session. `status --porcelain=v2 --branch` reports branch, upstream
# distance and staged/unstaged state together; untracked files are skipped
# because the old `git diff` checks never counted them either. The repo root is
# found by walking up in bash, which costs no process at all.
REPO_ROOT="$PWD"
while [[ -n "$REPO_ROOT" && ! -e "$REPO_ROOT/.git" ]]; do REPO_ROOT="${REPO_ROOT%/*}"; done
GIT_ST=""
[[ -n "$REPO_ROOT" ]] && GIT_ST=$(git status --porcelain=v2 --branch --untracked-files=no 2>/dev/null)
if [[ -n "$GIT_ST" ]]; then
  REPO="${REPO_ROOT##*/}"
  BR="" OID="" DIRTY="" STAGED="" AHEAD=0 BEHIND=0
  while IFS= read -r LN; do
    case "$LN" in
      "# branch.head "*) BR="${LN#\# branch.head }" ;;
      "# branch.oid "*)  OID="${LN#\# branch.oid }" ;;
      "# branch.ab "*)   read -r _ _ A_ B_ <<<"$LN"; AHEAD=${A_#+}; BEHIND=${B_#-} ;;
      "u "*)             DIRTY="*" ;;
      [12]" "*)          XY="${LN:2:2}"
                         [[ ${XY:0:1} != . ]] && STAGED="+"
                         [[ ${XY:1:1} != . ]] && DIRTY="*" ;;
    esac
  done <<<"$GIT_ST"
  [[ "$BR" == "(detached)" || -z "$BR" ]] && BR="${OID:0:7}"
  ARROWS=""; (( AHEAD>0 )) && ARROWS+="⇡$AHEAD"; (( BEHIND>0 )) && ARROWS+="⇣$BEHIND"

  if [[ $BR =~ $DANGER_BRANCHES && -n "$DIRTY$STAGED" ]]; then
    BRTXT=$(c "$RED$B" "⚠ $BR$STAGED$DIRTY")      # uncommitted work on a protected branch
  else
    BRTXT=$(c "$GRN" "$BR$STAGED$DIRTY")
  fi
  L1+="$(c "$B$CYN" "$REPO")  ${BRTXT}"
  [ -n "$ARROWS" ] && L1+=" $(c "$DIM" "$ARROWS")"
else
  L1+="$(c "$DIM" "$(basename "$CWD")")"
fi

# model + effort glyph
EFFORT="${CLAUDE_CODE_EFFORT_LEVEL:-}"
case "$EFFORT" in
  low) G="·" ;; medium) G="" ;; high) G="✦" ;; max) G="✦✦" ;; *) G="" ;;
esac
MODEL_TXT="${MODEL}${G:+ $G}"
MODEL_SEG="${SEP}$(c "$MAG" "🤖 $MODEL_TXT")"   # dropped when the gateway segment carries the model

# actual upstream backend (router reality vs displayed model)
#
# A loopback base URL does not say WHICH local proxy is in front. Identify it
# by port, and never print a route that was not read from the proxy that owns
# that port:
#   - model-gateway shim (port from its shim.pid.json): Claude models pass
#     through to Anthropic; only ids in its catalog go to codex/grok.
#   - claude-code-router (PORT from its config, default 3456): Router.default.
#   - muximus relay (any host, see muximus_route): its own row table.
#   - anything else: just host:port.
#
# muximus is identified by its own /healthz ({"relay":"ok",...}), not by port,
# so it is recognised on loopback or on the LAN. The backend for the session's
# model is read from that row's display name ("GPT 5.6 Sol (Muximus/Codex)");
# an id with no row passes through to Anthropic. Answers are cached (5 min, 1
# min when the probe says "not muximus") so a render rarely touches the network.
mtime_age() { echo $(( $(date +%s) - $(stat -f %m "$1" 2>/dev/null || stat -c %Y "$1") )); }
muximus_route() {
  local base="${1%/}" f prov ttl=300
  base="${base%/v1}"
  f="$CACHE_DIR/mux-$(printf '%s' "$base" | cksum | cut -d' ' -f1).json"
  [ -f "$f" ] && jq -e '.notmux' "$f" >/dev/null 2>&1 && ttl=60
  if [ ! -f "$f" ] || (( $(mtime_age "$f") > ttl )); then
    if curl -s -m 1 "$base/healthz" 2>/dev/null | jq -e 'has("relay")' >/dev/null 2>&1 &&
       curl -s -m 1 "$base/v1/models" 2>/dev/null > "$f.tmp" && jq -e '.data' "$f.tmp" >/dev/null 2>&1; then
      mv "$f.tmp" "$f"
    else
      echo '{"notmux":true}' > "$f"
    fi
    rm -f "$f.tmp"
  fi
  jq -e '.notmux' "$f" >/dev/null 2>&1 && return 1
  # a row with no "/backend" (e.g. "Route: codex (Muximus)") is a tier router
  prov=$(jq -r --arg m "${MODEL_ID%%\[*}" \
    'first(.data[]? | select((.id | sub("\\[.*$"; "")) == $m) | .display_name
       | (capture("\\(Muximus/(?<p>[^)]+)\\)").p // "tier")) // empty' "$f" 2>/dev/null)
  printf 'muximus → %s (%s)' "$MODEL_TXT" "$(tr '[:upper:]' '[:lower:]' <<<"${prov:-anthropic}")"
}

BASE="${ANTHROPIC_BASE_URL:-}"
# claude-failover (bin package) writes this file while muximus is unreachable
# and it is sending traffic straight to Anthropic; removed on the first request
# muximus answers again. Loud on purpose: it means muximus needs fixing.
if [ -f "$HOME/.local/state/claude-failover/fallback" ]; then
  L1+="${SEP}$(c "$B$RED" "⚠ MUXIMUS DOWN → anthropic direct")"
fi
if [[ "$BASE" == *localhost* || "$BASE" == *127.0.0.1* ]]; then
  HOSTPORT=$(sed -E 's#https?://([^/]+).*#\1#' <<<"$BASE")
  BPORT=""; [[ $HOSTPORT == *:* ]] && BPORT=${HOSTPORT##*:}
  GW_DIR="${CLAUDE_CONFIG_DIR:-$HOME/.claude}/model-gateway"
  GW_PORT=""; [ -f "$GW_DIR/shim.pid.json" ] && GW_PORT=$(jq -r '.shimPort // empty' "$GW_DIR/shim.pid.json" 2>/dev/null)
  CCR_PORT=""; [ -f "$ROUTER_CONFIG" ] && CCR_PORT=$(jq -r '.PORT // 3456' "$ROUTER_CONFIG" 2>/dev/null)

  if [[ -n "$BPORT" && "$BPORT" == "$GW_PORT" ]]; then
    # catalog ids carry a "[1m]" picker alias the session id may or may not have
    PROV=$(jq -r --arg m "${MODEL_ID%%\[*}" \
      'first(.models[]? | select((.id | sub("\\[.*$"; "")) == $m) | .provider) // empty' \
      "$GW_DIR/catalog.json" 2>/dev/null)
    ROUTE="gateway → $MODEL_TXT (${PROV:-anthropic})"
    MODEL_SEG=""
  elif [[ -n "$BPORT" && "$BPORT" == "$CCR_PORT" ]]; then
    DEF=$(jq -r '.Router.default // empty' "$ROUTER_CONFIG" 2>/dev/null)
    ROUTE="ccr ${DEF:-router}"        # provider,model of the DEFAULT route
  elif ROUTE=$(muximus_route "$BASE"); then
    MODEL_SEG=""
  else
    ROUTE="$HOSTPORT"
  fi
  L1+="${MODEL_SEG}${SEP}$(c "$YEL" "↳ $ROUTE")"
elif [[ -n "$BASE" && "$BASE" != *anthropic.com* ]]; then
  if ROUTE=$(muximus_route "$BASE"); then
    MODEL_SEG=""
  else
    ROUTE=$(sed -E 's#https?://([^/]+).*#\1#' <<<"$BASE")
  fi
  L1+="${MODEL_SEG}${SEP}$(c "$YEL" "↳ $ROUTE")"
else
  L1+="$MODEL_SEG"
fi

# ============================================================
# L2  work context (GSD + GH)
# ============================================================
L2=""

# --- open-gsd: prefer machine-readable HANDOFF.json, fall back to STATE.md ---
PLAN_DIR=".planning"
if [ -f "$PLAN_DIR/HANDOFF.json" ]; then
  GP=$(jq -r '.phase // empty' "$PLAN_DIR/HANDOFF.json" 2>/dev/null)
  GS=$(jq -r '.status // .stopped_at // empty' "$PLAN_DIR/HANDOFF.json" 2>/dev/null)
  GPROG=$(jq -r '.progress // empty' "$PLAN_DIR/HANDOFF.json" 2>/dev/null)
elif [ -f "$PLAN_DIR/STATE.md" ]; then
  GP=$(grep -m1 -iE '^\s*Phase:'    "$PLAN_DIR/STATE.md" | sed -E 's/.*Phase:\s*//I')
  GS=$(grep -m1 -iE '^\s*Status:'   "$PLAN_DIR/STATE.md" | sed -E 's/.*Status:\s*//I')
  GPROG=$(grep -m1 -iE '^\s*Progress:' "$PLAN_DIR/STATE.md" | grep -oE '[0-9]+')
fi
if [ -n "${GP:-}${GS:-}" ]; then
  G="$(c "$BLU" "▣")"
  [ -n "${GP:-}" ] && G+=" $(c "$B" "ph $GP")"
  [ -n "${GS:-}" ] && G+=" $(c "$DIM" "$GS")"
  [ -n "${GPROG:-}" ] && G+=" $(bar "$GPROG" 8) ${GPROG}%"
  L2+="$G"
fi

# --- cache refresh (detached, debounced) ---
PWD_KEY=$(md5 -q <<<"$PWD" 2>/dev/null || md5sum <<<"$PWD" | cut -d' ' -f1)   # hashed once, not per cache
GH_CACHE="$CACHE_DIR/gh-$PWD_KEY"
stale() { [ ! -f "$1" ] || (( $(date +%s) - $(stat -f %m "$1" 2>/dev/null || stat -c %Y "$1") > CACHE_TTL )); }

if stale "$GH_CACHE"; then
  (
    # GitHub PR for current branch
    if command -v gh &>/dev/null; then
      gh pr view --json number,state,statusCheckRollup 2>/dev/null > "$GH_CACHE.tmp" \
        && mv "$GH_CACHE.tmp" "$GH_CACHE" || : > "$GH_CACHE"
    fi
  ) &>/dev/null & disown 2>/dev/null || true
fi

# --- GitHub PR + checks (from cache) ---
if [ -s "$GH_CACHE" ]; then
  PRN=$(jq -r '.number // empty' "$GH_CACHE" 2>/dev/null)
  if [ -n "$PRN" ]; then
    PRST=$(jq -r '.state // empty' "$GH_CACHE" 2>/dev/null)
    FAIL=$(jq -r '[.statusCheckRollup[]?|select(.conclusion=="FAILURE")]|length' "$GH_CACHE" 2>/dev/null)
    PEND=$(jq -r '[.statusCheckRollup[]?|select(.status=="IN_PROGRESS" or .status=="QUEUED")]|length' "$GH_CACHE" 2>/dev/null)
    if   (( ${FAIL:-0}>0 )); then ck=$(c "$RED" "✗${FAIL}")
    elif (( ${PEND:-0}>0 )); then ck=$(c "$YEL" "●${PEND}")
    else ck=$(c "$GRN" "✓"); fi
    [ -n "$L2" ] && L2+="$SEP"
    L2+="$(c "$MAG" "PR#$PRN") $ck"
  fi
fi

# ============================================================
# L3  budget
# ============================================================
L3=""

# context % (JSON field, else parse last usage from transcript)
if [ -z "$CTX_PCT" ] && [ -f "${TRANSCRIPT:-/nonexistent}" ]; then
  USED=$(grep -o '"usage":{[^}]*}' "$TRANSCRIPT" 2>/dev/null | tail -1 \
    | grep -oE '"(input_tokens|cache_read_input_tokens|cache_creation_input_tokens)":[0-9]+' \
    | grep -oE '[0-9]+' | paste -sd+ - | bc 2>/dev/null)
  [ -n "$USED" ] && CTX_PCT=$(( USED*100/CTX_WINDOW ))
fi
if [ -n "$CTX_PCT" ]; then
  CTX_PCT=${CTX_PCT%.*}
  L3+="$(c "$DIM" "ctx") $(bar "$CTX_PCT" 10) ${CTX_PCT}%"
fi

# session cost
if [ -n "$COST" ]; then
  [ -n "$L3" ] && L3+="$SEP"
  L3+="$(c "$GRN" "$(printf '$%.2f' "$COST")")"
fi

# 5h rate limit (Pro/Max only; absent on API billing -> hidden)
if [ -n "$RL_PCT" ]; then
  RL_PCT=${RL_PCT%.*}
  REM=""
  if [ -n "$RL_RESET" ]; then
    EP=$(date -j -f "%Y-%m-%dT%H:%M:%S" "${RL_RESET%%.*}" +%s 2>/dev/null \
        || date -d "$RL_RESET" +%s 2>/dev/null)
    [ -n "$EP" ] && REM="$(( (EP-$(date +%s))/60 ))m"
  fi
  [ -n "$L3" ] && L3+="$SEP"
  L3+="$(c "$DIM" "5h") $(bar "$RL_PCT" 8) ${RL_PCT}%${REM:+ $(c "$DIM" "↻$REM")}"
fi

# ---------- emit ----------
printf '%s\n' "$L1"
[ -n "$L2" ] && printf '%s\n' "$L2"
[ -n "$L3" ] && printf '%s\n' "$L3"
