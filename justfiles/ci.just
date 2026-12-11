# CI: local GitHub Actions with act.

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
