# Docker: the application stack (GPU inference runs in Ollama; the Python applications use the same images).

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
