# Project Templates

Reusable, opinionated project templates powered by [Copier](https://copier.readthedocs.io/),
with integrated testing, CI, dependency management and security best practices.

## Purpose

Starting a project well means wiring up the same things every time: linting, type
checking, tests, CI with pinned actions, dependency updates and a security policy.
These templates provide that baseline and let generated projects pull in later
improvements with `copier update`.

## Available templates

| Template | Directory | Description |
| --- | --- | --- |
| Python | [`python/`](python/README.md) | Python 3.14 command-line application with uv, Ruff, strict mypy, pytest and GitHub Actions |

Running Copier against the repository root generates the Python template. A
template selector will be added only when a second template exists.

## Prerequisites

- Git
- [Copier](https://copier.readthedocs.io/en/stable/#installation) 9.x (`>=9,<10`)
- [uv](https://docs.astral.sh/uv/) to work with generated Python projects

Install Copier with `uv tool install 'copier>=9,<10'` or `pipx install 'copier>=9,<10'`.
Without an installation you can prefix any command below with
`uvx --from 'copier>=9,<10'`.

## Quick start

```sh
copier copy gh:codespider/project-templates my-new-project
```

Copier asks for a project name (lowercase words joined by single hyphens) and a
public security contact email, then writes the project and a `.copier-answers.yml`.
Initialise Git, commit and continue with the [Python template guide](python/README.md).

### Pin a version

Once a release tag exists, generate from it so the project records a fixed version:

```sh
copier copy --vcs-ref=v0.1.0 gh:codespider/project-templates my-new-project
```

Without `--vcs-ref`, Copier uses the latest release tag, or the default branch
head when no tag exists. No release has been published yet, so the examples use
`v0.1.0` as a placeholder for the first one.

### From a local checkout

```sh
git clone https://github.com/codespider/project-templates
copier copy ./project-templates my-new-project
```

A plain `copier copy ./project-templates` still selects the **latest tag**, so it
ignores commits and edits made since that release. To render your checkout as it is
on disk, including uncommitted and untracked files, pass `--vcs-ref=HEAD`:

```sh
copier copy --vcs-ref=HEAD ./project-templates my-new-project
```

### Optional bootstrap script

`python/bootstrap.sh` generates a project from your checkout (working tree, as with
`--vcs-ref=HEAD`) and then runs
`git init`, `uv sync`, Ruff, mypy, pytest and `uv build`, so the result is
verified on the spot:

```sh
bash python/bootstrap.sh ~/code/radar-worker --defaults -d security_email=security@example.org
```

Extra options are passed to `copier copy`. The script refuses existing destinations.

## Updating a generated project

Copier records the template source and version in `.copier-answers.yml`. Keep that
file in Git. To adopt newer template versions, work on a clean branch:

```sh
cd my-new-project
git switch -c update-template
copier update
```

Copier replays your recorded answers, re-renders the template at the newest tag and
merges the difference into your files. If you edited a file that the template also
changed, you may get conflict markers (or `.rej` files with `--conflict rej`); resolve
them, review the diff, run the project's checks and commit. Use
`copier update --vcs-ref=v0.2.0` to move to a specific version. Only tagged versions
are offered, so projects generated from an untagged commit cannot update cleanly.

## Testing the templates

All scripts use an installed Copier 9.x, or fall back to `uv tool run`, and work
from any directory. They only touch a temporary directory.

```sh
bash python/smoke.sh                # generate from the working tree, then lint, type-check, test, build
bash python/smoke.sh my-lib         # same, with a hyphenated name
bash python/update-test.sh          # v0.1.0 -> v0.1.1 `copier update`, and --vcs-ref=HEAD with an older tag present
bash python/description-test.sh     # `description` renders as valid TOML (quotes, backslashes, Tamil, emoji)
bash python/jbcontextignore-test.sh # generated `.jbcontextignore` exists and excludes sensitive paths only
bash python/secrets-test.sh         # `just secrets` catches untracked, ignored and historical leaks (network, needs just)
```

`secrets-test.sh` downloads gitleaks and needs [just](https://just.systems/); the other
scripts need network access only for uv, Copier and package downloads. All of
them render the working tree (`--vcs-ref=HEAD`), so they test your uncommitted
changes rather than the latest tag.

The same scripts run in [`.github/workflows/ci.yml`](.github/workflows/ci.yml).

[just](https://just.systems/) is optional. `just --list` shows shortcuts that call the
same scripts for one template directory (default `python`; pick another with
`just --set template <dir> <recipe>`): `just lint` (`bash -n` and ShellCheck),
`just run <script>` (for example `just run smoke` or `just run secrets-test`) and
`just check` (lint, `smoke.sh` and every `*-test.sh` except `secrets-test`).

## Contributing

Open an issue before large changes. Keep a template self-contained: generated
projects must not depend on this repository at runtime. Run the scripts above
before opening a pull request, and keep `.DS_Store`, caches and virtual
environments out of commits (see `.gitignore`). `python/community/` holds
sample community-health files; they are not part of generated projects and may
move to a shared `.github` repository later.

## License

The templates in this repository are released under the [MIT License](LICENSE).
That licence covers the template source only. Generated projects are yours: the
templates do not add a licence file, so choose one that suits your project.
