# Release: local releases and .github/workflows/release.yml use the same guarded recipes.
# semantic-release builds and validates packages before publishing a version.

# Report whether a release can run: branch, tree, origin sync, tag, GitHub release
[group('release')]
release-status:
    uv run --no-sync python scripts/release_status.py

# Build, version, CHANGELOG, commit, tag, push and GitHub release (main/dev, clean, in sync)
[group('release')]
release-version:
    bash scripts/release.sh version

# Attach every package's wheel and sdist to the current GitHub release
[group('release')]
release-assets:
    bash scripts/release.sh assets

# Build and publish a new release, or finish uploading the release at HEAD
[group('release')]
release:
    bash scripts/release.sh all
