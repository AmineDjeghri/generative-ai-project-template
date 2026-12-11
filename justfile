set shell := ["bash", "-cu"]
set windows-shell := ["powershell.exe", "-NoLogo", "-Command"]
set dotenv-load

# ============================================================================
# Variables
# ============================================================================

# Colors (just built-in constants; they work on every shell, including PowerShell)
NC := NORMAL

# Packages built and released (override with the PACKAGE_PROJECTS environment variable)
export PACKAGE_PROJECTS := env('PACKAGE_PROJECTS', 'backend frontend')

# Extra flags for `uv sync` in the install recipes, e.g. UV_SYNC_FLAGS="--locked --no-editable"
UV_SYNC_FLAGS := env('UV_SYNC_FLAGS', '')

export INTEGRATION_PATHS := "tests/integration"

# Ollama (override in .env or the environment)
OLLAMA_MODEL_NAME := env('OLLAMA_MODEL_NAME', 'qwen3.5:0.8b')
OLLAMA_EMBEDDING_MODEL_NAME := env('OLLAMA_EMBEDDING_MODEL_NAME', 'all-minilm:l6-v2')

# ============================================================================
# Help
# ============================================================================

# List the available recipes (default recipe)
[group('help')]
default:
    @just --list

alias help := default

# Show the available recipes, then report completion
[group('help')]
all: default
    @echo "{{ GREEN }}all complete{{ NC }}"

# ============================================================================
# Install
# ============================================================================

# Install uv
[group('setup')]
[unix]
install-uv:
    #!/usr/bin/env bash
    set -euo pipefail
    echo "{{ CYAN }}=========> installing uv {{ NC }}"
    if command -v uv >/dev/null 2>&1; then
        echo "{{ GREEN }}uv exists at $(command -v uv) {{ NC }}"
        uv --version
    else
        echo "{{ YELLOW }}Installing uv{{ NC }}"
        curl -LsSf https://astral.sh/uv/install.sh | env UV_INSTALL_DIR="$HOME/.local/bin" sh
    fi
    echo "{{ GREEN }}install-uv complete{{ NC }}"

