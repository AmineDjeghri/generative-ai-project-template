# Quality: git hooks, lint and format.

# Install the git hooks (checks on commit, commit message format)
[group('quality')]
pre-commit-install:
    @echo "{{ CYAN }}=========> Installing pre-commit...{{ NC }}"
    uv run --no-sync prek install --hook-type pre-commit --hook-type commit-msg
    @echo "{{ GREEN }}pre-commit-install complete{{ NC }}"

# Used by install-dev: install the git hooks in a real checkout only (not in CI or Docker)
[private]
_pre-commit-install-auto:
    uv run --no-sync python -m scripts.tasks pre-commit-install-auto

# Warn when the Git hooks are not installed (non-fatal; skipped in CI)
[group('quality')]
pre-commit-status:
    uv run --no-sync python -m scripts.tasks pre-commit-status

# Run pre-commit checks, optionally with extra options such as --files a b (install hooks separately, once)
[group('quality')]
[unix]
[positional-arguments]
pre-commit *args='--all-files':
    @echo "{{ CYAN }}=========> pre-commit...{{ NC }}"
    @uv run --no-sync prek run "$@"
    @echo "{{ GREEN }}pre-commit complete{{ NC }}"

[group('quality')]
[windows]
[script('powershell.exe', '-NoLogo', '-NoProfile', '-File')]
[extension('.ps1')]
[positional-arguments]
pre-commit *args='--all-files':
    $ErrorActionPreference = 'Stop'
    [Console]::Error.WriteLine("{{ CYAN }}=========> pre-commit...{{ NC }}")
    & uv run --no-sync prek run @args
    if ($LASTEXITCODE -eq 0) { [Console]::Error.WriteLine("{{ GREEN }}pre-commit complete{{ NC }}") }
    exit $LASTEXITCODE

# Lint code with Ruff
[group('quality')]
lint:
    @echo "{{ CYAN }}Linting code...{{ NC }}"
    uv run --no-sync ruff check .
    @echo "{{ GREEN }}lint complete{{ NC }}"

# Format code with Ruff
[group('quality')]
[unix]
[positional-arguments]
format *args:
    @uv run --no-sync python -m scripts.tasks format "$@"

[group('quality')]
[windows]
[script('powershell.exe', '-NoLogo', '-NoProfile', '-File')]
[extension('.ps1')]
[positional-arguments]
format *args:
    $ErrorActionPreference = 'Stop'
    & uv run --no-sync python -m scripts.tasks format @args
    exit $LASTEXITCODE
