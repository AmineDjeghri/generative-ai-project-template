# Build: wheels and sdists.

# Build and verify a wheel and sdist for every package
[group('build')]
[unix]
[positional-arguments]
build-package *args:
    @uv run --no-sync python -m scripts.tasks build-package "$@"

[group('build')]
[windows]
[script('powershell.exe', '-NoLogo', '-NoProfile', '-File')]
[extension('.ps1')]
[positional-arguments]
build-package *args:
    $ErrorActionPreference = 'Stop'
    & uv run --no-sync python -m scripts.tasks build-package @args
    exit $LASTEXITCODE
