# Python template

A Python 3.14 command-line application with [uv](https://docs.astral.sh/uv/),
Ruff, strict mypy, pytest and GitHub Actions. Generate it from the repository root;
see the [root README](../README.md) for installing Copier, pinning versions and
updating generated projects.

```sh
copier copy gh:codespider/project-templates my-new-project
```

## Questions

| Question | Purpose |
| --- | --- |
| `project_slug` | Repository and distribution name, for example `radar-worker`. |
| `description` | One-line summary for `pyproject.toml` and the README. Defaults to a generic sentence. |
| `security_email` | Public contact written into `SECURITY.md`. Use a monitored mailbox. |

`project_slug` is validated: lowercase ASCII letters, digits and single hyphens,
starting with a letter, at most 80 characters. `Radar_Worker`, `radar--worker`,
`radar-worker-` and `1radar` are rejected before anything is written.
`description` must be one line of printable text (at most 200 characters). Quotes,
backslashes and Unicode such as Tamil or emoji are written to `pyproject.toml` as a
valid TOML string.
`security_email` must look like a single address with no spaces or angle brackets.
Both answers are stored in `.copier-answers.yml`.

## Generated project

```text
my-new-project/
├── .copier-answers.yml        template source, version and answers (keep in Git)
├── .editorconfig
├── .github/
│   ├── dependabot.yml
│   └── workflows/
│       └── ci.yml             triggers, concurrency, shared checks, "CI result"
├── .env.example               placeholder for local settings (copy to .env)
├── .envrc.example             optional direnv setup (copy to .envrc)
├── .gitleaks.toml             gitleaks rules and root-level exclusions
├── .gitignore                 ignores .env, .envrc and .tools/, not uv.lock
├── .jbcontextignore           keeps sensitive files out of JetBrains Air Context indexes
├── .pre-commit-config.yaml    pre-push hooks: gitleaks, semgrep, zizmor
├── .python-version            3.14
├── .worktreeinclude           ignored files for Claude Code worktrees (opt-in)
├── AGENTS.md
├── CLAUDE.md                  imports AGENTS.md
├── README.md
├── SECURITY.md
├── docs/adr/README.md
├── justfile                   shortcuts: check, audit, security, hooks, ...
├── pyproject.toml
├── scripts/setup-python-worktree
├── src/<package>/__init__.py
└── tests/test_smoke.py
```

`uv.lock` is created by the first `uv sync`. Commit it.

### Package naming

The import package is the project name with hyphens turned into underscores and an
`_app` suffix: `radar-worker` becomes `radar_worker_app`, while the distribution
and console command stay `radar-worker`.

The suffix guarantees a valid identifier that cannot shadow a standard-library or
popular module (names such as `test`, `queue`, `types` or `copier` are legal
project names). The cost is slightly awkward imports (`my-lib` becomes
`my_lib_app`). Recommendation: keep it for `v0.1.0` since renaming is a breaking
change for generated projects, and consider dropping the suffix, or making the
package name a separate question, in a later minor version.

## Tooling

- **uv** manages Python, dependencies (`uv sync`, `uv run`) and builds (`uv build`
  with the `uv_build` backend, producing a wheel and an sdist).
- **Ruff** lints (`E4 E7 E9 F I UP B`) and formats: `uv run ruff check .`,
  `uv run ruff format --check .`.
- **mypy** runs in strict mode over `src` and `tests`.
- **pytest** runs `tests/`, which includes a test of the console entry point.
  `pytest-cov` is installed: `uv run pytest --cov`.
- **just** is the standard interface and CI runs its recipes (`lock-check`, `audit`, `sync`,
  `check`, `build`): `just sync`, `just lock`, `just lint`, `just format-check`, `just format`,
  `just typecheck`, `just test`, `just check` (those four checks), `just build`, `just audit`
  (`uv audit`), `just ci-checks` (the applicable CI checks, reproduced locally), `just secrets` (gitleaks with a verified download: `gitleaks git` for history and `gitleaks dir` for
  the working tree, including untracked and ignored files such as `.env`). `.gitleaks.toml` skips only
  root-level `.venv/`, `.tools/`, `dist/`, `build/` and the tool caches, `just sast`
  (semgrep), `just zizmor`, `just security` (all of them) and `just hooks`. The
  justfile sets `UV_CONFIG_FILE=/dev/null` so a personal `exclude-newer` setting
  cannot leak into `uv.lock`.
- **direnv** (optional): copy `.envrc.example` to `.envrc` (`layout uv`) and
  `.env.example` to `.env`; both real files are ignored by Git.
- **Worktrees:** `scripts/setup-python-worktree <path>` runs `uv sync --locked` in a
  new worktree with a clean virtualenv environment. `.worktreeinclude` lists Git-ignored
  files that Claude Code copies into new worktrees. The entries `.env`, `.env.local`
  and `.envrc` are commented out because they may hold secrets; remove the leading
  `#` from the ones you want copied.

Run `uv run <project-name>` to try the entry point.

## JetBrains Air Context

`.jbcontextignore` is generated in every project. It lists patterns (env files,
credentials, private keys, cloud and Terraform state, local databases, logs, local
virtualenvs) that [Air Context](https://www.jetbrains.com/help/air/context-indexing.html#exclude-files-from-indexing)
(`jbcontext`) should not index, so secrets do not end up in a search index or in
prompts built from it. `.env.*` also covers `.env.example` and `.env.sample`, which stay tracked in Git
but are intentionally not indexed. Broad patterns such as `secrets` and `credentials`
are also deliberate. Edit the file if you want something indexed.

- Air Context also respects committed `.gitignore` rules. This file is intentional
  defense in depth, not a replacement.
- Commit the file. Pattern-based exclusions apply to indexed Git revisions only
  when it is committed.
- If an index was built before the file was committed and may contain sensitive
  files, remove and rebuild it:

  ```sh
  jbcontext remove-index
  jbcontext index
  ```

- Ignore rules are not access control. They do not stop coding agents from reading
  files directly.
- For sensitive repositories, prefer local inference and storage, subject to your
  organisation's policy.

The template does not need `jbcontext`; the file is inert without it.

## GitHub Actions and Dependabot

The checks are not copied into the project. `ci.yml` calls reusable workflows
and one composite action from the public
[`codespider/.github`](https://github.com/codespider/.github) repository, each
pinned to a full commit SHA with a version comment
(`uses: codespider/.github/.github/workflows/secrets.yml@<sha> # v0.1.0`).
Nothing else is needed to run them: no token, no dev-utils, no Copier.

- `ci.yml` runs on pushes to `main` and on pull requests with read-only
  `contents` permission. Its concurrency group cancels superseded pull-request
  runs but never runs on `main`.
- `python-checks.yml` (shared) installs pinned uv and just and runs the project's `just lock-check`,
  `just audit`, `just sync`, `just check` and `just build`, failing clearly if a recipe is missing
  (the contract is documented in the `codespider/.github` README). What those recipes do is defined
  in the project's own `justfile`.
- `secrets.yml` (shared): gitleaks (pinned release, checksum verified, full
  history, using the project's `.gitleaks.toml`). `sast.yml` (shared): semgrep,
  which downloads its rules at run time. `zizmor.yml` (shared): offline audit of
  the project's workflows.
- The aggregate job **CI result** stays in the project. It uses the shared
  `ci-result` action and succeeds only when every job in `needs` succeeded and
  `required-jobs` matches `needs` exactly. Require this one check in branch
  protection.
- `dependabot.yml` groups weekly minor and patch updates for uv and GitHub
  Actions (majors get separate pull requests), applies a seven-day cooldown, and
  puts all `codespider/.github` references into a single `shared-ci` pull
  request per release.

### Customising the checks

Edit `ci.yml` like any workflow. To add a project-specific job, add it under
`jobs:` and append its job ID to both `needs:` and `required-jobs:` of `result`
(the action fails if the two lists differ). To drop a shared job (for example
`sast`), remove it from the same three places. Local commands (`just check`,
`just security`, the pre-push hooks) do not depend on hosted CI.

### Upgrading the shared CI version

In a generated project, Dependabot opens one grouped pull request per release
that rewrites every `codespider/.github` SHA and version comment; CI validates
it and you merge it. By hand: replace each SHA and comment in `ci.yml` with the
release's values (see the release page of `codespider/.github`).

This repository's own Dependabot configuration also lists
`/python/template/.github/workflows` (Dependabot reads a non-root directory
non-recursively and only plain `.yml` files), so the SHA and version comment
embedded in the template are proposed as one grouped pull request per shared
release. Review it, run the smoke and update tests, merge, and release a new
template tag; projects pick it up with `copier update`. Dependabot reads its
configuration from the default branch, and tracks `codespider/.github` only once
that repository has semver tags. This nested-directory behaviour has been
verified from Dependabot's source and documentation, not yet in a hosted run:
if the first run does not open the nested PR, update the five references in
`python/template/.github/workflows/ci.yml` by hand (they share one SHA).

### Migrating a project generated by an earlier release

Earlier releases generated a local `.github/workflows/python-checks.yml` and a
`ci.yml` with inline jobs. `copier update` removes the old `python-checks.yml`
when you have not edited it, and rewrites `ci.yml`. If you customised either
file, Copier leaves conflict markers (or a `.rej` file): keep your own jobs, take
the new shared references, and make sure `needs` and `required-jobs` still list
the same job IDs. Review the diff before committing. The required check name
`CI result` does not change.

## Security policy

`SECURITY.md` asks reporters to email the `security_email` answer privately. To
change it later, edit the file and the answer in `.copier-answers.yml`, or re-run
`copier update`. If you prefer an organisation-wide policy, delete the local file.

## Working with agents and decisions

- `AGENTS.md` holds short instructions for coding agents (use uv, run checks, keep
  secrets out). `CLAUDE.md` simply imports it so both tools read one source.
- `docs/adr/` is the place for architecture decision records: numbered Markdown
  files covering context, options, decision and consequences.
- OpenSpec is optional and not preconfigured. Run `openspec init` in the project if
  you want it; the template does not choose AI integrations.

## Recommended first commit

```sh
cd my-new-project
git init -b main
uv sync                  # creates uv.lock (first time only)
just check
git add -A && git commit -m "Initial commit"
```

Then review `SECURITY.md`, choose a licence (none is added), push, confirm the first
CI run and require **CI result**. Repository creation and settings stay manual.

## Maintainer files

- `copier.yml` holds the questions, validators and `_exclude` list. It extends
  Copier's default exclusions, so editor, cache and build artefacts never reach
  a generated project, even from a dirty local checkout. The repository-root
  `copier.yml` includes it and points Copier at `template/`.
- `bootstrap.sh`, `smoke.sh`, `update-test.sh`, `description-test.sh`,
  `jbcontextignore-test.sh` and `secrets-test.sh` are described in the root README. All render the working tree.
  `jbcontextignore-test.sh` checks the patterns with Git's ignore matching, which is an
  approximation: it does not validate Air Context's actual matcher.
- `community/` contains sample `CONTRIBUTING.md` and pull request template
  files. They are not copied into generated projects and may move to an
  organisation-level `.github` repository.
