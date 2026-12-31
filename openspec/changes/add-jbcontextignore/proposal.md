## Why

JetBrains Air Context (`jbcontext`) indexes repository contents for semantic search. Generated projects hold local secrets such as `.env`, keys and state files, and nothing stops them from being indexed. A default `.jbcontextignore` keeps them out of the index as defense in depth beside `.gitignore` and Gitleaks.

## What Changes

- Add `python/template/.jbcontextignore`, generated unconditionally at the root of every new Python project, with the supplied exclusion patterns (env files, credentials, keys, auth config, cloud and Terraform state, local databases, logs, local virtualenvs).
- Document the file in `python/README.md` (generated-project tree and a short section): what it protects, relation to `.gitignore`, the commit requirement, rebuilding existing indexes, that it is not access control, and the local inference/storage recommendation.
- Add `python/jbcontextignore-test.sh`, a regression test that generates a project and checks the file's presence and contents. Run it in CI and list it in the root README.
- Add `.jbcontextignore` to the generated-file presence check in `python/smoke.sh`.
- No new Copier question, no `jbcontext` dependency, no changes to `.gitignore`, `.gitleaks.toml` or other controls.

## Capabilities

### New Capabilities
- `jbcontext-ignore`: generated projects ship a non-empty `.jbcontextignore` that excludes sensitive file patterns from Air Context indexing, without excluding ordinary project files.

### Modified Capabilities

(none)

## Impact

- `python/template/.jbcontextignore` (new), `python/README.md`, root `README.md`, `python/smoke.sh`, `python/jbcontextignore-test.sh` (new), `.github/workflows/ci.yml`.
- Existing generated projects get the file on `copier update`. Their existing indexes must be rebuilt (documented).
- Out of scope: `.gitignore`, Gitleaks and other security controls; `.worktreeinclude`; non-Python templates.
