---
name: review
description: Adversarial code review via Copilot CLI under a shared GSD-grade rubric. Fast single-model inline pass by default; --deep fans out four models in parallel and synthesizes a consensus REVIEW.md that /gsd:code-review --fix can auto-apply.
argument-hint: [git-diff-args] [--deep] [--depth quick|standard|deep] [--phase N] [--files a,b,c] [--structural] [--include ext,path] [--include-all] [--pr N] [--no-pr-comments]
model: claude-sonnet-4-6
allowed-tools: Bash(git diff:*), Bash(git rev-parse:*), Bash(git log:*), Bash(git remote:*), Bash(env:*), Bash(mkdir:*), Bash(copilot:*), Bash(cat:*), Bash(date:*), Bash(wait), Bash(wc:*), Bash(set:*), Bash(printf:*), Bash(sed:*), Bash(head:*), Bash(tail:*), Bash(sort:*), Bash(grep:*), Bash(ls:*), Bash(mv:*), Bash(basename:*), Bash(node:*), Bash(realpath:*), Bash(awk:*), Bash(find:*), Bash(timeout:*), Bash(tr:*), Bash(command:*), Bash(fallow:*), Bash(semgrep:*), Bash(gh:*), Bash(jq:*), Bash(just:*), Read, Write, Glob
---

# review

Adversarial code review. One rubric (the `code-review-rubric` skill), two intensities:

| Invocation | Models | Output |
|------------|--------|--------|
| `/review` | 1 (latest codex, fallback sonnet) | terse findings, **inline** |
| `/review --deep` | 4 in parallel (codex, gpt, opus, sonnet) | consensus **GSD `REVIEW.md`** artifact |

`--deep` is the only axis that changes: it flips single→four models and inline→a `REVIEW.md` artifact that the `gsd-code-fixer` can consume. Everything else — the adversarial rubric, depth levels, language-aware checks, project-context injection — is identical and authored once in `skills/code-review-rubric/`.

## Prerequisites

