# Tests: the check gate and the test suites.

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
