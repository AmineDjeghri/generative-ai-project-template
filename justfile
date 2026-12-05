set shell := ["bash", "-cu"]
set windows-shell := ["powershell.exe", "-NoLogo", "-Command"]
set dotenv-load

# ============================================================================
# Variables
# ============================================================================

# Colors (just built-in constants; they work on every shell, including PowerShell)
NC := NORMAL

# Packages built and released (override with the PACKAGE_PROJECTS environment variable)
PACKAGE_PROJECTS := env('PACKAGE_PROJECTS', 'backend frontend')

# Extra flags for `uv sync` in the install recipes, e.g. UV_SYNC_FLAGS="--locked --no-editable"
UV_SYNC_FLAGS := env('UV_SYNC_FLAGS', '')

INTEGRATION_PATHS := "tests/integration"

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
    uv run prek install --hook-type pre-commit --hook-type commit-msg
    @echo "{{ GREEN }}pre-commit-install complete{{ NC }}"

# Used by install-dev: install the git hooks in a real checkout only (not in CI or Docker)
[private]
_pre-commit-install-auto:
    #!/usr/bin/env bash
    set -euo pipefail
    if [ -z "${CI:-}" ] && git rev-parse --git-dir >/dev/null 2>&1; then
        just pre-commit-install || echo "{{ YELLOW }}Git hooks not installed (see the error above); fix it, then run: just pre-commit-install{{ NC }}"
    fi

# Warn when the Git hooks are not installed (non-fatal; skipped in CI)
[group('quality')]
pre-commit-status:
    #!/usr/bin/env bash
    set -euo pipefail
    if [ -z "${CI:-}" ] && git rev-parse --git-dir >/dev/null 2>&1; then
        hooks=$(git rev-parse --git-path hooks)
        if [ -f "$hooks/pre-commit" ] && [ -f "$hooks/commit-msg" ]; then
            echo "{{ GREEN }}Git hooks installed.{{ NC }}"
        else
            echo "{{ YELLOW }}WARNING: Git hooks are not installed, so commits and commit messages go unchecked. Run: just pre-commit-install{{ NC }}"
        fi
    fi

# Run pre-commit checks, optionally with extra options such as --files a b (install hooks separately, once)
[group('quality')]
[positional-arguments]
pre-commit *args='--all-files':
    @echo "{{ CYAN }}=========> Running pre-commit...{{ NC }}"
    uv run prek run "$@"
    @echo "{{ GREEN }}pre-commit complete{{ NC }}"

# Lint code with Ruff
[group('quality')]
lint:
    @echo "{{ CYAN }}Linting code...{{ NC }}"
    uv run ruff check .
    @echo "{{ GREEN }}lint complete{{ NC }}"

# Format code with Ruff
[group('quality')]
format:
    @echo "{{ CYAN }}Formatting code...{{ NC }}"
    uv run ruff format .
    @echo "{{ GREEN }}format complete{{ NC }}"

# Run static checks, comprehensive software validation and strict docs
[group('test')]
check:
    @just pre-commit-status
    @just pre-commit
    @just test-all
    @just docs-build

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
test-local: test-unit test-component

# Run every software suite: self-contained tests, then parallel real-service integration
[group('test')]
test-all: test-local test-integration

# Run settings and isolated logic tests (N=4 workers)
[group('test')]
[positional-arguments]
test-unit workers='4' *args:
    uv run pytest tests/unit/backend tests/unit/tooling -m 'not integration' --numprocesses="$1" "${@:2}"

# Run NiceGUI component/page simulations without a browser or real backend
[group('test')]
[positional-arguments]
test-component workers='4' *args:
    uv run pytest tests/unit/frontend --numprocesses="$1" "${@:2}"

# Collect real LLM/Ollama/API integration tests without endpoint probes
[group('integration')]
[positional-arguments]
test-integration-check *args:
    uv run pytest {{ INTEGRATION_PATHS }} -m integration --collect-only -q "$@"

