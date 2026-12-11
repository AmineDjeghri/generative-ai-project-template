# Clean: caches and temporary files.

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
