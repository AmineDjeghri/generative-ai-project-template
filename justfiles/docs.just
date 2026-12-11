# Docs: build, serve and deploy the documentation.

# Serve documentation locally (requires install-dev or install-tools)
[group('docs')]
deploy-doc-local:
    @echo "{{ CYAN }}Deploying documentation locally...{{ NC }}"
    uv run --no-sync properdocs serve
    @echo "{{ GREEN }}deploy-doc-local complete{{ NC }}"

# Build and deploy documentation to GitHub Pages
[group('docs')]
deploy-doc-gh:
    @echo "{{ CYAN }}Deploying documentation in github actions..{{ NC }}"
    uv run --no-sync properdocs gh-deploy --strict
    @echo "{{ GREEN }}deploy-doc-gh complete{{ NC }}"

# Build strict documentation without starting a server
[group('docs')]
[unix]
[positional-arguments]
docs-build *args:
    @uv run --no-sync python -m scripts.tasks docs-build "$@"

[group('docs')]
[windows]
[script('powershell.exe', '-NoLogo', '-NoProfile', '-File')]
[extension('.ps1')]
[positional-arguments]
docs-build *args:
    $ErrorActionPreference = 'Stop'
    & uv run --no-sync python -m scripts.tasks docs-build @args
    exit $LASTEXITCODE
