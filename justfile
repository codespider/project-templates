# Optional shortcuts for working on this repository. Each recipe only calls the
# scripts that CI runs, so `just` is not required: see "Testing the templates"
# in README.md for the plain commands.
#
# Recipes act on one template directory (default: python). Choose another with
# `just --set template <dir> <recipe>`; the directory must have its own test scripts.
set shell := ["bash", "-euo", "pipefail", "-c"]

template := "python"

default:
    @just --list

# Template directories (those with a copier.yml).
templates:
    @for f in */copier.yml; do dirname "$f"; done

# Syntax check and ShellCheck of the template's scripts, as in the CI "Shell scripts" job.
lint:
    scripts=({{ template }}/*.sh); \
    [[ -d {{ template }}/template/scripts ]] && scripts+=({{ template }}/template/scripts/*); \
    for s in "${scripts[@]}"; do bash -n "$s"; done; \
    shellcheck "${scripts[@]}"

# Run one script of the template, by name without ".sh": `just run smoke`, `just run secrets-test`.
run name *args:
    bash "{{ template }}/{{ name }}.sh" {{ args }}

# Run smoke.sh and every *-test.sh of the template except secrets-test (needs network).
check: lint
    for s in {{ template }}/smoke.sh {{ template }}/*-test.sh; do \
      [[ "$s" == *secrets-test.sh ]] && continue; \
      echo "== $s"; bash "$s"; \
    done
