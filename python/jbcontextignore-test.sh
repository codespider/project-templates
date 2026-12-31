#!/usr/bin/env bash
# Regression test for the generated .jbcontextignore: it must exist, be non-empty,
# contain the expected exclusion patterns, match sensitive paths and leave normal
# project files alone. Matching uses Git's ignore rules as an approximation of
# Air Context. This does NOT validate Air Context's actual matcher; jbcontext is
# neither needed nor invoked.
# Usage: bash python/jbcontextignore-test.sh
set -euo pipefail

die() { echo "error: $*" >&2; exit 1; }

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

repo_root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
trap 'exit 130' INT TERM
cd -- "$tmp"

run_copier copy --defaults --quiet --vcs-ref=HEAD \
  -d project_slug=ignore-demo -d security_email=security@example.org \
  "$repo_root" ignore-demo >/dev/null 2>&1
cd -- ignore-demo

f=.jbcontextignore
[[ -f "$f" ]] || die "$f was not generated"
[[ -s "$f" ]] || die "$f is empty (an empty file disables indexing)"

patterns="$(grep -vE '^[[:space:]]*(#|$)' "$f" || true)"
[[ -n "$patterns" ]] || die "$f has no active patterns"
if grep -qxE '[*/]+|!.*' <<<"$patterns"; then die "$f has a catch-all or negated pattern"; fi

for p in .env '.env.*' '*.env' .envrc credentials secrets '*.pem' '*.key' 'id_rsa*' \
  .netrc .pypirc .aws/ .ssh/ '**/.docker/config.json' '*.tfstate' '*.tfvars' .terraform/ \
  '*.sqlite3' '*.log' logs/ '*.hprof' .venv/ venv/ .direnv/; do
  grep -qxF -- "$p" "$f" || die "expected pattern missing: $p"
done
echo "ok: file present with expected patterns"

# Use a scratch repository so the project's own .gitignore does not interfere.
scratch="$tmp/scratch"
mkdir "$scratch"
git -C "$scratch" init -q
cp "$f" "$scratch/.gitignore"
matches() { git -C "$scratch" check-ignore -q --no-index -- "$1"; }

for sensitive in .env .env.example .env.sample .envrc config/prod.env credentials.json \
  secrets/key.txt server.pem id_rsa .netrc .aws/credentials terraform.tfstate prod.tfvars \
  data.sqlite3 app.log logs/x.txt .venv/bin/python; do
  matches "$sensitive" || die "sensitive path is not excluded: $sensitive"
done
echo "ok: sensitive paths are excluded"

while IFS= read -r -d '' path; do
  path="${path#./}"
  if matches "$path"; then die "normal project file is excluded: $path"; fi
done < <(find . -path ./.git -prune -o -type f ! -name .jbcontextignore ! -name .env.example \
  ! -name .envrc.example -print0)
echo "ok: normal project files are not excluded"

echo "jbcontextignore test passed"
