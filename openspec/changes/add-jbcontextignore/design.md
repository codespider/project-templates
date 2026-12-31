# Design

## Context

The template lives in `python/template/`; the root `copier.yml` points at it and `python/copier.yml` sets `_exclude` (editor/cache entries only, so a hidden `.jbcontextignore` is copied like `.gitignore` and `.gitleaks.toml`). Tests are standalone bash scripts in `python/` (`smoke.sh`, `description-test.sh`, `secrets-test.sh`) that render the working tree with `--vcs-ref=HEAD` and run as CI steps. See proposal.md for motivation.

## Goals / Non-Goals

**Goals:**
- Ship the file as a plain static template file (no `.jinja`), so no rendering or Copier config changes.
- Regression-test it in the repository's existing style, without `jbcontext`.

**Non-Goals:**
- Emulating `jbcontext` matching exactly; no new questions; no edits to `.gitignore`/Gitleaks.

## Decisions

- **Static file, content exactly as requested.** Patterns in the request are used verbatim, grouped under the given comments. Alternative (Jinja-templated) rejected: nothing varies per project.
- **`.env.*` also excludes `.env.example`/`.env.sample`.** The request asks for conservative exclusions including those; the template's `.gitignore` deliberately un-ignores `.env.example`, but `.jbcontextignore` has no negation, so they are excluded from the index. Accepted: placeholder files are low value for semantic search.
- **New script `python/jbcontextignore-test.sh`** rather than growing `smoke.sh`. It generates a project, then asserts: file exists and non-empty; has at least one non-comment line; contains each expected pattern (fixed-string line match); no pattern line is a bare `*`/`/`/`**`; and, using `git check-ignore`-style matching against a throwaway repo (copy the patterns to a temp `.gitignore`), that representative files (`.env`, `.env.example`, `key.pem`, `terraform.tfstate`, `.venv/x`) match while generated tracked files (`src/**`, `tests/**`, `docs/**`, `pyproject.toml`, `README.md`, `justfile`, `.github/**`, `AGENTS.md`) do not. Gitignore semantics are what Air Context documents, so this approximates it with no extra tooling.
- **`smoke.sh`** only gains `.jbcontextignore` in its existing presence list. CI gets one new step for the new script, matching `description-test.sh`.
- **Docs** go in `python/README.md` (tree entry plus a "Air Context" subsection); the root README only lists the new test script.

## Risks / Trade-offs

- [Pattern `secrets`/`credentials` could match a legitimate package directory] → bare names without a trailing slash also match directories; accepted as conservative, and documented patterns can be edited per project.
- [`*.log`, `*.db` hide fixtures or logs the user wants searchable] → deliberate; users may edit the file.
- [Gitignore-based test differs from jbcontext's matcher] → only simple gitignore patterns are used; documented in the README and the test header as not validating Air Context's actual matcher.
- [Existing projects get the file only via `copier update`, and old indexes still hold secrets] → README documents `jbcontext remove-index` and `jbcontext index`.
