#!/usr/bin/env bash
# Shared scanning helpers for Env Secret Guard.

GUARD_MAX_LINE=${GUARD_MAX_LINE:-240}
GUARD_ALLOWLIST=()
GUARD_PATTERN_PRIVATE='-----BEGIN (RSA |EC |OPENSSH )?PRIVATE KEY-----'
GUARD_PATTERN_AWS='(AKIA|ASIA)[0-9A-Z]{16}'
GUARD_PATTERN_GENERIC='(api[_-]?key|secret|token|passwd|password)[[:space:]]*[:=][[:space:]]*[^[:space:]]{16,}'
GUARD_PATTERN_DNS='[?&]key=[A-Za-z0-9]{20,}'

guard_init() {
  local config_file="${1:-}"
  local line value item
  GUARD_MAX_LINE=240
  GUARD_ALLOWLIST=()
  if [[ -z "$config_file" || ! -f "$config_file" ]]; then
    return 0
  fi
  while IFS= read -r line; do
    case "$line" in
      max_line_length:*)
        value=${line#max_line_length:}
        value=${value//[[:space:]]/}
        if [[ "$value" =~ ^[0-9]+$ ]]; then
          GUARD_MAX_LINE="$value"
        fi
        ;;
      "  - "*)
        item=${line#  - }
        if [[ -n "$item" ]]; then
          GUARD_ALLOWLIST+=("$item")
        fi
        ;;
    esac
  done < "$config_file"
  return 0
}

guard_match_line() {
  local line="$1"
  local item
  for item in "${GUARD_ALLOWLIST[@]}"; do
    if [[ -n "$item" && "$line" == *"$item"* ]]; then
      return 1
    fi
  done
  if (( ${#line} > GUARD_MAX_LINE )); then
    printf 'line_length\n'
    return 0
  fi
  if [[ "$line" =~ $GUARD_PATTERN_PRIVATE ]]; then
    printf 'private_key\n'
    return 0
  fi
  if [[ "$line" =~ $GUARD_PATTERN_AWS ]]; then
    printf 'aws_access_key\n'
    return 0
  fi
  if [[ "$line" =~ $GUARD_PATTERN_GENERIC ]]; then
    printf 'generic_secret\n'
    return 0
  fi
  if [[ "$line" =~ $GUARD_PATTERN_DNS ]]; then
    printf 'dns_key_fragment\n'
    return 0
  fi
  return 1
}

guard_scan_file() {
  local file="$1"
  local line rule status=0 lineno=0
  if [[ ! -f "$file" ]]; then
    printf 'guard: missing file: %s\n' "$file" >&2
    return 2
  fi
  while IFS= read -r line || [[ -n "$line" ]]; do
    lineno=$((lineno + 1))
    if rule=$(guard_match_line "$line"); then
      printf '%s:%d: %s\n' "$file" "$lineno" "$rule" >&2
      status=1
    fi
  done < "$file"
  return "$status"
}

guard_scan_staged() {
  local path=""
  local line rule status=0
  while IFS= read -r line; do
    case "$line" in
      "+++ b/"*)
        path=${line#+++ b/}
        ;;
      "+++ /dev/null"*)
        path=""
        ;;
      "+"*)
        if [[ "$line" == "+++"* ]]; then
          continue
        fi
        line=${line#+}
        if rule=$(guard_match_line "$line"); then
          printf '%s: staged line matches %s\n' "${path:-unknown}" "$rule" >&2
          status=1
        fi
        ;;
    esac
  done < <(git diff --cached --unified=0 --no-color --no-ext-diff)
  return "$status"
}
