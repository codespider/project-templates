# Maintenance commands for these templates. Run `just` to list them.
# Needs: bash, ShellCheck, git, uv (or Copier 9.x), just. Tests that download
# tools (secrets) also need network access.

default:
    @just --list

# Syntax-check and ShellCheck the maintenance and generated scripts
lint:
    for script in python/*.sh python/template/scripts/setup-python-worktree; do bash -n "$script"; done
    shellcheck python/*.sh python/template/scripts/setup-python-worktree

# Generate a project and run its standard recipes: just test-smoke [demo|hyphenated-demo]
test-smoke project='demo':
    bash python/smoke.sh {{project}}

# Copier update compatibility, including the older-tag regression
test-update:
    bash python/update-test.sh

# Description escaping (TOML, Unicode, quotes)
test-description:
    bash python/description-test.sh

# Generated .jbcontextignore exists and excludes sensitive paths only
test-jbcontextignore:
    bash python/jbcontextignore-test.sh

# Synthetic secret detection in a generated project (downloads gitleaks)
test-secrets:
    bash python/secrets-test.sh

# Lint, both smoke projects, the update test and the description test (needs PyPI, no tool downloads)
check: lint (test-smoke 'demo') (test-smoke 'hyphenated-demo') test-update test-description test-jbcontextignore

# Everything CI runs (needs network)
ci-checks: check test-secrets
