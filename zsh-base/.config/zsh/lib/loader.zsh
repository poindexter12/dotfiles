typeset -gA ZSH_CONFIG_ROOT_LABELS=()
typeset -ga ZSH_CONFIG_ENABLED_ROOTS=()
typeset -ga ZSH_CONFIG_EFFECTIVE_FRAGMENTS=()
typeset -g ZSH_CONFIG_COMPINIT_DONE=0

_zsh_config_verbose() {
  [[ "${ZSH_CONFIG_VERBOSE:-0}" == "1" ]] || return 0
  print -u2 -- "zsh config: $*"
}

_zsh_config_record_root() {
  local root="$1"
  local label="$2"
  ZSH_CONFIG_ENABLED_ROOTS+=("$root")
  ZSH_CONFIG_ROOT_LABELS["$root"]="$label"
}

_zsh_config_root_label() {
  local root="$1"

  if [[ "$root" == "${ZDOTDIR:-$HOME}/.config/zsh" ]]; then
    print -r -- personal
  elif [[ "$root" == "${ZDOTDIR:-$HOME}/.config/zsh-work" ]]; then
    print -r -- work
  elif [[ "$root" == "${ZDOTDIR:-$HOME}/.config/zsh-local" ]]; then
    print -r -- local
  else
    print -r -- custom
  fi
}

_zsh_config_resolve_roots() {
  local root real_root label
  local -A seen=()

  ZSH_CONFIG_ENABLED_ROOTS=()

  for root in "${ZSH_CONFIG_ROOTS[@]}"; do
    [[ -n "$root" ]] || continue
    [[ -d "$root" ]] || continue
    real_root="${root:a}"
    [[ -n "${seen[$real_root]:-}" ]] && continue
    seen["$real_root"]=1
    label="$(_zsh_config_root_label "$real_root")"
    _zsh_config_record_root "$real_root" "$label"
  done
}

_zsh_config_setup_fpath() {
  local root dir

  for root in "${ZSH_CONFIG_ENABLED_ROOTS[@]}"; do
    for dir in "$root/completions" "$root/functions"; do
      [[ -d "$dir" ]] || continue
      fpath=("$dir" $fpath)
      _zsh_config_verbose "fpath prepend $dir"
    done
  done
}

