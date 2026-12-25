#!/usr/bin/env bash
# Verify that the `description` answer is rendered into pyproject.toml as a valid
# TOML string whose parsed value equals the answer exactly, then lock the project
# with uv. No network access is needed beyond what uv needs to find Python 3.14.
# Usage: bash python/description-test.sh
set -euo pipefail

die() { echo "error: $*" >&2; exit 1; }

use_uv_copier=1
if command -v copier >/dev/null 2>&1; then
  case "$(copier --version 2>/dev/null | awk '{print $NF}')" in 9.*) use_uv_copier=0 ;; esac
fi
command -v uv >/dev/null 2>&1 || die "missing uv"
run_copier() {
  if [[ $use_uv_copier -eq 1 ]]; then
    uv tool run --from 'copier>=9,<10' copier "$@"
  else
    copier "$@"
  fi
}

repo_root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
trap 'exit 130' INT TERM
cd -- "$tmp"

# shellcheck disable=SC1003  # the trailing backslash case is intentional
descriptions=(
  'Simple ASCII description.'
  'Say "hello" to the world'
  "It's an apostrophe"
  'C:\path\to\thing'
  'ends with a backslash \'
  'தமிழ் திட்டம்'
  'Hello 🚀'
  "Don't \"quote\" C:\\dir தமிழ் 🚀 \\\" end"
)

i=0
for desc in "${descriptions[@]}"; do
  i=$((i + 1))
  name="desc-$i"
  run_copier copy --defaults --quiet --vcs-ref=HEAD \
    -d "project_slug=$name" -d security_email=security@example.org \
    -d "description=$desc" "$repo_root" "$name" >/dev/null 2>&1 ||
    die "generation failed for description: $desc"
  EXPECTED="$desc" uv run --no-project python -I -c '
import os, sys, tomllib
with open(sys.argv[1], "rb") as f:
    got = tomllib.load(f)["project"]["description"]
want = os.environ["EXPECTED"]
if got != want:
    sys.exit(f"description mismatch: got {got!r}, want {want!r}")
' "$name/pyproject.toml" || die "TOML description check failed for: $desc"
  (cd -- "$name" && uv lock --quiet) || die "uv rejected pyproject.toml for: $desc"
  echo "ok: $desc"
done

# Control characters and blank values must be rejected before anything is written.
for bad in ' ' $'line one\nline two' $'tab\there'; do
  if run_copier copy --defaults --quiet --vcs-ref=HEAD -d project_slug=bad-desc \
    -d security_email=security@example.org -d "description=$bad" "$repo_root" bad-desc >/dev/null 2>&1; then
    die "invalid description was accepted: $bad"
  fi
  [[ ! -e bad-desc ]] || die "invalid description left output behind"
done
echo "description test passed: ${#descriptions[@]} valid, 3 invalid"
