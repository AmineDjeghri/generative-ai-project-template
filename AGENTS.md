# Agent instructions

Shared repository rules for Codex and Claude Code.

## What this repo is

A template for a generative AI application, managed with uv as one project with two packages:
`backend/` (FastAPI, `genai_template_backend`) and `frontend/` (NiceGUI, `genai_template_frontend`),
plus Ollama, docker-compose, tests, a documentation site (properdocs / MkDocs Material) and
semantic-release. A release bumps the three versions together (root, `backend/`, `frontend/`) and
publishes a GitHub release with both packages' wheels and sdists, plus the documentation on GitHub
Pages; there is no package index. Developer docs: `docs/developer/`.

## Commands

```bash
just install-dev          # .venv with dev and docs tools (install-dev-cuda for CUDA)
just pre-commit-install   # reinstall the git hooks (install-dev does it in a checkout)
just test-all           # required comprehensive software validation
just pre-commit           # static hooks; just test-all remains required
just run                  # backend + frontend with the configured provider
just run-with-ollama      # prepare local Ollama models, then backend + frontend
just docker-compose       # the same in containers (docker-compose-cuda for CUDA)
just build-package        # dist/ wheels + sdists of backend and frontend
just deploy-doc-local     # build and serve the documentation
just release-status       # read-only preflight: branch, tree, origin sync, tag, GitHub release state
just release-version      # build packages, semantic-release: versions, CHANGELOG, tag, GitHub release (main/dev, clean, in sync)
just release-assets       # attach dist/ to the GitHub release
just release              # release-version + verified release-assets (manual release)
just deploy-doc-gh        # documentation to GitHub Pages
```

## Rules

- Use the `just` targets; workflows call `just`, never re-implement a step. A manual release and
  a GitHub Actions release run the same targets (the `release*` recipes in `justfiles/release.just` and `scripts/release.sh`).
- Recipes live in `justfiles/<group>.just`, one file per `[group]`; `justfile` holds the settings,
  variables and imports.
- Never commit, push, tag, create a GitHub release, run `just release*` / `just deploy-doc-gh` or
  `gh workflow run` without asking first.
- `just release-version` must keep its guards: branch `main` or `dev`, clean tree, in sync with
  `origin`, token from `GH_TOKEN`, then `gh auth login`, then a prompt. Never print a credential.
- Versions, tags and `CHANGELOG.md` belong to semantic-release (Conventional Commits,
  `docs/developer/3.conventions.md`): never edit a `project.version` by hand. The three
  `pyproject.toml` versions always stay equal.
- Settings in `backend_settings.py` / `frontend_settings.py`; secrets as `SecretStr`, set by
  environment or `.env`, never in a file of the repository. A new or renamed environment variable
  also goes in `.env.example` and, if CI
  needs it, in the workflow `env:`.
- Logging with each package's loguru logger
  (`from genai_template_backend.backend_settings import logger`, the same for the frontend).
- Unit tests run in parallel (pytest-xdist): no shared state between tests.
- Docs: numbered pages in `docs/developer/`, one purpose line, numbered steps, short tables, no
  long prose. Keep `properdocs.yml` nav and the README table in step.

## Required software validation

`just test-all` is the required comprehensive software check for users, developers and CI.
`just test-local` is only a focused diagnostic command. A local-only pass, integration collection,
or skipped/unavailable integration does not establish full validation. Keep coverage and artifact/runtime
checks explicit alongside software validation. Never execute live authentication/integration without
the user's authorization; if it was not authorized or services are unavailable, report full validation
as incomplete instead of claiming the change fully verified.

## Agent files and skills

`AGENTS.md` is canonical; `CLAUDE.md` is a relative symlink to it. Edit this file directly.
For native Windows checkouts, enable Git symlinks (`core.symlinks=true`).
If repo-specific skills are added, keep their source in `.claude/skills/<name>/SKILL.md` and
expose each one to Codex with `.agents/skills/<name>` pointing to `../../.claude/skills/<name>`.
Do not copy shared or bundled skills into this repository.