- [GitHub Copilot CLI](https://docs.github.com/en/copilot/using-github-copilot/using-github-copilot-in-the-command-line) installed and authenticated
- Git repository with commits to review
- (Optional, `--phase`) GSD `.planning/phases/<NN>-<name>/` layout
- (Optional, `--structural`) `fallow` or `semgrep` on PATH
- (Optional, PR-comment context) `gh` + `jq` (GitHub) on PATH

## Flags

- `--deep` — four-model parallel fan-out + synthesized GSD `REVIEW.md` (default: fast single-model inline)
- `--depth quick|standard|deep` (default `standard`) — review rigor per the rubric's depth definitions (also `--depth=…`)
- `--phase N` — GSD phase mode: scope from the phase's `SUMMARY.md` and write `<phase_dir>/<NN>-REVIEW.md` (implies `--deep`; also `--phase=N`)
- `--files a,b,c` — explicit file list, highest scope precedence (also `--files=…`). Reviewed as the **diff** of those files in scope; unchanged files contribute nothing. Non-code types are still skipped — use `--include`/`--include-all` to override
- `--structural` — run `fallow`/`semgrep` first; feed findings to the models as ground truth (opt-in, bounded, non-fatal)
- `--include ext,path` — carve specific things back into scope from the default non-code exclude set (e.g. `--include pdf,.txt,docs/`). Leading dot optional; matched as a substring, so `txt` re-includes `*.txt`. Repeatable; also `--include=…`
- `--include-all` (alias `--no-default-excludes`) — disable the default non-code excludes entirely and review everything in scope
- `--pr N` — GitHub PR number to pull existing review comments from. Auto-detects from the branch if omitted (also `--pr=N`)
- `--no-pr-comments` — skip the PR-comment context pass entirely

## Changed code only

Every mode reviews **only the changed code**, never whole files:

- **diff mode** (default) — the `git diff` for the scope (`origin/<default>...HEAD` or your `[git-diff-args]`).
- **`--files`** — the per-file diff in scope; a file with no changes is skipped.
- **`--phase N`** — each key file diffed against the phase's base commit (parent of the first commit referencing the phase number). If no phase commit is found, falls back to full files (best effort, marked in the payload).

The rubric instructs the models to flag only added/modified lines; unchanged context is reference-only.

## PR-comment context

If the branch has an open PR, the review pulls its **unresolved** review comments and feeds them to the models as *prior signal* — so they dedupe (don't re-raise resolved/known points) and instead confirm, refute, or flag what the diff still leaves unaddressed. On by default, best-effort and non-fatal (any failure → silent skip). GitHub auto-detects the PR from the branch (`gh` + `jq`). The comments considered are also echoed into the output: a `## PR comments considered` section in the deep `REVIEW.md`, or a short list beneath the inline fast-mode findings. Disable with `--no-pr-comments`.

### Default non-code excludes

By default — across diff, phase, and `--files` scopes — the review skips files that aren't source code, so the models spend their budget on code. These are *defaults*, reversible per-run with `--include`/`--include-all`:

| Category | Patterns |
|---|---|
| AI direction / agent artifacts | `.planning/ .claude/ .remember/ .cursor/ .aider* graphify-out/ doc/ .reviews/ .bugs/ CLAUDE.md AGENTS.md GEMINI.md .cursorrules .windsurfrules` |
| GSD planning docs | `*-SUMMARY.md *-PLAN.md *-VERIFICATION.md ROADMAP.md STATE.md` |
| Docs / data | `*.pdf *.txt` |
| Images / fonts | `*.png *.jpg *.jpeg *.gif *.svg *.ico *.webp *.bmp *.woff *.woff2 *.ttf *.eot *.otf` |
| Archives / office / media | `*.zip *.tar *.tar.gz *.tgz *.gz *.bz2 *.7z *.rar *.docx *.xlsx *.pptx *.odt *.mp4 *.mov *.avi *.mp3 *.wav` |
| Lockfiles | `package-lock.json yarn.lock pnpm-lock.yaml Cargo.lock poetry.lock go.sum *.lock` |
| Generated / minified | `*.min.js *.min.css *.map *.snap` |

Markdown (`.md`, except the AI-direction files above) and config/data (`.json`, `.yaml`, `.toml`, etc.) stay **reviewable** — they routinely carry real findings. Only named AI/artifact dotfolders are excluded, not all dotfolders, so `.github/` CI stays in scope. The set lives once in `EXCLUDES[]` (git-pathspec) mirrored by `is_excluded()` (file-list) in Step 1 — edit both together.

Models are auto-discovered from `copilot help config` at runtime, except the deep-path **gpt** and **opus** families, which are pinned to last-known-good (`gpt-5.4` / `claude-opus-4.6`) because the newest previews ship broken (gpt-5.5, claude-opus-4.8 were dead as of 2026-06). Gemini is intentionally excluded (Copilot CLI returns empty for it).

## Step 1: Setup, scope & prompt build (inline)

!`set -e
# Unbraced $ARGUMENTS only — the harness never substitutes the braced form,
# which then expands as an unset shell var and drops every flag.
RAW="$ARGUMENTS"
DEEP=0; DEPTH=""; PHASE=""; FILES_CSV=""; STRUCTURAL=0; DIFF_ARGS=""
INCLUDE_ALL=0; INCLUDE_CSV=""; INCLUDE=()
PR=""; PR_COMMENTS=1
# shellcheck disable=SC2086
set -- $RAW
while [ $# -gt 0 ]; do
  case "$1" in
    --deep) DEEP=1; shift;;
    --depth) DEPTH="${2:-}"; shift 2 || shift;;
    --depth=*) DEPTH="${1#--depth=}"; shift;;
    --phase) PHASE="${2:-}"; shift 2 || shift;;
    --phase=*) PHASE="${1#--phase=}"; shift;;
    --files) FILES_CSV="${2:-}"; shift 2 || shift;;
    --files=*) FILES_CSV="${1#--files=}"; shift;;
    --structural) STRUCTURAL=1; shift;;
    --include-all|--no-default-excludes) INCLUDE_ALL=1; shift;;
    --include) INCLUDE_CSV="$INCLUDE_CSV,${2:-}"; shift 2 || shift;;
    --include=*) INCLUDE_CSV="$INCLUDE_CSV,${1#--include=}"; shift;;
    --pr) PR="${2:-}"; shift 2 || shift;;
    --pr=*) PR="${1#--pr=}"; shift;;
    --no-pr-comments) PR_COMMENTS=0; shift;;
    *) DIFF_ARGS="$DIFF_ARGS $1"; shift;;
  esac
done
DIFF_ARGS="$(printf '%s' "$DIFF_ARGS" | sed 's/^ *//')"
DEPTH="${DEPTH:-standard}"
case "$DEPTH" in quick|standard|deep) ;; *) echo "WARN: invalid depth '$DEPTH', using standard"; DEPTH="standard";; esac
[ -n "$PHASE" ] && DEEP=1   # phase mode always uses the deep pipeline

REPO_ROOT=$(git rev-parse --show-toplevel)
TS=$(date +%Y%m%d-%H%M%S)
WORK_DIR="$REPO_ROOT/.reviews/$TS"
mkdir -p "$WORK_DIR"
PAYLOAD="$WORK_DIR/payload.txt"
PROMPT_FILE="$WORK_DIR/prompt.txt"
: > "$WORK_DIR/files.txt"

# ---- locate the shared rubric skill resources ----
# Check fixed paths first (plugin root at runtime, then this repo for dev), then
# fall back to a find-based scan of installed plugins. Do NOT glob candidate dirs
# in the `for` list: zsh aborts the whole command on an unmatched glob (NOMATCH),
# so a missing install path would kill the run even when an earlier candidate
# exists. find covers both install layouts (.../devx/... and .../plugins/devx/...).
RUBRIC=""
for d in "${CLAUDE_PLUGIN_ROOT}/skills/code-review-rubric/resources" \
         "$REPO_ROOT/plugins/devx/skills/code-review-rubric/resources"; do
  if [ -f "$d/reviewer-rubric.md" ]; then RUBRIC="$d"; break; fi
done
if [ -z "$RUBRIC" ] && [ -d "$HOME/.iarx/claude/plugins" ]; then
  HIT=$(find "$HOME/.iarx/claude/plugins" -type f -path '*/devx/skills/code-review-rubric/resources/reviewer-rubric.md' 2>/dev/null | head -1)
  if [ -n "$HIT" ]; then RUBRIC="${HIT%/reviewer-rubric.md}"; fi
fi
if [ -z "$RUBRIC" ]; then echo "ERROR: code-review-rubric skill resources not found (looked under CLAUDE_PLUGIN_ROOT, repo, and ~/.iarx/claude/plugins)."; exit 1; fi

# ---- non-code exclusions (single source of truth for every scoping path) ----
# Two mirrored representations of the SAME set:
#   EXCLUDES[]   git-pathspec form, for `git diff` (auto-derived diff/phase scopes)
#   is_excluded  shell-case form, for explicit/extracted file lists (--files, SUMMARY key_files)
# Keep them in sync. Categories: AI-direction (planning/agent dotfolders + CLAUDE/AGENTS/GEMINI),
# GSD planning docs, binary/asset, archive, office, media, lockfiles, generated/minified.
# We do NOT blanket-exclude all dotfolders — .github/ holds real CI worth reviewing — only named ones.
# Pathspec `*` matches across `/` (default magic), so `:!*.pdf` is recursive. The array is QUOTED at
# expansion ("${EXCLUDES[@]}") so neither bash nor zsh word-splits or globs the patterns.
EXCLUDES=(
  ':!.planning' ':!.claude' ':!.remember' ':!.cursor' ':!.aider*' ':!graphify-out' ':!doc' ':!.reviews' ':!.bugs'
  ':!CLAUDE.md' ':!*/CLAUDE.md' ':!AGENTS.md' ':!*/AGENTS.md' ':!GEMINI.md' ':!*/GEMINI.md' ':!.cursorrules' ':!.windsurfrules'
  ':!*-SUMMARY.md' ':!*-PLAN.md' ':!*-VERIFICATION.md' ':!ROADMAP.md' ':!STATE.md'
  ':!*.pdf' ':!*.txt'
  ':!*.png' ':!*.jpg' ':!*.jpeg' ':!*.gif' ':!*.svg' ':!*.ico' ':!*.webp' ':!*.bmp'
  ':!*.woff' ':!*.woff2' ':!*.ttf' ':!*.eot' ':!*.otf'
  ':!*.zip' ':!*.tar' ':!*.tar.gz' ':!*.tgz' ':!*.gz' ':!*.bz2' ':!*.7z' ':!*.rar'
  ':!*.docx' ':!*.xlsx' ':!*.pptx' ':!*.odt'
  ':!*.mp4' ':!*.mov' ':!*.avi' ':!*.mp3' ':!*.wav'
  ':!package-lock.json' ':!yarn.lock' ':!pnpm-lock.yaml' ':!Cargo.lock' ':!poetry.lock' ':!go.sum' ':!*.lock'
  ':!*.min.js' ':!*.min.css' ':!*.map' ':!*.snap'
)
is_excluded() {  # 0 = exclude (non-code); mirrors EXCLUDES above
  [ "$INCLUDE_ALL" = "1" ] && return 1                       # --include-all: nothing is excluded
  for inc in "${INCLUDE[@]}"; do                             # --include carve-outs win over the defaults
    case "$1" in *"$inc"*) return 1;; esac
  done
  case "$1" in
    .planning/*|.claude/*|.remember/*|.cursor/*|.aider*|graphify-out/*|doc/*|.reviews/*|.bugs/*) return 0;;
    CLAUDE.md|*/CLAUDE.md|AGENTS.md|*/AGENTS.md|GEMINI.md|*/GEMINI.md) return 0;;
    .cursorrules|*/.cursorrules|.windsurfrules|*/.windsurfrules) return 0;;
    *-SUMMARY.md|*-PLAN.md|*-VERIFICATION.md|ROADMAP.md|STATE.md) return 0;;
    *.pdf|*.txt) return 0;;
    *.png|*.jpg|*.jpeg|*.gif|*.svg|*.ico|*.webp|*.bmp) return 0;;
    *.woff|*.woff2|*.ttf|*.eot|*.otf) return 0;;
    *.zip|*.tar|*.tar.gz|*.tgz|*.gz|*.bz2|*.7z|*.rar) return 0;;
    *.docx|*.xlsx|*.pptx|*.odt) return 0;;
    *.mp4|*.mov|*.avi|*.mp3|*.wav) return 0;;
    package-lock.json|*/package-lock.json|yarn.lock|*/yarn.lock|pnpm-lock.yaml|*/pnpm-lock.yaml) return 0;;
    Cargo.lock|*/Cargo.lock|poetry.lock|*/poetry.lock|go.sum|*/go.sum|*.lock) return 0;;
    *.min.js|*.min.css|*.map|*.snap) return 0;;
  esac
  return 1
}

# ---- apply --include / --include-all to the default exclude set ----
# --include takes a CSV of extensions or path fragments (pdf, .txt, .planning, docs/) to review anyway.
# A leading dot is stripped so ".txt" and "txt" both work; matching is substring (generous toward inclusion).
if [ -n "$INCLUDE_CSV" ]; then
  printf '%s' "$INCLUDE_CSV" | tr ',' '\n' | sed 's/^[ .]*//;s/ *$//' | grep -v '^$' > "$WORK_DIR/include.txt" || true
  while IFS= read -r x || [ -n "$x" ]; do [ -n "$x" ] && INCLUDE+=("$x"); done < "$WORK_DIR/include.txt"
fi
if [ "$INCLUDE_ALL" = "1" ]; then
  EXCLUDES=()                                                # review everything; is_excluded short-circuits too
elif [ "${#INCLUDE[@]}" -gt 0 ]; then
  KEEP=()                                                    # drop pathspec tokens the user asked to include
  for tok in "${EXCLUDES[@]}"; do
    pat="${tok#:!}"; drop=0
    for inc in "${INCLUDE[@]}"; do case "$pat" in *"$inc"*) drop=1; break;; esac; done
    [ "$drop" = "0" ] && KEEP+=("$tok")
  done
  EXCLUDES=("${KEEP[@]}")
fi
if [ "$INCLUDE_ALL" = "1" ]; then echo "excludes=DISABLED (--include-all)"; elif [ "${#INCLUDE[@]}" -gt 0 ]; then echo "include_carveouts=${INCLUDE[*]}"; fi

MODE="diff"; PADDED=""; PHASE_DIR=""; SCOPE_LABEL=""; OUT_PATH="$WORK_DIR/review.md"

# ---------------- PHASE MODE ----------------
if [ -n "$PHASE" ]; then
  MODE="phase"
  case "$PHASE" in [0-9]) PADDED="0$PHASE";; *) PADDED="$PHASE";; esac
  PHASE_DIR=$(ls -d "$REPO_ROOT/.planning/phases/${PADDED}-"* 2>/dev/null | head -1 || true)
  if [ -z "$PHASE_DIR" ]; then echo "ERROR: no phase dir matching .planning/phases/${PADDED}-*"; exit 1; fi
  PHASE_NAME=$(basename "$PHASE_DIR" | sed "s/^${PADDED}-//")
  SCOPE_LABEL="${PADDED}-${PHASE_NAME}"
  OUT_PATH="$PHASE_DIR/${PADDED}-REVIEW.md"
  # Phase base ref: parent of the phase's first commit (commits whose msg references the phase number).
  # Used to diff key_files so the review sees ONLY the phase's changes, not whole files. Empty => no
  # phase commits found; payload then falls back to full files (best effort).
  PB=""
  PC=$(git log --oneline --all --grep="${PADDED}" --format="%H" 2>/dev/null || true)
  if [ -n "$PC" ]; then
    PB=$(echo "$PC" | tail -1)^
    git rev-parse "$PB" >/dev/null 2>&1 || PB=$(echo "$PC" | tail -1)
  fi
  if [ -n "$FILES_CSV" ]; then
    printf '%s' "$FILES_CSV" | tr ',' '\n' | sed 's/^ *//;s/ *$//' | grep -v '^$' > "$WORK_DIR/files.txt"
  else
    node -e '
      const fs=require("fs"),path=require("path");
      const dir=process.argv[1];
      const sums=fs.readdirSync(dir).filter(f=>/-SUMMARY\.md$/.test(f));
      const out=[];
      for(const s of sums){
        const c=fs.readFileSync(path.join(dir,s),"utf-8");
        const m=c.match(/^---\n([\s\S]*?)\n---/); if(!m) continue;
        let sec=null;
        for(const line of m[1].split("\n")){
          if(/^\s+created:/.test(line)){sec="c";continue;}
          if(/^\s+modified:/.test(line)){sec="m";continue;}
          if(/^\s*[\w-]+:/.test(line)&&!/^\s*-/.test(line)){sec=null;continue;}
          if(sec&&/^\s+-\s+(.+)/.test(line)){
            let r=line.match(/^\s+-\s+(.+)/)[1].trim().replace(/^[\x27"]|[\x27"]$/g,"").replace(/\s+\([^)]*\)\s*$/,"").split(/\s+—\s/)[0].trim();
            if(/\//.test(r)&&/\.[A-Za-z0-9]+$/.test(r)) out.push(r);
          }
        }
      }
      process.stdout.write([...new Set(out)].join("\n"));
    ' "$PHASE_DIR" > "$WORK_DIR/files.txt" 2>/dev/null || true
    if [ ! -s "$WORK_DIR/files.txt" ] && [ -n "$PB" ]; then
      git diff --name-only "${PB}..HEAD" -- . "${EXCLUDES[@]}" > "$WORK_DIR/files.txt" 2>/dev/null || true
    fi
  fi
  TMPF="$WORK_DIR/files.filtered"; : > "$TMPF"
  while IFS= read -r f || [ -n "$f" ]; do
    [ -z "$f" ] && continue
    if is_excluded "$f"; then continue; fi
    if [ -f "$REPO_ROOT/$f" ] || [ -f "$f" ]; then echo "$f"; fi
  done < "$WORK_DIR/files.txt" | sort -u > "$TMPF"
  mv "$TMPF" "$WORK_DIR/files.txt"
  NFILES=$(grep -c . "$WORK_DIR/files.txt" || echo 0)
  if [ "$NFILES" -eq 0 ]; then echo "EMPTY=1"; echo "MODE=phase"; echo "OUT_PATH=$OUT_PATH"; echo "WORK_DIR=$WORK_DIR"; echo "SCOPE_LABEL=$SCOPE_LABEL"; echo "DEPTH=$DEPTH"; exit 0; fi
  TOTAL=0; MAXTOTAL=12000; PERFILE=1200
  while IFS= read -r f || [ -n "$f" ]; do
    [ -z "$f" ] && continue
    AB="$REPO_ROOT/$f"; [ -f "$AB" ] || AB="$f"
    if [ -n "$PB" ]; then
      # ONLY the phase's changes to this file (diff vs phase base). Skip if unchanged.
      D=$(git diff "${PB}..HEAD" -- "$f" 2>/dev/null || true)
      [ -z "$D" ] && continue
      LN=$(printf '%s\n' "$D" | wc -l)
      printf '\n=== DIFF: %s (%s changed lines) ===\n' "$f" "$LN" >> "$PAYLOAD"
      printf '%s\n' "$D" | sed -n "1,${PERFILE}p" >> "$PAYLOAD"
    else
      # No phase base resolved — fall back to the full file (best effort).
      LN=$(wc -l < "$AB" 2>/dev/null || echo 0)
      printf '\n=== FILE (no phase base; full file): %s (%s lines) ===\n' "$f" "$LN" >> "$PAYLOAD"
      sed -n "1,${PERFILE}p" "$AB" >> "$PAYLOAD"
    fi
    [ "$LN" -gt "$PERFILE" ] && printf '\n... [truncated at %s lines] ...\n' "$PERFILE" >> "$PAYLOAD"
    TOTAL=$((TOTAL + LN))
    if [ "$TOTAL" -gt "$MAXTOTAL" ]; then printf '\n... [remaining files omitted: payload > %s lines] ...\n' "$MAXTOTAL" >> "$PAYLOAD"; break; fi
  done < "$WORK_DIR/files.txt"
  if [ ! -s "$PAYLOAD" ]; then echo "EMPTY=1"; echo "MODE=phase"; echo "OUT_PATH=$OUT_PATH"; echo "WORK_DIR=$WORK_DIR"; echo "SCOPE_LABEL=$SCOPE_LABEL"; echo "DEPTH=$DEPTH"; exit 0; fi

# ---------------- DIFF MODE ----------------
else
  BASE=$(git rev-parse --abbrev-ref origin/HEAD 2>/dev/null | sed 's#^origin/##')
  [ -n "$BASE" ] || BASE="main"   # fallback must key off git, not sed's exit status
  SCOPE="${DIFF_ARGS:-origin/${BASE}...HEAD}"
  SCOPE_LABEL="$SCOPE"
  if [ -n "$FILES_CSV" ]; then
    printf '%s' "$FILES_CSV" | tr ',' '\n' | sed 's/^ *//;s/ *$//' | grep -v '^$' > "$WORK_DIR/files.raw"
    : > "$PAYLOAD"; : > "$WORK_DIR/files.txt"
    while IFS= read -r f || [ -n "$f" ]; do
      [ -z "$f" ] && continue
      if is_excluded "$f"; then continue; fi
      # ONLY the changes to this file in scope. Skip files with no diff (review changed code, not whole files).
      D=$(git diff $SCOPE -- "$f" 2>/dev/null || true)
      [ -z "$D" ] && continue
      echo "$f" >> "$WORK_DIR/files.txt"
      printf '\n=== DIFF: %s ===\n' "$f" >> "$PAYLOAD"; printf '%s\n' "$D" | sed -n '1,1500p' >> "$PAYLOAD"
    done < "$WORK_DIR/files.raw"
  else
    git diff $SCOPE -- . "${EXCLUDES[@]}" > "$PAYLOAD"
    git diff --name-only $SCOPE -- . "${EXCLUDES[@]}" > "$WORK_DIR/files.txt" 2>/dev/null || true
  fi
  DIFF_LINES=$(wc -l < "$PAYLOAD")
  if [ "$DIFF_LINES" -eq 0 ]; then echo "EMPTY=1"; echo "MODE=diff"; echo "OUT_PATH=$OUT_PATH"; echo "WORK_DIR=$WORK_DIR"; exit 0; fi
  MAX_LINES=10000
  if [ "$DIFF_LINES" -gt "$MAX_LINES" ]; then head -n "$MAX_LINES" "$PAYLOAD" > "$PAYLOAD.t" && mv "$PAYLOAD.t" "$PAYLOAD"; echo "truncated=1 (was $DIFF_LINES)"; fi
fi

# ---------------- language-aware checks (only for langs present) ----------------
EXTS=$(sed 's/.*\.//' "$WORK_DIR/files.txt" 2>/dev/null | sort -u | tr '\n' ' ')
LANG=""
case " $EXTS " in *" js "*|*" jsx "*|*" ts "*|*" tsx "*) LANG="$LANG\n- JS/TS: unchecked .length, missing await, unhandled promise rejection, 'as any', == vs ===, null-coalescing gaps, dangerouslySetInnerHTML";; esac
case " $EXTS " in *" py "*) LANG="$LANG\n- Python: bare except, mutable default args, f-string/SQL injection, eval(), missing 'with' for files";; esac
case " $EXTS " in *" go "*) LANG="$LANG\n- Go: unchecked error returns, goroutine leaks, context not passed, defer-in-loop, data races";; esac
case " $EXTS " in *" c "*|*" cpp "*|*" h "*|*" hpp "*) LANG="$LANG\n- C/C++: buffer overflow, use-after-free, null deref, missing bounds checks, leaks";; esac
case " $EXTS " in *" sh "*|*" bash "*) LANG="$LANG\n- Shell: unquoted vars, eval, missing set -e, command injection via interpolation";; esac
[ -z "$LANG" ] && LANG="\n- (generic) trace edge cases: nulls, empty collections, boundaries, error paths"

# ---------------- project conventions ----------------
CONV=""
[ -f "$REPO_ROOT/CLAUDE.md" ] && CONV="$(sed -n '1,200p' "$REPO_ROOT/CLAUDE.md")"
SKILLS=""
[ -d "$REPO_ROOT/.claude/skills" ] && SKILLS=$(ls "$REPO_ROOT/.claude/skills" 2>/dev/null | tr '\n' ',' | sed 's/,$//')

# ---------------- optional structural pre-pass ----------------
STRUCT_BLOCK=""
if [ "$STRUCTURAL" -eq 1 ]; then
  if command -v fallow >/dev/null 2>&1; then
    SJ=$(cat "$WORK_DIR/files.txt" | timeout 90 fallow audit --json --stdin-files 2>/dev/null || true)
    [ -n "$SJ" ] && STRUCT_BLOCK="$SJ"
  elif command -v semgrep >/dev/null 2>&1; then
    SJ=$(timeout 90 semgrep --config auto --json $(tr '\n' ' ' < "$WORK_DIR/files.txt") 2>/dev/null || true)
    [ -n "$SJ" ] && STRUCT_BLOCK="$SJ"
  fi
  [ -z "$STRUCT_BLOCK" ] && echo "structural=skipped (no binary / no findings / timeout)"
fi

# ---------------- optional PR-comment context (best-effort, non-fatal) ----------------
# If the branch has an open PR, feed its UNRESOLVED review comments to the models as PRIOR signal so
# they dedupe (don't re-raise) and can confirm/refute open threads. Default ON; --no-pr-comments to skip.
# GitHub auto-detects the PR from the branch via gh. Any failure => silent skip.
PR_BLOCK=""
if [ "$PR_COMMENTS" -eq 1 ]; then
  REMOTE=$(git remote get-url origin 2>/dev/null || true)
  case "$REMOTE" in
    *github.com*)
      if command -v gh >/dev/null 2>&1 && command -v jq >/dev/null 2>&1; then
        OWREPO=$(gh repo view --json owner,name -q '"\(.owner.login)/\(.name)"' 2>/dev/null || true)
        PRNUM="$PR"; [ -z "$PRNUM" ] && PRNUM=$(gh pr view --json number -q .number 2>/dev/null || true)
        if [ -n "$OWREPO" ] && [ -n "$PRNUM" ]; then
          OWNER="${OWREPO%/*}"; REPO="${OWREPO#*/}"
          PR_BLOCK=$(gh api graphql -f query='query($owner:String!,$repo:String!,$pr:Int!){repository(owner:$owner,name:$repo){pullRequest(number:$pr){reviewThreads(first:100){nodes{isResolved path line comments(first:5){nodes{author{login} body}}}} reviews(first:50){nodes{author{login} state body}}}}}' \
            -f owner="$OWNER" -f repo="$REPO" -F pr="$PRNUM" 2>/dev/null \
            | jq -r '.data.repository.pullRequest as $p
                | ([$p.reviewThreads.nodes[] | select(.isResolved==false)
                     | "- [\(.path):\(.line // "?")] \(.comments.nodes[0].author.login // "?"): \((.comments.nodes[0].body // "") | gsub("\\s+";" ") | gsub("^ | $";"") | .[0:300])"]
                   + [$p.reviews.nodes[] | select((.body // "")!="" and .state!="APPROVED")
                     | "- [review:\(.state)] \(.author.login // "?"): \((.body) | gsub("\\s+";" ") | gsub("^ | $";"") | .[0:300])"])
                | .[0:60] | .[]' 2>/dev/null || true)
          if [ -n "$PR_BLOCK" ]; then echo "pr_comments=GitHub #$PRNUM ($(printf '%s\n' "$PR_BLOCK" | grep -c '^- ') open)"; else echo "pr_comments=none open (GitHub #$PRNUM)"; fi
        else
          echo "pr_comments=skipped (no PR for this branch)"
        fi
      else
        echo "pr_comments=skipped (gh/jq not on PATH)"
      fi
      ;;
    *) echo "pr_comments=skipped (unrecognized remote)";;
  esac
  # Persist for Step 3 so the synthesized REVIEW.md can echo the PR comments that were considered.
  [ -n "$PR_BLOCK" ] && printf '%s\n' "$PR_BLOCK" > "$WORK_DIR/pr-comments.txt"
fi

# ---------------- depth instruction ----------------
case "$DEPTH" in
  quick)    DEPTH_DESC="Quick: pattern-scan for hardcoded secrets, dangerous calls (eval/exec/innerHTML), debug artifacts, empty catch blocks. Do not deep-trace.";;
  standard) DEPTH_DESC="Standard: reason about each changed region in context; apply the language checks below; flag >50-line funcs, deep nesting, missing async error handling, hardcoded config, type-safety gaps.";;
  deep)     DEPTH_DESC="Deep: all of standard PLUS cross-file analysis — trace call chains across the provided files, check type consistency at boundaries, verify error propagation, detect state-mutation inconsistency.";;
esac

# ---------------- assemble prompt from shared rubric ----------------
{
  cat "$RUBRIC/reviewer-rubric.md"
  printf '\n## Depth = %s\n%s\n' "$DEPTH" "$DEPTH_DESC"
  printf '\n## Language-aware checks%b\n' "$LANG"
  [ -n "$CONV" ] && printf '\n## Project conventions (from ./CLAUDE.md — violations here are valid findings)\n%s\n' "$CONV"
  [ -n "$SKILLS" ] && printf '\n## Project skills present (.claude/skills): %s — honor their rules.\n' "$SKILLS"
  [ -n "$STRUCT_BLOCK" ] && printf '\n## Structural findings (GROUND TRUTH from static analysis — build on these, do not contradict)\n%s\n' "$STRUCT_BLOCK"
  [ -n "$PR_BLOCK" ] && printf '\n## Existing PR review comments (PRIOR signal — do NOT re-raise these; you MAY confirm, refute, or extend them, and flag any the diff still does not address)\n%s\n' "$PR_BLOCK"
  cat "$RUBRIC/output-contract.md"
  printf '\n=== BEGIN CODE ===\n'
  cat "$PAYLOAD"
  printf '\n=== END CODE ===\n'
} > "$PROMPT_FILE"

# ---------------- discover models ----------------
ALL_MODELS=$(copilot help config 2>&1 | sed -n 's/^.*- "\([^"]*\)".*/\1/p')

echo "MODE=$MODE"
echo "DEEP=$DEEP"
echo "DEPTH=$DEPTH"
echo "SCOPE_LABEL=$SCOPE_LABEL"
echo "OUT_PATH=$OUT_PATH"
echo "WORK_DIR=$WORK_DIR"
echo "RUBRIC=$RUBRIC"
[ "$MODE" = "phase" ] && echo "PHASE_DIR=$PHASE_DIR" && echo "PADDED=$PADDED"
echo "FILES_REVIEWED=$(grep -c . "$WORK_DIR/files.txt" 2>/dev/null || echo 0)"

if [ "$DEEP" -ne 1 ]; then
  # ---- FAST PATH: single model, inline, synchronous ----
  MODEL=$(echo "$ALL_MODELS" | grep 'codex' | sort -r | head -1)
  [ -z "$MODEL" ] && MODEL=$(echo "$ALL_MODELS" | grep '^claude-sonnet-' | sort -r | head -1)
  if [ -z "$MODEL" ]; then echo "ERROR: no codex/sonnet model in Copilot catalog. Run 'copilot help config'."; exit 1; fi
  echo "Using model: $MODEL"
  echo "=== FINDINGS ==="
  copilot --model "$MODEL" --log-level none --allow-all-paths -p "@$PROMPT_FILE"
  echo "FAST_DONE=1"
  exit 0
fi

# ---- DEEP PATH: emit the four model names for Step 2 fan-out ----
# codex/sonnet auto-resolve to the catalog's newest; gpt/opus are PINNED because
# the newest previews (gpt-5.5, claude-opus-4.8) ship broken — dead as of
# 2026-06. Bump these when the next stable lands.
MODEL_CODEX=$(echo "$ALL_MODELS" | grep 'codex' | sort -r | head -1)
MODEL_GPT=gpt-5.4
MODEL_OPUS=claude-opus-4.6
MODEL_SONNET=$(echo "$ALL_MODELS" | grep '^claude-sonnet-' | sort -r | head -1)
# Validate resolution: warn on any empty family, abort if NONE resolved.
# Step 2 guards each fan-out call so an empty family is skipped, never run as `--model ""`.
RESOLVED=0
for pair in "codex:$MODEL_CODEX" "gpt:$MODEL_GPT" "opus:$MODEL_OPUS" "sonnet:$MODEL_SONNET"; do
  if [ -n "${pair#*:}" ]; then RESOLVED=$((RESOLVED + 1)); else echo "WARN: no ${pair%%:*} model in catalog — it will be skipped in the fan-out"; fi
done
if [ "$RESOLVED" -eq 0 ]; then echo "ERROR: no Copilot models resolved. Run 'copilot help config'."; exit 1; fi
printf '%s\n' "$MODEL_CODEX" "$MODEL_GPT" "$MODEL_OPUS" "$MODEL_SONNET" > "$WORK_DIR/models.txt"
echo "MODEL_CODEX=$MODEL_CODEX"
echo "MODEL_GPT=$MODEL_GPT"
echo "MODEL_OPUS=$MODEL_OPUS"
echo "MODEL_SONNET=$MODEL_SONNET"
echo "models_resolved=$RESOLVED/4"
echo "prompt_ready=1"`

## Branch on the Step 1 output

- **`EMPTY=1`** — diff mode: report "nothing to review — diff is empty" and stop. Phase mode: **Write** a skipped `REVIEW.md` to `OUT_PATH` with frontmatter `status: skipped`, all `findings` `0`, and a one-line body ("No source files in scope after filtering"), then stop.
- **`FAST_DONE=1`** (no `--deep`) — Step 1 already ran the single-model review and printed its `SEVERITY/FILE/ISSUE/FIX` blocks under `=== FINDINGS ===`. Summarize them inline for the user, grouped Critical → Warning → Info, each as one line `file:line — issue — fix`. If the model printed `NO FINDINGS`, say so in one line. If Step 1 reported `pr_comments=…` with open items (and `$WORK_DIR/pr-comments.txt` exists), add a short **PR comments considered** list beneath the findings so the user sees what existing PR feedback was folded in. **Do not** write a file. Done.
- **`prompt_ready=1`** (`--deep`) — proceed to Step 2.

## Step 2: Fan out four reviews (`--deep` only; ALWAYS background)

Using `WORK_DIR` and `MODEL_*` from Step 1, run with `run_in_background: true`:

```
set -e
WORK_DIR="<WORK_DIR>"
MODEL_CODEX="<MODEL_CODEX>"; MODEL_GPT="<MODEL_GPT>"; MODEL_OPUS="<MODEL_OPUS>"; MODEL_SONNET="<MODEL_SONNET>"

# Launch one review per RESOLVED model only. An empty family is skipped here —
# never invoked as `copilot --model ""` (which would fail and pollute the synthesis).
run_model() {  # $1=family label, $2=model id
  [ -z "$2" ] && { echo "$1: skipped (no model resolved)"; return; }
  ( copilot --model "$2" --log-level none --allow-all-paths -p "@$WORK_DIR/prompt.txt" > "$WORK_DIR/$1.md" 2>&1 \
      && echo "$1: ok" || echo "$1: failed (exit $?)" ) &
}
run_model codex  "$MODEL_CODEX"
run_model gpt    "$MODEL_GPT"
run_model opus   "$MODEL_OPUS"
run_model sonnet "$MODEL_SONNET"
wait

echo "---"
for m in codex gpt opus sonnet; do echo "${m}_bytes=$(wc -c < "$WORK_DIR/$m.md" 2>/dev/null || echo 0)"; done
echo "WORK_DIR=$WORK_DIR"
```

Tell the user: "Reviews running in background — I'll synthesize into GSD `REVIEW.md` format when they complete. Continue working."

## Step 3: Synthesize → GSD REVIEW.md (`--deep`, after background completes)

**Read** `$RUBRIC/review-schema.md` (the exact output schema + synthesis rules), `$WORK_DIR/models.txt`, `$WORK_DIR/files.txt`, the four outputs (`codex.md`, `gpt.md`, `opus.md`, `sonnet.md`), and — if it exists — `$WORK_DIR/pr-comments.txt` (the open PR comments that were fed to the models). If a file is empty or an error, note it and continue with the rest.

Merge the models' `SEVERITY/FILE/ISSUE/FIX` blocks per the schema's rules (dedupe across models, consensus→confidence, verdict→severity, performance→INFO, assign `CR-`/`WR-`/`IN-` IDs), then **Write** the report to `OUT_PATH` following `review-schema.md` EXACTLY.

If `$WORK_DIR/pr-comments.txt` exists and is non-empty, add the `## PR comments considered` section per the schema — placed **after `## Model Notes`, before the footer** (exactly where `review-schema.md` puts it). List each captured PR comment as a bullet (the file is already whitespace-collapsed and truncated; reproduce it as-is, do not re-expand), and where a synthesized finding corresponds to one, note the finding ID — so the reader sees which existing PR feedback the review confirms, refutes, or leaves open. If the file is absent, omit the section entirely (do not fabricate it).

## Step 4: Save & report

- The report is at `OUT_PATH`.
- **Phase mode:** `OUT_PATH` is `<phase_dir>/<NN>-REVIEW.md`; also copy it to `$WORK_DIR/review.md`. Tell the user they can now run `/gsd:code-review <N> --fix` to auto-apply.
- **Diff mode:** `OUT_PATH` is `$WORK_DIR/review.md`.

End by printing the finding counts (critical/warning/info/total) and the full `OUT_PATH`.
