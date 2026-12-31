# Tasks

## 1. Template file and regression test

- [x] 1.1 Add `python/template/.jbcontextignore` with the exact requested patterns; verify a generated project (`copier copy --defaults --vcs-ref=HEAD`) contains it, non-empty, at its root
- [x] 1.2 Add `python/jbcontextignore-test.sh` (presence, non-empty, expected patterns, no catch-all pattern, representative sensitive vs. normal-file matching via a temporary Git repo); verify `bash python/jbcontextignore-test.sh` passes, and fails if the file is deleted or emptied
- [x] 1.3 Add `.jbcontextignore` to the presence list in `python/smoke.sh`; verify `bash python/smoke.sh` still passes
- [x] 1.4 Add a CI step for the new script next to `description-test.sh` in `.github/workflows/ci.yml`; verify the workflow YAML is valid and no step needs `jbcontext`

## 2. Documentation

- [x] 2.1 Update `python/README.md`: add `.jbcontextignore` to the generated tree and an Air Context section covering protection scope, `.gitignore` defense in depth, commit requirement, index rebuild commands, not-access-control caveat, and local inference/storage recommendation; verify each point is present
- [x] 2.2 List `python/jbcontextignore-test.sh` in the root `README.md` test section; verify the command is documented and runs as written

## 3. Integration

- [x] 3.1 Run the existing scripts (`smoke.sh`, `description-test.sh`) and confirm `.gitignore`, `.gitleaks.toml` and other generated files are unchanged versus `main`
