#!/usr/bin/env bash
set -u

ROOT_DIR=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)
# shellcheck source=../lib/guard.sh
. "$ROOT_DIR/lib/guard.sh"

PASS=0
FAIL=0
TMP_DIR=$(mktemp -d)
trap 'rm -rf "$TMP_DIR"' EXIT

ok() {
  PASS=$((PASS + 1))
  printf 'ok - %s\n' "$1"
}

not_ok() {
  FAIL=$((FAIL + 1))
  printf 'not ok - %s\n' "$1"
}

assert_match() {
  local label="$1"
  local line="$2"
  local expected="$3"
  local rule
  guard_init "$ROOT_DIR/config/guard.yml"
  if rule=$(guard_match_line "$line"); then
    if [[ "$rule" == "$expected" ]]; then
      ok "$label"
    else
      not_ok "$label (got $rule)"
    fi
  else
    not_ok "$label (no match)"
  fi
}

assert_clean() {
  local label="$1"
  local line="$2"
  guard_init "$ROOT_DIR/config/guard.yml"
  if guard_match_line "$line" >/dev/null; then
    not_ok "$label"
  else
    ok "$label"
  fi
}

assert_match "private key header" '-----BEGIN RSA PRIVATE KEY-----' "private_key"
assert_match "cloud access key" 'AKIA1234567890ABCDEF' "aws_access_key"
assert_match "generic assignment" 'api_key = "0123456789abcdef"' "generic_secret"
assert_match "dns key fragment" 'v=spf1 ?key=abcdefghijklmnopqrst' "dns_key_fragment"
assert_clean "allowlisted documentation key" 'AKIAIOSFODNN7EXAMPLE'
assert_clean "plain configuration" 'dns_server: 192.0.2.53'

LONG_LINE=$(printf 'a%.0s' {1..250})
assert_match "long staged line" "$LONG_LINE" "line_length"

printf 'clean line\napi_key = "0123456789abcdef"\n' > "$TMP_DIR/sample.txt"
if guard_scan_file "$TMP_DIR/sample.txt" >/dev/null 2>"$TMP_DIR/scan.err"; then
  not_ok "scan_file reports a finding"
else
  if grep -q 'sample.txt:2: generic_secret' "$TMP_DIR/scan.err"; then
    ok "scan_file reports a finding"
  else
    not_ok "scan_file reports line number and rule"
  fi
fi

if command -v git >/dev/null 2>&1; then
  REPO_DIR="$TMP_DIR/repo"
  mkdir -p "$REPO_DIR"
  git -C "$REPO_DIR" init -q
  printf 'api_key = "0123456789abcdef"\n' > "$REPO_DIR/staged.txt"
  git -C "$REPO_DIR" add staged.txt
  if (cd "$REPO_DIR" && "$ROOT_DIR/hooks/pre-commit" >/dev/null 2>&1); then
    not_ok "pre-commit blocks a staged generic secret"
  else
    ok "pre-commit blocks a staged generic secret"
  fi
  git -C "$REPO_DIR" rm --cached --ignore-unmatch -q staged.txt
  printf 'plain text\n' > "$REPO_DIR/clean.txt"
  git -C "$REPO_DIR" add clean.txt
  if (cd "$REPO_DIR" && "$ROOT_DIR/hooks/pre-commit" >/dev/null 2>&1); then
    ok "pre-commit allows a clean staged file"
  else
    not_ok "pre-commit allows a clean staged file"
  fi
else
  printf 'skip - git not available\n'
fi

printf '\n%d passed, %d failed\n' "$PASS" "$FAIL"
if (( FAIL > 0 )); then
  exit 1
fi
exit 0
