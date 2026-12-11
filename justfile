set shell := ["bash", "-cu"]
set windows-shell := ["powershell.exe", "-NoLogo", "-Command"]
# Load this repository's .env only; disable Just's ancestor-file fallback.
set dotenv-load
set dotenv-path := ".env"
set dotenv-filename := ""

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

# Recipes live in justfiles/<group>.just, one file per [group]
import 'justfiles/help.just'
import 'justfiles/setup.just'
import 'justfiles/quality.just'
import 'justfiles/run.just'
import 'justfiles/ollama.just'
import 'justfiles/test.just'
import 'justfiles/clean.just'
import 'justfiles/ci.just'
import 'justfiles/build.just'
import 'justfiles/docs.just'
import 'justfiles/docker.just'
import 'justfiles/release.just'
