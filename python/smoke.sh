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

for f in .github/workflows/ci.yml .github/dependabot.yml \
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
[[ ! -e .github/workflows/python-checks.yml ]] || die "the local python-checks.yml should no longer be generated"
for expr in 'github.event.pull_request.number || github.run_id' "github.event_name == 'pull_request'" 'toJSON(needs)'; do
  grep -qF -- "$expr" .github/workflows/ci.yml || die "GitHub expression missing or altered: $expr"
done
# Every shared-CI reference must be an immutable 40-character SHA with a version comment.
pin='[0-9a-f]{40}'
refs="$(grep -E '^[[:space:]-]*uses:' .github/workflows/ci.yml)"
[[ -n "$refs" ]] || die "ci.yml has no uses: references"
while IFS= read -r line; do
  [[ "$line" =~ uses:[[:space:]]+codespider/\.github/\.github/(workflows|actions)/[a-z-]+(\.yml)?@${pin}[[:space:]]+#[[:space:]]v[0-9]+\.[0-9]+\.[0-9]+$ ]] \
    || die "unpinned or malformed shared CI reference: $line"
done <<< "$refs"

command -v just >/dev/null 2>&1 || die "just is required to test the generated justfile"

# The standard recipe vocabulary must exist (shared CI and the README rely on it).
recipes="$(just --summary)"
for r in sync lock lock-check audit lint format-check format typecheck test check build secrets sast zizmor security ci-checks clean hooks; do
  [[ " $recipes " == *" $r "* ]] || die "generated justfile lacks the standard recipe: $r"
done

# A fresh project has no uv.lock: `just sync` must refuse to create or change it,
# and `just lock` creates it.
if just sync >/dev/null 2>&1; then die "just sync must not succeed without a lock file"; fi
just lock
git add -A
git ls-files --error-unmatch uv.lock >/dev/null 2>&1 || die "uv.lock is ignored or missing"
just lock-check
just sync
just check
just build
uv run --locked "$name"
# The recipes must not modify tracked files.
git diff --quiet || die "standard recipes modified tracked files: $(git diff --name-only)"
# Repeating them is safe.
just sync
just lint
just format-check
# Failures propagate: a stale lock fails lock-check and sync.
cp pyproject.toml "$tmp/pyproject.bak"
sed -i.bak 's/^dependencies = \[\]/dependencies = ["tomli>=2"]/' pyproject.toml
if grep -q 'tomli>=2' pyproject.toml; then
  if just lock-check >/dev/null 2>&1; then die "just lock-check passed with a stale lock file"; fi
  if just sync >/dev/null 2>&1; then die "just sync passed with a stale lock file"; fi
fi
cp "$tmp/pyproject.bak" pyproject.toml
rm -f pyproject.toml.bak
# A failing lint fails check and stops before the tests.
printf 'import os\n' > src/"$module"/_lint_probe.py
if just check >/dev/null 2>&1; then die "just check passed with a lint violation"; fi
rm src/"$module"/_lint_probe.py
just check
echo "smoke test passed for $name"
