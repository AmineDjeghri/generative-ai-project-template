# Run: start the application.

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
