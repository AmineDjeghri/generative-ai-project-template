# Ollama: install, serve and pull the local models.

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