# Run real LLM/Ollama/API tests in parallel (N=4); requires live services and models
[group('integration')]
[positional-arguments]
test-integration workers='4' *args:
    uv run python -m pytest -p scripts.integration_results --junitxml=reports/integration.xml -ra {{ INTEGRATION_PATHS }} -m integration --numprocesses="$1" "${@:2}"

# Run real inference client tests in parallel (N=4) against INFERENCE_*
[group('integration')]
[positional-arguments]
test-integration-llm workers='4' *args:
    uv run python -m pytest -p scripts.integration_results --junitxml=reports/integration.xml -ra tests/integration/test_llm.py -m integration --numprocesses="$1" "${@:2}"

# Run Ollama tests in parallel (N=4); requires a running server and installed model
[group('integration')]
[positional-arguments]
test-integration-ollama workers='4' *args:
    uv run python -m pytest -p scripts.integration_results --junitxml=reports/integration.xml -ra tests/integration/test_ollama.py -m integration --numprocesses="$1" "${@:2}"

# Warm the installed model with one bounded chat request to localhost:11434
[group('smoke')]
test-smoke-ollama:
    #!/usr/bin/env bash
    set -euo pipefail
    curl --fail-with-body --show-error --silent --max-time 180 -X POST http://localhost:11434/api/chat -H 'Content-Type: application/json' -d '{"model": "{{ OLLAMA_MODEL_NAME }}", "messages": [{"role": "user", "content": "Reply with only hello."}], "stream": false, "think": false, "options": {"num_predict": 16}}'

