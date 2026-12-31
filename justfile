# Maintenance commands for these templates. Run `just` to list them.
# Needs: bash, ShellCheck, git, uv (or Copier 9.x), just. Tests that download
# tools (secrets) also need network access.

set shell := ["bash", "-euo", "pipefail", "-c"]

# Recipes act on one template directory (default: python). Pick another with
# `just --set template <dir> <recipe>`; it must have the same script layout.
template := "python"

default:
    @just --list

# Template directories (those with a copier.yml)
templates:
    @for f in */copier.yml; do dirname "$f"; done

# Syntax-check and ShellCheck the maintenance and generated scripts
lint:
    scripts=({{ template }}/*.sh); \
    [[ -d {{ template }}/template/scripts ]] && scripts+=({{ template }}/template/scripts/*); \
    for s in "${scripts[@]}"; do bash -n "$s"; done; \
    shellcheck "${scripts[@]}"

# Generate a project and run its standard recipes: just test-smoke [demo|hyphenated-demo]
test-smoke project='demo':
    bash {{ template }}/smoke.sh {{ project }}

# Copier update compatibility, including the older-tag regression
test-update:
    bash {{ template }}/update-test.sh

# Description escaping (TOML, Unicode, quotes)
test-description:
    bash {{ template }}/description-test.sh

# Generated .jbcontextignore exists and excludes sensitive paths only
test-jbcontextignore:
    bash {{ template }}/jbcontextignore-test.sh

# Synthetic secret detection in a generated project (downloads gitleaks)
test-secrets:
    bash {{ template }}/secrets-test.sh

# Lint, both smoke projects, the update test and the description test (needs PyPI, no tool downloads)
check: lint (test-smoke 'demo') (test-smoke 'hyphenated-demo') test-update test-description test-jbcontextignore

# Everything CI runs (needs network)
ci-checks: check test-secrets
