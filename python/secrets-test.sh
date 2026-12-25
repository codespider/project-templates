#!/usr/bin/env bash
# Regression test for `just secrets`: it must catch untracked and Git-ignored
# files and committed history, while skipping only tool-managed directories.
# Uses a synthetic token matched by a test-only rule; no real credentials.
# Needs network access (the recipe downloads and checksum-verifies gitleaks) and `just`.
# Usage: bash python/secrets-test.sh
set -euo pipefail

die() { echo "error: $*" >&2; exit 1; }

command -v just >/dev/null 2>&1 || die "missing just (https://just.systems/)"
command -v git >/dev/null 2>&1 || die "missing git"
use_uv_copier=1
if command -v copier >/dev/null 2>&1; then
  case "$(copier --version 2>/dev/null | awk '{print $NF}')" in 9.*) use_uv_copier=0 ;; esac
fi
if [[ $use_uv_copier -eq 1 ]]; then command -v uv >/dev/null 2>&1 || die "Copier 9.x and uv are both missing"; fi
run_copier() {
  if [[ $use_uv_copier -eq 1 ]]; then
    uv tool run --from 'copier>=9,<10' copier "$@"
  else
    copier "$@"
  fi
}
tgit() { git -c user.name=Test -c user.email=test@example.org -c commit.gpgsign=false "$@"; }

repo_root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
trap 'exit 130' INT TERM
cd -- "$tmp"

run_copier copy --defaults --quiet --vcs-ref=HEAD \
  -d project_slug=secrets-demo -d security_email=security@example.org \
  "$repo_root" "secrets demo" >/dev/null 2>&1
cd -- "secrets demo"
git init -q -b main

# Test-only rule. The token is assembled here so this script never contains a match.
cat >> .gitleaks.toml <<'EOF'

[[rules]]
id = "synthetic-test-token"
description = "Synthetic token used only by secrets-test.sh"
regex = '''SYNTHETIC_TEST_TOKEN_[A-Z0-9]{16}'''
EOF
token="SYNTHETIC_TEST_TOKEN_""0123456789ABCDEF"
tgit add -A
tgit commit -q -m "initial"

passes() { just secrets >/dev/null 2>&1; }
expect_pass() { passes || die "expected a clean scan: $1"; echo "ok (clean): $1"; }
expect_fail() { if passes; then die "leak was NOT detected: $1"; fi; echo "ok (detected): $1"; }
plant() { mkdir -p "$(dirname "$1")"; printf 'value=%s\n' "$token" > "$1"; }

expect_pass "baseline"

plant notes.txt
expect_fail "untracked file"
rm notes.txt

plant .env
expect_fail "Git-ignored .env file"
rm .env

for ignored in .venv/lib/x.txt .tools/x.txt dist/x.txt build/x.txt .mypy_cache/x.txt \
  .pytest_cache/x.txt .ruff_cache/x.txt; do
  plant "$ignored"
done
expect_pass "tool-managed root directories are skipped"
rm -rf .venv .tools/x.txt dist build .mypy_cache .pytest_cache .ruff_cache

plant docs/dist/x.txt
expect_fail "nested dist/ is not exempt (exclusions are anchored at the root)"
rm -rf docs/dist

plant src/leaked.txt
tgit add -A
tgit commit -q -m "add leak"
expect_fail "committed file"
git rm -q src/leaked.txt
tgit commit -q -m "remove leak"
expect_fail "leak only present in history"

echo "secrets test passed"
