# Setup: install uv and the project dependencies.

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
