#!/usr/bin/env bash
# Generate a throwaway project from this repository's working tree and run every
# check. Nothing is written outside a temporary directory, which is removed on exit.
# Usage: bash python/smoke.sh [project-name]   (default: radar-worker)
set -euo pipefail

die() { echo "error: $*" >&2; exit 1; }

use_uv_copier=1
if command -v copier >/dev/null 2>&1; then
  installed="$(copier --version 2>/dev/null | awk '{print $NF}')"
  case "$installed" in
    9.*) use_uv_copier=0 ;;
    *) echo "note: copier '$installed' is unsupported (need >=9,<10); using uv instead." >&2 ;;
  esac
fi
if [[ $use_uv_copier -eq 1 ]]; then
  command -v uv >/dev/null 2>&1 ||
    die "Copier 9.x not found and uv is missing. Install one: 'pipx install \"copier>=9,<10\"' or https://docs.astral.sh/uv/"
fi
for tool in uv git; do command -v "$tool" >/dev/null 2>&1 || die "missing $tool"; done

name="${1:-radar-worker}"
email="security@example.org"
module="$(printf '%s' "$name" | tr '-' '_')_app"
repo_root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"

tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
trap 'exit 130' INT TERM
# The space in the path is deliberate: it exercises quoting end to end.
work="$tmp/path with spaces"
mkdir "$work"
cd -- "$work"

# --vcs-ref=HEAD renders the working tree, including uncommitted and untracked
# files. Without it Copier uses the latest release tag, which would silently test
# an older template than the one on disk.
if [[ $use_uv_copier -eq 1 ]]; then
  uv tool run --from 'copier>=9,<10' copier copy --defaults --quiet --vcs-ref=HEAD \
    -d "project_slug=$name" -d "security_email=$email" -d "description=A \"quoted\" demo." "$repo_root" "$name"
else
  copier copy --defaults --quiet --vcs-ref=HEAD \
    -d "project_slug=$name" -d "security_email=$email" -d "description=A \"quoted\" demo." "$repo_root" "$name"
fi
cd -- "$name"
git init -q -b main

for f in .github/workflows/ci.yml .github/workflows/python-checks.yml .github/dependabot.yml \
  .gitignore .gitleaks.toml .jbcontextignore justfile .pre-commit-config.yaml .worktreeinclude scripts/setup-python-worktree .env.example .envrc.example .editorconfig .python-version .copier-answers.yml pyproject.toml README.md \
  SECURITY.md AGENTS.md CLAUDE.md docs/adr/README.md "src/$module/__init__.py" tests/test_smoke.py; do
  [[ -s "$f" ]] || die "expected generated file is missing or empty: $f"
done
[[ -x scripts/setup-python-worktree ]] || die "scripts/setup-python-worktree is not executable"
grep -q "$email" SECURITY.md || die "SECURITY.md lacks the supplied contact"

unwanted="$(find . -path ./.git -prune -o \( -name .DS_Store -o -name __pycache__ -o -name '*.py[co]' \
  -o -name .venv -o -name '.*_cache' -o -name copier.yml -o -name '*.jinja' \) -print)"
[[ -z "$unwanted" ]] || die "unwanted files in generated project: $unwanted"

# Jinja statements must never survive; {{ }} is allowed only in workflows,
# where GitHub expressions use the same delimiters.
leftovers="$(grep -rIl --exclude-dir=.git -e '{%' -e '{#' . || true)"
[[ -z "$leftovers" ]] || die "unrendered Jinja found in: $leftovers"
leftovers="$(grep -rIl --exclude-dir=.git --exclude-dir=workflows -e '{{' . || true)"
[[ -z "$leftovers" ]] || die "unrendered Jinja found in: $leftovers"
grep -q 'github.event_name' .github/workflows/ci.yml || die "GitHub expressions were altered"

uv sync
uv sync --locked
git add -A
git ls-files --error-unmatch uv.lock >/dev/null 2>&1 || die "uv.lock is ignored or missing"
uv run --locked "$name"
uv run --locked ruff check .
uv run --locked ruff format --check .
uv run --locked mypy src tests
uv run --locked pytest -q
uv build
echo "smoke test passed for $name"
