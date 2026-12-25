#!/usr/bin/env bash
# Generate a Python project from this repository's working tree, then initialise
# Git, install dependencies, run every check and build the package.
# Usage: bash python/bootstrap.sh path/to/radar-worker [extra copier options]
set -euo pipefail

die() { echo "error: $*" >&2; exit 1; }

# Prefer an installed Copier 9.x; otherwise run a compatible one through uv.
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
run_copier() {
  if [[ $use_uv_copier -eq 1 ]]; then
    uv tool run --from 'copier>=9,<10' copier "$@"
  else
    copier "$@"
  fi
}

if [[ $# -lt 1 ]]; then
  echo "Usage: bash $0 path/to/project-name [extra copier options]" >&2
  exit 2
fi
dest="$1"
shift
name="$(basename -- "$dest")"
if [[ ! "$name" =~ ^[a-z][a-z0-9]*(-[a-z0-9]+)*$ || ${#name} -gt 80 ]]; then
  echo "Project name '$name' must be lowercase words joined by single hyphens, starting with a letter." >&2
  exit 2
fi
if [[ -e "$dest" || -L "$dest" ]]; then
  die "refusing to overwrite existing $dest"
fi
for tool in uv git; do command -v "$tool" >/dev/null 2>&1 || die "missing $tool"; done

# python/ lives one level below the repository root, which holds copier.yml.
repo_root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"

# --vcs-ref=HEAD renders the working tree, including uncommitted changes. Without it
# Copier would use the latest release tag. A later --vcs-ref in "$@" overrides this.
run_copier copy --vcs-ref=HEAD --data "project_slug=$name" "$@" "$repo_root" "$dest"
cd -- "$dest"
git init -q -b main
uv sync
uv sync --locked
uv run --locked ruff check .
uv run --locked ruff format --check .
uv run --locked mypy src tests
uv run --locked pytest -q
uv build
echo "Ready in $dest. Review SECURITY.md, then commit everything including uv.lock and .copier-answers.yml."