_zsh_config_collect_fragments() {
  local root fragment pair
  local sep=$'\x1f'
  local -a fragment_pairs=()

  for root in "${ZSH_CONFIG_ENABLED_ROOTS[@]}"; do
    for fragment in "$root"/conf.d/*.zsh(N); do
      fragment_pairs+=("${fragment:t}${sep}${fragment}")
    done
  done

  ZSH_CONFIG_EFFECTIVE_FRAGMENTS=()
  for pair in "${(@on)fragment_pairs}"; do
    ZSH_CONFIG_EFFECTIVE_FRAGMENTS+=("${pair#*$sep}")
  done
}

_zsh_config_source_fragments() {
  local fragment

  for fragment in "${ZSH_CONFIG_EFFECTIVE_FRAGMENTS[@]}"; do
    export ZSH_CONFIG_CURRENT_FRAGMENT="$fragment"
    _zsh_config_verbose "source $fragment"
    source "$fragment"
  done

  unset ZSH_CONFIG_CURRENT_FRAGMENT
}

_zsh_config_compinit() {
  (( ZSH_CONFIG_COMPINIT_DONE == 0 )) || return 0
  (( ${+_comps} == 0 )) || return 0
  ZSH_CONFIG_COMPINIT_DONE=1
  autoload -Uz compinit
  compinit
}

zsh-config-roots() {
  emulate -L zsh

  local i count="${#ZSH_CONFIG_ENABLED_ROOTS}"
  (( count > 0 )) || return 0

  for i in {1..$count}; do
    local root="${ZSH_CONFIG_ENABLED_ROOTS[$i]}"
    local label="$(_zsh_config_root_label "$root")"
    local precedence="lower"
    (( i == count )) && precedence="higher"
    printf '%d  %-8s %s (%s precedence)\n' "$i" "$label" "$root" "$precedence"
  done
}

zsh-config-list() {
  emulate -L zsh

  local verbose=0
  [[ "${1:-}" == "-v" ]] && verbose=1

  local fragment root label name
  for fragment in "${ZSH_CONFIG_EFFECTIVE_FRAGMENTS[@]}"; do
    root="${fragment:h:h}"
    label="$(_zsh_config_root_label "$root")"
    name="${fragment:t}"
    if (( verbose )); then
      printf '%-20s %-8s %s\n' "$name" "$label" "$fragment"
    else
      printf '%-20s %s\n' "$name" "$label"
    fi
  done
}

zsh-config-which() {
  emulate -L zsh
  zmodload zsh/parameter 2>/dev/null

  local name="$1"
  [[ -n "$name" ]] || {
    print -u2 -- "usage: zsh-config-which <name>"
    return 2
  }

  if (( $+aliases[$name] )); then
    print -- "$name"
    print -- "  type: alias"
    print -- "  value: ${aliases[$name]}"
    print -- "  source: unknown"
    return 0
  fi

  if (( $+functions[$name] )); then
    autoload +X -- "$name" 2>/dev/null || true
    local source_file="${functions_source[$name]:-unknown}"
    local root=unknown
    local candidate
    for candidate in "${ZSH_CONFIG_ENABLED_ROOTS[@]}"; do
      case "$source_file" in
        "$candidate"/*)
          root="$(_zsh_config_root_label "$candidate")"
          break
          ;;
      esac
    done
    print -- "$name"
    print -- "  type: function"
    print -- "  source: $source_file"
    print -- "  root: $root"
    return 0
  fi

  local whence_output
  whence_output=$(whence -v -- "$name" 2>/dev/null) || {
    print -u2 -- "$name not found"
    return 1
  }

  print -- "$name"
  print -- "  type: command"
  print -- "  resolved: ${commands[$name]:-unknown}"
  print -- "  detail: $whence_output"
}

zsh-config-lint() {
  emulate -L zsh

  local errors=0
  local root resolved_root label fragment base prefix file fun winner winner_root
  local -A seen_roots=() resolved_roots=() seen_prefixes=() function_winners=() completion_winners=()
  local -a lines=()

  for root in "${ZSH_CONFIG_ROOTS[@]}"; do
    [[ -n "$root" ]] || continue
    root="${root:a}"
    if [[ -n "${seen_roots[$root]:-}" ]]; then
      lines+=("ERROR duplicate root: $root")
      ((errors++))
      continue
    fi
    seen_roots["$root"]=1
    [[ -d "$root" ]] || lines+=("WARN missing optional root: $root")
  done

  for root in "${ZSH_CONFIG_ROOTS[@]}"; do
    [[ -n "$root" ]] || continue
    resolved_root="${root:a}"
    [[ -d "$resolved_root" ]] || continue
    [[ -n "${resolved_roots[$resolved_root]:-}" ]] && continue
    resolved_roots["$resolved_root"]=1

    for fragment in "$resolved_root"/conf.d/*.zsh(N); do
      base="${fragment:t}"
      case "$base" in
        [0-9][0-9]-*.zsh)
          ;;
        *)
          lines+=("ERROR malformed fragment name: $fragment")
          ((errors++))
          continue
          ;;
      esac
      prefix="${base[1,2]}"
      if (( ${+seen_prefixes[$prefix]} )); then
        lines+=("ERROR duplicate fragment prefix $prefix:")
        lines+=("  ${seen_prefixes[$prefix]}")
        lines+=("  $fragment")
        ((errors++))
      else
        seen_prefixes[$prefix]="$fragment"
      fi
    done
  done

  for root in "${ZSH_CONFIG_ENABLED_ROOTS[@]}"; do
    label="$(_zsh_config_root_label "$root")"

    for file in "$root"/functions/*(N-.); do
      fun="${file:t}"
      if [[ -z "${function_winners[$fun]:-}" ]]; then
        function_winners[$fun]="$file"
      else
        winner="${function_winners[$fun]}"
        winner_root="${winner:h:h}"
        lines+=("INFO function collision:")
        lines+=("  $fun")
        lines+=("  winner: ${label}/functions/$fun")
        lines+=("  shadowed: $(_zsh_config_root_label "$winner_root")/functions/$fun")
        function_winners[$fun]="$file"
      fi
    done

    for file in "$root"/completions/*(N-.); do
      fun="${file:t}"
      if [[ -z "${completion_winners[$fun]:-}" ]]; then
        completion_winners[$fun]="$file"
      else
        winner="${completion_winners[$fun]}"
        winner_root="${winner:h:h}"
        lines+=("INFO completion collision:")
        lines+=("  $fun")
        lines+=("  winner: ${label}/completions/$fun")
        lines+=("  shadowed: $(_zsh_config_root_label "$winner_root")/completions/$fun")
        completion_winners[$fun]="$file"
      fi
    done
  done

  (( ${#lines[@]} > 0 )) && print -rl -- "${lines[@]}"
  return $(( errors > 0 ))
}

zsh_config_bootstrap() {
  _zsh_config_resolve_roots
  _zsh_config_setup_fpath
  _zsh_config_collect_fragments
  _zsh_config_source_fragments
  _zsh_config_setup_fpath
  _zsh_config_compinit
}