# Run the CUDA hardware check explicitly (requires a CUDA device)
[group('smoke')]
[positional-arguments]
test-hardware-cuda *args:
    uv run pytest tests/hardware/test_cuda.py -m hardware "$@"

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
build-package:
    #!/usr/bin/env bash
    set -euo pipefail
    echo "{{ CYAN }}Building Python packages...{{ NC }}"
    mkdir -p dist
    rm -f dist/*.whl dist/*.tar.gz
    for project in {{ PACKAGE_PROJECTS }}; do uv build --out-dir dist "$project"; done
    uv run --no-sync python scripts/release_artifacts.py files {{ PACKAGE_PROJECTS }}
    echo "{{ GREEN }}build-package complete{{ NC }}"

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
docs-build:
    #!/usr/bin/env bash
    set -euo pipefail
    uv run --no-sync properdocs build -f properdocs.yml --strict --site-dir "$(mktemp -d)"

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
    #!/usr/bin/env bash
    set -eo pipefail
    branch=$(git rev-parse --abbrev-ref HEAD)
    case "$branch" in main|dev) ;; *) echo "Release from main or dev only (on $branch)" >&2; exit 1 ;; esac
    if [ -n "$(git status --porcelain)" ]; then printf 'Uncommitted changes: commit or stash them first (a release commit would carry them):\n%s\n' "$(git status --porcelain)" >&2; exit 1; fi
    git fetch -q origin "$branch" || exit 1
    head=$(git rev-parse HEAD) || exit 1
    if [ "$head" != "$(git rev-parse "origin/$branch")" ]; then echo "$branch is not in sync with origin/$branch (ahead/behind: $(git rev-list --left-right --count "$branch...origin/$branch")): pull or push first" >&2; exit 1; fi
    tag=$(uv run --no-sync python scripts/release_artifacts.py tag) || exit 1
    tagged=false
    [ "$head" != "$(git rev-parse -q --verify "refs/tags/$tag^{commit}" 2>/dev/null)" ] || tagged=true
    if [ "${GITHUB_ACTIONS:-}" = true ] && [ "$head" != "${GITHUB_SHA:-}" ]; then
        if [ "$tagged" != true ] || [ "$(git rev-parse HEAD^ 2>/dev/null)" != "$GITHUB_SHA" ] || \
           [ "$(git log -1 --format=%s)" != "chore(release): $tag [skip ci]" ] || \
           git rev-parse -q --verify HEAD^2 >/dev/null 2>&1; then
            echo "Branch advanced beyond the tested commit; release from its own validated workflow" >&2; exit 1
        fi
        changes=$(git diff --name-only "$GITHUB_SHA" HEAD) || exit 1
        for path in $changes; do
            case "$path" in CHANGELOG.md|uv.lock|pyproject.toml|backend/pyproject.toml|frontend/pyproject.toml) ;;
            *) echo "Release retry contains unvalidated application changes" >&2; exit 1 ;; esac
        done
    fi
    if [ -z "${GH_TOKEN:-}" ]; then GH_TOKEN=$(gh auth token 2>/dev/null) || GH_TOKEN=""; fi
    if [ -z "$GH_TOKEN" ]; then
        if [ -t 0 ]; then
            echo "Not logged in: run 'gh auth login', or paste a token now."
            printf "GitHub token (repo scope, input hidden): "; stty -echo; read -r GH_TOKEN; stty echo; echo
        else echo "No GitHub token: set GH_TOKEN or run gh auth login" >&2; exit 1; fi
    fi
    export GH_TOKEN
    output() { [ -z "${GITHUB_OUTPUT:-}" ] || printf 'released=%s\ntagged=%s\nversion=%s\ntag=%s\n' "$1" "$2" "${3#v}" "$3" >> "$GITHUB_OUTPUT"; }
    if [ "$tagged" = true ]; then echo "$tag already exists at HEAD; artifact upload can be retried"; output false true "$tag"; exit 0; fi
    [ -n "${GIT_COMMIT_AUTHOR:-}" ] || GIT_COMMIT_AUTHOR="$(git config user.name) <$(git config user.email)>"
    export GIT_COMMIT_AUTHOR
    version=$(PYTHONPATH=. uv run --group dev semantic-release version --print) || exit 1
    if [ -z "$version" ] || git rev-parse -q --verify "refs/tags/v$version" >/dev/null; then
        echo "No releasable commit since the last tag"; output false false "$tag"; exit 0
    fi
    if [ "${GITHUB_ACTIONS:-}" != true ]; then
        printf 'Publish v%s (commit, tag, push and GitHub release)? Type yes: ' "$version"
        IFS= read -r confirmation && [ "$confirmation" = yes ] || { echo "Release cancelled" >&2; exit 1; }
    fi
    PYTHONPATH=. GIT_CONFIG_COUNT=1 GIT_CONFIG_KEY_0=core.hooksPath GIT_CONFIG_VALUE_0=/dev/null \
        uv run --group dev semantic-release -v version || exit 1
    echo "Released v$version"; output true true "v$version"

# Attach every package's wheel and sdist to the current GitHub release
[group('release')]
release-assets:
    #!/usr/bin/env bash
    set -euo pipefail
    tag=$(uv run --no-sync python scripts/release_artifacts.py tag)
    files=$(uv run --no-sync python scripts/release_artifacts.py files {{ PACKAGE_PROJECTS }})
    if [ "$(git rev-parse -q --verify "refs/tags/$tag^{commit}")" != "$(git rev-parse HEAD)" ]; then
        echo "$tag must point at HEAD before uploading its artifacts" >&2
        exit 1
    fi
    if ! gh release view "$tag" >/dev/null 2>&1; then
        case "$tag" in *-*) pre="--prerelease" ;; *) pre="" ;; esac
        gh release create "$tag" --verify-tag --title "$tag" --generate-notes $pre
    fi
    gh release upload "$tag" $files --clobber

# Build and publish a new release, or finish uploading the release at HEAD
[group('release')]
release:
    #!/usr/bin/env bash
    set -euo pipefail
    just release-version
    tag=$(uv run --no-sync python scripts/release_artifacts.py tag)
    if [ "$(git rev-parse -q --verify "refs/tags/$tag^{commit}" 2>/dev/null)" != "$(git rev-parse HEAD)" ]; then
        echo "Nothing released: stopping"; exit 0
    fi
    uv run --no-sync python scripts/release_artifacts.py files {{ PACKAGE_PROJECTS }} >/dev/null 2>&1 || just build-package
    just release-assets
