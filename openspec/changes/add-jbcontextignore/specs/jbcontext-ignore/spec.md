## ADDED Requirements

### Requirement: Generated projects include a JetBrains Air Context ignore file
Every project generated from the Python template SHALL contain a non-empty `.jbcontextignore` at its root, regardless of the answers given, and generation SHALL NOT ask an additional question for it.

#### Scenario: Default generation
- **WHEN** a project is generated with the template's defaults
- **THEN** `.jbcontextignore` exists at the project root and is not empty

#### Scenario: Hidden file is not dropped
- **WHEN** a project is generated from the working tree
- **THEN** Copier's exclusions do not omit `.jbcontextignore`

### Requirement: Sensitive file patterns are excluded
The `.jbcontextignore` file SHALL contain active (non-comment) patterns that cover environment and runtime configuration (including `.env.*`, so `.env.example` and `.env.sample` are excluded too), credentials and secrets, private keys and certificates, authentication configuration, cloud and infrastructure credentials, Terraform/OpenTofu state and variables, local databases and backups, logs and diagnostic dumps, and local Python environments.

#### Scenario: Expected patterns present
- **WHEN** the generated `.jbcontextignore` is read
- **THEN** it contains each pattern listed in the change's design, including `.env`, `.env.*`, `*.pem`, `*.tfstate`, `.aws/` and `.venv/`

### Requirement: Ordinary project files are not excluded
The patterns SHALL NOT match the generated Python sources, tests, documentation or project configuration files.

#### Scenario: Normal files stay indexable
- **WHEN** the generated project's tracked files are checked against the patterns
- **THEN** none of `src/`, `tests/`, `docs/`, `pyproject.toml`, `README.md`, `justfile` or `.github/` files match

### Requirement: Existing controls and independence are preserved
Adding the file SHALL NOT change `.gitignore`, `.gitleaks.toml` or other security configuration, and generation, CI and the generated project SHALL NOT require `jbcontext` to be installed or authenticated.

#### Scenario: No jbcontext needed
- **WHEN** the regression test and smoke test run in CI
- **THEN** they pass without `jbcontext` installed

### Requirement: Usage and limits are documented
The template documentation SHALL explain what the file protects against, that Air Context also honours committed `.gitignore` rules and the file is deliberate defense in depth, that the file must be committed to apply to indexed Git revisions, that existing indexes must be rebuilt with `jbcontext remove-index` then `jbcontext index`, that ignore rules are not access control and do not stop coding agents reading files directly, and that local inference and storage are recommended for sensitive repositories subject to organizational policy.

#### Scenario: Documentation covers all points
- **WHEN** `python/README.md` is read
- **THEN** each of the points above is stated