# Install uv
[group('setup')]
[windows]
install-uv:
    $ErrorActionPreference = 'Stop'; $uv = Get-Command uv -ErrorAction SilentlyContinue; if ($uv) { Write-Host 'uv exists at' $uv.Source -ForegroundColor Green; uv --version } else { Write-Host 'Installing uv' -ForegroundColor Yellow; irm https://astral.sh/uv/install.ps1 | iex }

# Explicitly update an existing uv installation
[group('setup')]
update-uv:
    uv self update

# Install quality and docs tools without application or Torch dependencies
[group('setup')]
install-tools:
    uv sync --only-group dev --only-group docs {{ UV_SYNC_FLAGS }}

# Install release tools without application or Torch dependencies
[group('setup')]
install-release:
    uv sync --only-group dev {{ UV_SYNC_FLAGS }}

# Install application, dev and docs dependencies (no PyTorch)
[group('setup')]
install-dev:
    @echo "{{ CYAN }}=========> install-dev...{{ NC }}"
    @echo "{{ YELLOW }}=========> Installing dependencies (dev & docs groups included)...{{ NC }}"
    uv sync --all-packages --all-groups {{ UV_SYNC_FLAGS }}
    @echo "{{ GREEN }}Dependencies installed.{{ NC }}"
    @just _pre-commit-install-auto

# Install dev dependencies plus optional CPU PyTorch
[group('setup')]
install-dev-cpu:
    uv sync --all-packages --all-groups --extra cpu {{ UV_SYNC_FLAGS }}
    @just _pre-commit-install-auto

# Install dev dependencies plus optional CUDA PyTorch
[group('setup')]
install-dev-cuda:
    @echo "{{ CYAN }}=========> install-dev-cuda...{{ NC }}"
    @echo "{{ YELLOW }}=========> Installing dependencies (dev & docs groups included)...{{ NC }}"
    uv sync --all-packages --all-groups --extra cuda {{ UV_SYNC_FLAGS }}
    @echo "{{ GREEN }}Dependencies installed.{{ NC }}"
    @just _pre-commit-install-auto

# Install prod dependencies only
[group('setup')]
install-prod:
    @echo "{{ CYAN }}=========> Installing dependencies (PROD)...{{ NC }}"
    uv sync --all-packages
    @echo "{{ GREEN }}Dependencies installed.{{ NC }}"

# Install prod dependencies only (CUDA)
[group('setup')]
install-prod-cuda:
    @echo "{{ CYAN }}=========> Installing dependencies (PROD, CUDA)...{{ NC }}"
    uv sync --all-packages --extra cuda
    @echo "{{ GREEN }}Dependencies installed.{{ NC }}"

# Install frontend dependencies
[group('setup')]
[working-directory('frontend')]
install-frontend:
    @echo "{{ CYAN }}=========> Installing frontend dependencies...{{ NC }}"
    uv sync {{ UV_SYNC_FLAGS }}
    @echo "{{ GREEN }}Dependencies installed.{{ NC }}"

# Install backend dependencies (no PyTorch)
[group('setup')]
[working-directory('backend')]
install-backend:
    @echo "{{ CYAN }}=========> Installing backend dependencies...{{ NC }}"
    uv sync {{ UV_SYNC_FLAGS }}
    @echo "{{ GREEN }}Dependencies installed.{{ NC }}"

# Install backend dependencies (CUDA)
[group('setup')]
[working-directory('backend')]
install-backend-cuda:
    @echo "{{ CYAN }}=========> Installing backend dependencies (CUDA)...{{ NC }}"
    uv sync --extra cuda
    @echo "{{ GREEN }}Dependencies installed.{{ NC }}"

# ============================================================================
# Quality (pre-commit, lint, format)
# ============================================================================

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
    @uv run --no-sync prek run "$@"

[group('quality')]
[windows]
[script('powershell.exe', '-NoLogo', '-NoProfile', '-File')]
[extension('.ps1')]
[positional-arguments]
pre-commit *args='--all-files':
    $ErrorActionPreference = 'Stop'
    & uv run --no-sync prek run @args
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

# Run static checks, comprehensive software validation and strict docs
[group('test')]
[unix]
[positional-arguments]
check *args:
    @uv run --no-sync python -m scripts.tasks check "$@"

[group('test')]
[windows]
[script('powershell.exe', '-NoLogo', '-NoProfile', '-File')]
[extension('.ps1')]
[positional-arguments]
check *args:
    $ErrorActionPreference = 'Stop'
    & uv run --no-sync python -m scripts.tasks check @args
    exit $LASTEXITCODE

# ============================================================================
# Run
# ============================================================================

# Run the frontend (NiceGUI)
[group('run')]
run-frontend:
    @echo "{{ CYAN }}Running frontend...{{ NC }}"
    uv run --no-sync --project frontend frontend/src/genai_template_frontend/main.py

# Run the backend (FastAPI)
[group('run')]
run-backend:
    @echo "{{ CYAN }}Running backend...{{ NC }}"
    uv run --no-sync --project backend backend/src/genai_template_backend/app.py

# Run frontend and backend together
[group('run')]
run-frontend-backend:
    #!/usr/bin/env bash
    set -uo pipefail
    echo "{{ CYAN }}=========> run-frontend-backend...{{ NC }}"
    pids=()
    trap 'kill "${pids[@]}" 2>/dev/null || true' INT TERM
    just run-frontend & pids+=($!)
    just run-backend & pids+=($!)
    status=0
    for pid in "${pids[@]}"; do wait "$pid" || status=$?; done
    exit "$status"

# Check configuration, then run backend and frontend
[group('run')]
run:
    uv run --no-sync python scripts/check_config.py local
    @just run-frontend-backend

# Download missing local models, then run Ollama and the application
[group('run')]
run-with-ollama:
    #!/usr/bin/env bash
    set -e
    uv run --no-sync python scripts/check_config.py local-ollama --model "{{ OLLAMA_MODEL_NAME }}" --embedding-model "{{ OLLAMA_EMBEDDING_MODEL_NAME }}"
    pid=
    trap 'if [ -n "$pid" ]; then kill "$pid" 2>/dev/null || true; wait "$pid" 2>/dev/null || true; fi' EXIT
    trap 'exit 130' INT; trap 'exit 143' TERM
    if ! ollama list >/dev/null 2>&1; then
        ollama serve & pid=$!
    fi
    for attempt in $(seq 1 30); do
        if ollama list >/dev/null 2>&1; then break; fi
        [ "$attempt" -lt 30 ] || { echo "Ollama did not become ready."; exit 1; }
        sleep 1
    done
    just download-ollama-models
    just run-frontend-backend

# ============================================================================
# Ollama
# ============================================================================

# Install Ollama (macOS/Linux)
[group('ollama')]
install-ollama:
    #!/usr/bin/env bash
    set -euo pipefail
    echo "{{ CYAN }}=========> Installing ollama first...{{ NC }}"
    if [ "$(uname)" = "Darwin" ]; then
        echo "Detected macOS. Installing Ollama with Homebrew..."
        brew install --cask ollama
    elif [ "$(uname)" = "Linux" ]; then
        echo "Detected Linux. Installing Ollama with curl..."
        if command -v ollama >/dev/null 2>&1; then
            echo "{{ GREEN }}Ollama is already installed.{{ NC }}"
        else
            curl -fsSL https://ollama.com/install.sh | sh
        fi
    else
        echo "{{ RED }}Unsupported OS. Please install Ollama manually.{{ NC }}"
        exit 1
    fi

# Download missing Ollama models (LLM and embedding)
[group('ollama')]
download-ollama-models:
    #!/usr/bin/env bash
    set -euo pipefail
    echo "{{ CYAN }}Downloading local models :...{{ NC }}"
    echo "{{ YELLOW }}Downloading LLM model : {{ OLLAMA_MODEL_NAME }}...{{ NC }}"
    echo "{{ YELLOW }}Downloading Embedding model :  {{ OLLAMA_EMBEDDING_MODEL_NAME }} ...{{ NC }}"
    command -v ollama >/dev/null 2>&1 || { echo "Run just install-ollama first."; exit 1; }
    log=$(mktemp)
    pid=
    if ! ollama list >/dev/null 2>&1; then nohup ollama serve > "$log" 2>&1 & pid=$!; fi
    cleanup() { if [ -n "$pid" ]; then kill "$pid" >/dev/null 2>&1 || true; wait "$pid" 2>/dev/null || true; fi; rm -f "$log"; }
    trap cleanup EXIT
    echo "Waiting for Ollama to be ready..."
    for i in $(seq 1 30); do
        if curl -sf http://127.0.0.1:11434/api/tags >/dev/null; then
            break
        fi
        sleep 2
        if [ "$i" -eq 30 ]; then
            echo "{{ RED }}Ollama did not become ready in time{{ NC }}"
            cat "$log" || true
            exit 1
        fi
    done
    ollama show "{{ OLLAMA_EMBEDDING_MODEL_NAME }}" >/dev/null 2>&1 || ollama pull "{{ OLLAMA_EMBEDDING_MODEL_NAME }}"
    ollama show "{{ OLLAMA_MODEL_NAME }}" >/dev/null 2>&1 || ollama pull "{{ OLLAMA_MODEL_NAME }}"

# Start Ollama server
[group('ollama')]
run-ollama: install-ollama
    @echo "{{ CYAN }}Running ollama...{{ NC }}"
    ollama serve

# Run Ollama chat with default model
[group('ollama')]
chat-ollama: install-ollama
    @echo "{{ CYAN }}Running ollama...{{ NC }}"
    ollama run {{ OLLAMA_MODEL_NAME }}

# ============================================================================
# Tests
# ============================================================================

# Run self-contained unit and UI component tests without live services
[group('test')]
[unix]
[positional-arguments]
test-local *args:
    @uv run --no-sync python -m scripts.tasks test-local "$@"

[group('test')]
[windows]
[script('powershell.exe', '-NoLogo', '-NoProfile', '-File')]
[extension('.ps1')]
[positional-arguments]
test-local *args:
    $ErrorActionPreference = 'Stop'
    & uv run --no-sync python -m scripts.tasks test-local @args
    exit $LASTEXITCODE

# Run every software suite: self-contained tests, then parallel real-service integration
[group('test')]
[unix]
[positional-arguments]
test-all *args:
    @uv run --no-sync python -m scripts.tasks test-all "$@"

[group('test')]
[windows]
[script('powershell.exe', '-NoLogo', '-NoProfile', '-File')]
[extension('.ps1')]
[positional-arguments]
test-all *args:
    $ErrorActionPreference = 'Stop'
    & uv run --no-sync python -m scripts.tasks test-all @args
    exit $LASTEXITCODE

# Run settings and isolated logic tests (N=4 workers)
[group('test')]
[unix]
[positional-arguments]
test-unit *args:
    @uv run --no-sync python -m scripts.tasks test-unit "$@"

[group('test')]
[windows]
[script('powershell.exe', '-NoLogo', '-NoProfile', '-File')]
[extension('.ps1')]
[positional-arguments]
test-unit *args:
    $ErrorActionPreference = 'Stop'
    & uv run --no-sync python -m scripts.tasks test-unit @args
    exit $LASTEXITCODE

# Run NiceGUI component/page simulations without a browser or real backend
[group('test')]
[unix]
[positional-arguments]
test-component *args:
    @uv run --no-sync python -m scripts.tasks test-component "$@"

[group('test')]
[windows]
[script('powershell.exe', '-NoLogo', '-NoProfile', '-File')]
[extension('.ps1')]
[positional-arguments]
test-component *args:
    $ErrorActionPreference = 'Stop'
    & uv run --no-sync python -m scripts.tasks test-component @args
    exit $LASTEXITCODE

# Collect real LLM/Ollama/API integration tests without endpoint probes
[group('integration')]
[unix]
[positional-arguments]
test-integration-check *args:
    @uv run --no-sync python -m scripts.tasks test-integration-check "$@"

[group('integration')]
[windows]
[script('powershell.exe', '-NoLogo', '-NoProfile', '-File')]
[extension('.ps1')]
[positional-arguments]
test-integration-check *args:
    $ErrorActionPreference = 'Stop'
    & uv run --no-sync python -m scripts.tasks test-integration-check @args
    exit $LASTEXITCODE

# Run real LLM/Ollama/API tests in parallel (N=4); requires live services and models
[group('integration')]
[unix]
[positional-arguments]
test-integration *args:
    @uv run --no-sync python -m scripts.tasks test-integration "$@"

[group('integration')]
[windows]
[script('powershell.exe', '-NoLogo', '-NoProfile', '-File')]
[extension('.ps1')]
[positional-arguments]
test-integration *args:
    $ErrorActionPreference = 'Stop'
    & uv run --no-sync python -m scripts.tasks test-integration @args
    exit $LASTEXITCODE

# Run real inference client tests in parallel (N=4) against INFERENCE_*
[group('integration')]
[unix]
[positional-arguments]
test-integration-llm *args:
    @uv run --no-sync python -m scripts.tasks test-integration-llm "$@"

[group('integration')]
[windows]
[script('powershell.exe', '-NoLogo', '-NoProfile', '-File')]
[extension('.ps1')]
[positional-arguments]
test-integration-llm *args:
    $ErrorActionPreference = 'Stop'
    & uv run --no-sync python -m scripts.tasks test-integration-llm @args
    exit $LASTEXITCODE

# Run Ollama tests in parallel (N=4); requires a running server and installed model
[group('integration')]
[unix]
[positional-arguments]
test-integration-ollama *args:
    @uv run --no-sync python -m scripts.tasks test-integration-ollama "$@"

[group('integration')]
[windows]
[script('powershell.exe', '-NoLogo', '-NoProfile', '-File')]
[extension('.ps1')]
[positional-arguments]
test-integration-ollama *args:
    $ErrorActionPreference = 'Stop'
    & uv run --no-sync python -m scripts.tasks test-integration-ollama @args
    exit $LASTEXITCODE

# Warm the installed model with one bounded chat request to localhost:11434
[group('smoke')]
test-smoke-ollama:
    #!/usr/bin/env bash
    set -euo pipefail
    curl --fail-with-body --show-error --silent --max-time 180 -X POST http://localhost:11434/api/chat -H 'Content-Type: application/json' -d '{"model": "{{ OLLAMA_MODEL_NAME }}", "messages": [{"role": "user", "content": "Reply with only hello."}], "stream": false, "think": false, "options": {"num_predict": 16}}'

# Run the CUDA hardware check explicitly (requires a CUDA device)
[group('smoke')]
[unix]
[positional-arguments]
test-hardware-cuda *args:
    @uv run --no-sync python -m pytest tests/hardware/test_cuda.py -m hardware "$@"

[group('smoke')]
[windows]
[script('powershell.exe', '-NoLogo', '-NoProfile', '-File')]
[extension('.ps1')]
[positional-arguments]
test-hardware-cuda *args:
    $ErrorActionPreference = 'Stop'
    & uv run --no-sync python -m pytest tests/hardware/test_cuda.py -m hardware @args
    exit $LASTEXITCODE

# ============================================================================
# Clean
# ============================================================================

# Removes all unused cache entries
[group('clean')]
prune-uv:
    @echo "{{ CYAN }}=========> Prune uv cache...{{ NC }}"
    uv cache prune
    @echo "{{ GREEN }}prune-uv complete{{ NC }}"

# Removes all cache entries from the cache directory
[group('clean')]
clean-uv-cache:
    @echo "{{ CYAN }}=========> Cleaning uv cache...{{ NC }}"
    uv cache clean
    @echo "{{ GREEN }}clean-uv-cache complete{{ NC }}"

# Clean up cache and temp files
[group('clean')]
clean: clean-uv-cache
    #!/usr/bin/env bash
    set -euo pipefail
    echo "{{ CYAN }}Cleaning up...{{ NC }}"
    rm -rf .pytest_cache .ruff_cache __pycache__
    find . -type d -name "__pycache__" -exec rm -rf {} +
    echo "{{ GREEN }}clean complete{{ NC }}"

# ============================================================================
# CI (local GitHub Actions via act)
# ============================================================================

# Install GitHub Actions act for local testing
[group('ci')]
install-act:
    @echo "{{ CYAN }}=========> Installing github actions act to test locally{{ NC }}"
    curl --proto '=https' --tlsv1.2 -sSf https://raw.githubusercontent.com/nektos/act/master/install.sh | bash
    @echo "{{ YELLOW }}Github act version is :{{ NC }}"
    ./bin/act --version
    @echo "{{ GREEN }}install-act complete{{ NC }}"

# Run Github Actions locally
[group('ci')]
act: install-act
    @echo "{{ CYAN }}Running Github Actions locally...{{ NC }}"
    ./bin/act --env-file .env
    @echo "{{ GREEN }}act complete{{ NC }}"

# Clear GitHub local caches
[group('ci')]
clear_ci_cache:
    #!/usr/bin/env bash
    set -euo pipefail
    echo "{{ CYAN }}Clearing CI cache...{{ NC }}"
    echo "{{ YELLOW }}Clearing Github ACT local cache...{{ NC }}"
    rm -rf ~/.cache/act ~/.cache/actcache
    echo "{{ GREEN }}clear_ci_cache complete{{ NC }}"

alias clear-ci-cache := clear_ci_cache

# ============================================================================
# Build & docs
# ============================================================================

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

# ============================================================================
# Docker (GPU inference runs in Ollama; the Python applications use the same images)
# ============================================================================

# Build and run the application stack
[group('docker')]
docker-compose:
    uv run --no-sync python scripts/check_config.py docker
    docker compose up --build

# Build and run with NVIDIA GPU access for Ollama
[group('docker')]
docker-compose-cuda:
    uv run --no-sync python scripts/check_config.py docker --cuda
    docker compose -f docker-compose.yml -f docker-compose-cuda.yml up --build

# Build and run the application stack
[group('docker')]
docker-compose-rebuild: docker-compose

# Build and run the GPU application stack
[group('docker')]
docker-compose-cuda-rebuild: docker-compose-cuda

# ============================================================================
# Release (local releases and .github/workflows/release.yml use the same guarded recipes;
# semantic-release builds and validates packages before publishing a version)
# ============================================================================

# Report whether a release can run: branch, tree, origin sync, lock, tag, GitHub release
[group('release')]
release-status:
    uv run --no-sync python scripts/release_status.py

# Build, version, CHANGELOG, commit, tag, push and GitHub release (main/dev, clean, in sync)
[group('release')]
release-version:
    bash scripts/release.sh version

# Attach every package's wheel and sdist to the current GitHub release
[group('release')]
release-assets:
    bash scripts/release.sh assets

# Build and publish a new release, or finish uploading the release at HEAD
[group('release')]
release:
    bash scripts/release.sh all
