"""Portable task orchestration shared by local Just commands and CI."""

import argparse
import os
from collections.abc import Iterator, Mapping
from contextlib import contextmanager
from pathlib import Path
import re
import shlex
import shutil
import subprocess
import sys
import tempfile

COLORS = {"info": "36", "success": "32", "warning": "33", "error": "31"}


def emit(
    text: str,
    level: str = "info",
    *,
    environment: Mapping[str, str] | None = None,
) -> None:
    """Print a status without contaminating machine-readable stdout."""
    values = os.environ if environment is None else environment
    forced = values.get("FORCE_COLOR", "")
    color = not values.get("NO_COLOR") and (
        forced != "0" if forced else sys.stderr.isatty() and values.get("TERM") != "dumb"
    )
    if color:
        text = f"\033[{COLORS[level]}m{text}\033[0m"
    print(text, file=sys.stderr, flush=True)


@contextmanager
def task_status(name: str, environment: Mapping[str, str] | None = None) -> Iterator[None]:
    """Announce a task and report completion only after a successful return."""
    emit(f"=========> {name}...", environment=environment)
    yield
    emit(f"{name} complete", "success", environment=environment)


def run(command, **kwargs):
    """Run literal arguments without evaluating a host shell."""
    return subprocess.run([str(value) for value in command], check=True, **kwargs)


def invoke(*arguments, **kwargs):
    """Use the prepared project environment without dependency synchronization."""
    return run(["uv", "run", "--no-sync", *arguments], **kwargs)


def require_full(task, arguments):
    """Reject diagnostic filters before starting any comprehensive checks."""
    if arguments or os.environ.get("PYTEST_ADDOPTS", "").strip():
        raise ValueError(f"{task} requires the full suite; use test-local for focused checks")


DEFAULT_PACKAGE_PROJECTS = ["backend", "frontend"]
UNIT_PATHS = ["tests/unit/backend", "tests/unit/tooling"]
COMPONENT_PATHS = ["tests/unit/frontend"]


def package_projects():
    """Use explicit package overrides or the repository's package defaults."""
    value = os.environ.get("PACKAGE_PROJECTS", "").strip()
    return shlex.split(value) if value else list(DEFAULT_PACKAGE_PROJECTS)


def dispatch(task, arguments):
    """Announce each task without changing its command arguments or failure status."""
    with task_status(task):
        _dispatch(task, arguments)


def _dispatch(task, arguments):
    """Execute a task while keeping live integration and release operations explicit."""
    if task == "format":
        if not arguments:
            raise ValueError("Select changed paths: just format path/to/file.py")
        invoke("ruff", "format", *arguments)
    elif task in {"pre-commit-status", "pre-commit-install-auto"}:
        if os.environ.get("CI") or shutil.which("git") is None:
            return
        result = subprocess.run(
            ["git", "rev-parse", "--git-path", "hooks"],
            capture_output=True,
            text=True,
            encoding="utf-8",
            check=False,
        )
        if result.returncode:
            return
        if task == "pre-commit-install-auto":
            try:
                invoke("prek", "install", "--hook-type", "pre-commit", "--hook-type", "commit-msg")
            except subprocess.CalledProcessError:
                emit("Git hooks not installed; run just pre-commit-install", "warning")
        else:
            hooks = Path(result.stdout.strip())
            present = all((hooks / name).is_file() for name in ["pre-commit", "commit-msg"])
            emit(
                "Git hooks installed."
                if present
                else "WARNING: Git hooks missing; run just pre-commit-install.",
                "success" if present else "warning",
            )
    elif task in {"test-unit", "test-component", "test-local"}:
        if task == "test-local" and COMPONENT_PATHS:
            for child in ["test-unit", "test-component"]:
                dispatch(child, arguments)
            return
        arguments = list(arguments)
        workers = (
            arguments.pop(0)
            if arguments and re.fullmatch(r"[0-9]+|auto|logical", arguments[0])
            else "4"
        )
        paths = COMPONENT_PATHS if task == "test-component" else UNIT_PATHS
        markers = ["-m", "not integration"] if task != "test-component" else []
        invoke("python", "-m", "pytest", *paths, *markers, "--numprocesses=" + workers, *arguments)
    elif task.startswith("test-integration"):
        arguments = list(arguments)
        workers = (
            arguments.pop(0)
            if arguments and re.fullmatch(r"[0-9]+|auto|logical", arguments[0])
            else "4"
        )
        paths = shlex.split(os.environ.get("INTEGRATION_PATHS", "tests/integration"))
        if task == "test-integration-llm":
            paths = ["tests/integration/test_llm.py"]
        elif task == "test-integration-ollama":
            paths = ["tests/integration/test_ollama.py"]
        if task == "test-integration-check":
            invoke(
                "python",
                "-m",
                "pytest",
                *paths,
                "-m",
                "integration",
                "--collect-only",
                "-q",
                *arguments,
            )
        else:
            invoke(
                "python",
                "-m",
                "pytest",
                "-p",
                "scripts.integration_results",
                "--junitxml=reports/integration.xml",
                "-ra",
                *paths,
                "-m",
                "integration",
                "--numprocesses=" + workers,
                *arguments,
            )
    elif task in {"test-all", "check"}:
        require_full(task, arguments)
        children = (
            ["pre-commit-status", "pre-commit", "test-all", "docs-build"]
            if task == "check"
            else ["test-local", "test-integration" if COMPONENT_PATHS else "test-installation"]
        )
        for child in children:
            run(["just", child])
    elif task == "docs-build":
        with tempfile.TemporaryDirectory(prefix="template-docs-") as directory:
            invoke(
                "properdocs",
                "build",
                "-f",
                "properdocs.yml",
                "--strict",
                "--site-dir",
                directory,
                *arguments,
            )
    elif task == "build-package":
        from scripts.release_artifacts import release_artifacts

        directory = Path("dist")
        directory.mkdir(exist_ok=True)
        for pattern in ["*.whl", "*.tar.gz"]:
            for artifact in directory.glob(pattern):
                artifact.unlink()
        for project in package_projects():
            run(["uv", "build", "--out-dir", "dist", project, *arguments])
        release_artifacts([Path(project) for project in package_projects()])
    else:
        raise ValueError(f"Unknown task: {task}")


def main(argv=None):
    """Report task failures with their native nonzero status."""
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("task")
    parser.add_argument("arguments", nargs=argparse.REMAINDER)
    selected = parser.parse_args(argv)
    try:
        dispatch(selected.task, selected.arguments)
    except (OSError, ValueError, subprocess.CalledProcessError) as error:
        emit(f"{selected.task} failed: {error}", "error")
        raise SystemExit(
            error.returncode if isinstance(error, subprocess.CalledProcessError) else 1
        ) from None


if __name__ == "__main__":
    main()
