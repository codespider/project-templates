#!/usr/bin/env bash
# Verify that a generated project can follow template changes with `copier update`.
# Uses only a temporary Git repository and local tags; the real repository is
# never modified and no global Git configuration is touched.
# Usage: bash python/update-test.sh
set -euo pipefail

die() { echo "error: $*" >&2; exit 1; }

use_uv_copier=1
if command -v copier >/dev/null 2>&1; then
  case "$(copier --version 2>/dev/null | awk '{print $NF}')" in 9.*) use_uv_copier=0 ;; esac
fi
if [[ $use_uv_copier -eq 1 ]]; then
  command -v uv >/dev/null 2>&1 || die "Copier 9.x not found and uv is missing"
fi
command -v git >/dev/null 2>&1 || die "missing git"
copier() {
  if [[ $use_uv_copier -eq 1 ]]; then
    uv tool run --from 'copier>=9,<10' copier "$@"
  else
    command copier "$@"
  fi
}
# Identity is passed per command so no Git configuration is written anywhere.
tgit() { git -c user.name=Test -c user.email=test@example.org -c commit.gpgsign=false -c tag.gpgsign=false "$@"; }

repo_root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
trap 'exit 130' INT TERM

# 1-3. Copy the working tree (without .git) into a temporary repository and tag it.
tsrc="$tmp/template src"
mkdir "$tsrc"
(cd "$repo_root" && tar --exclude=.git --exclude=.DS_Store -cf - copier.yml python) | (cd "$tsrc" && tar -xf -)
cd -- "$tsrc"
# Stand-in for the local reusable workflow that earlier releases generated and
# this release removes (replaced by pinned shared workflows).
mkdir -p python/template/.github/workflows
printf 'name: Python checks\non:\n  workflow_call:\n' > python/template/.github/workflows/python-checks.yml
git init -q -b main
git add -A
tgit commit -q -m "template v0.1.0"
tgit tag v0.1.0

# Regression: with an older release tag present, --vcs-ref=HEAD must render the
# current (uncommitted and untracked) template files, while a plain `copier copy`
# uses the tag and ignores them. Development tests rely on the former.
cd -- "$tmp"
adr="python/template/docs/adr"
echo "Dev marker." >> "$tsrc/$adr/README.md"
echo "untracked" > "$tsrc/$adr/untracked-dev.md"
copier copy --defaults --quiet --vcs-ref=HEAD \
  -d project_slug=dev-demo -d security_email=security@example.org "$tsrc" dev-head
grep -q 'Dev marker.' dev-head/docs/adr/README.md || die "--vcs-ref=HEAD ignored a working-tree edit"
[[ -f dev-head/docs/adr/untracked-dev.md ]] || die "--vcs-ref=HEAD ignored an untracked file"
copier copy --defaults --quiet \
  -d project_slug=dev-demo -d security_email=security@example.org "$tsrc" dev-tag
if grep -q 'Dev marker.' dev-tag/docs/adr/README.md; then die "default copy unexpectedly used the working tree"; fi
git -C "$tsrc" checkout -q -- "$adr/README.md"
rm "$tsrc/$adr/untracked-dev.md"

# 4-5. Generate from the tagged Git source and inspect the answers file.
cd -- "$tmp"
copier copy --defaults --quiet --vcs-ref=v0.1.0 \
  -d project_slug=update-demo -d security_email=security@example.org "$tsrc" proj
answers="proj/.copier-answers.yml"
grep -q '^_commit: v0.1.0$' "$answers" || die "answers file lacks _commit: v0.1.0"
# Long values are folded across lines, so flatten before matching.
flat="$(tr '\n' ' ' < "$answers")"
[[ "$flat" =~ _src_path:.*template[[:space:]]+src ]] || die "answers file lacks the template source"

# 6-7. Commit the project and add an unrelated user customisation.
cd -- proj
git init -q -b main
git add -A
tgit commit -q -m "initial project"
echo "user content" > custom.txt
printf '\nUser-added paragraph.\n' >> README.md
tgit add -A
tgit commit -q -m "user customisation"

# 8-9. Change the template and release v0.1.1 locally.
cd -- "$tsrc"
echo "Template update marker." >> python/template/docs/adr/README.md
rm python/template/.github/workflows/python-checks.yml
git add -A
tgit commit -q -m "template v0.1.1"
tgit tag v0.1.1

# 10-13. Update and verify.
cd -- "$tmp/proj"
[[ -f .github/workflows/python-checks.yml ]] || die "old release did not generate python-checks.yml"
copier update --defaults --quiet
[[ ! -e .github/workflows/python-checks.yml ]] || die "removed python-checks.yml survived the update"
grep -q 'Template update marker.' docs/adr/README.md || die "template change was not propagated"
grep -q 'user content' custom.txt || die "user file was lost"
grep -q 'User-added paragraph.' README.md || die "user edit was lost"
grep -q '^_commit: v0.1.1$' .copier-answers.yml || die "answers file not updated to v0.1.1"
grep -q 'security@example.org' SECURITY.md || die "answers were not reused"
echo "update test passed: v0.1.0 -> v0.1.1, and working-tree rendering with an older tag present"
