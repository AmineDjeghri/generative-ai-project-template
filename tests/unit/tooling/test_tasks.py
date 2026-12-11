"""Exercise task boundaries without installing software or contacting services."""

import importlib.util
import json
import os
from pathlib import Path
import shutil
import subprocess
import io
import sys
from types import SimpleNamespace
from unittest.mock import Mock

import pytest

ROOT = Path(__file__).resolve().parents[3]
SPEC = importlib.util.spec_from_file_location("template_tasks", ROOT / "scripts/tasks.py")
TASKS = importlib.util.module_from_spec(SPEC)
SPEC.loader.exec_module(TASKS)


@pytest.fixture
def tasks(tmp_path, monkeypatch):
    monkeypatch.chdir(tmp_path)
    monkeypatch.delenv("PYTEST_ADDOPTS", raising=False)
    monkeypatch.delenv("PACKAGE_PROJECTS", raising=False)
    return TASKS


@pytest.mark.parametrize("task", ["check", "test-all"])
@pytest.mark.parametrize("options", [["--collect-only"], ["-k", "one"], []])
def test_full_checks_reject_filters_before_any_command(tasks, monkeypatch, task, options):
    if not options:
        monkeypatch.setenv("PYTEST_ADDOPTS", "--collect-only")
    runner = Mock()
    monkeypatch.setattr(tasks, "run", runner)
    with pytest.raises(ValueError, match="requires the full suite"):
        tasks.dispatch(task, options)
    runner.assert_not_called()


def test_failed_offline_phase_prevents_later_checks(tasks, monkeypatch):
    runner = Mock(side_effect=subprocess.CalledProcessError(1, ["just", "test-local"]))
    monkeypatch.setattr(tasks, "run", runner)
    with pytest.raises(subprocess.CalledProcessError):
        tasks.dispatch("test-all", [])
    runner.assert_called_once_with(["just", "test-local"])


def test_format_requires_paths_and_preserves_literal_arguments(tasks, monkeypatch):
    runner = Mock()
    monkeypatch.setattr(tasks, "run", runner)
    with pytest.raises(ValueError, match="Select changed paths"):
        tasks.dispatch("format", [])
    runner.assert_not_called()
    tasks.dispatch("format", ["two words.py", "$(touch unsafe).py"])
    runner.assert_called_once_with(
        ["uv", "run", "--no-sync", "ruff", "format", "two words.py", "$(touch unsafe).py"]
    )


def test_focused_suite_accepts_options_and_worker_count(tasks, monkeypatch):
    runner = Mock()
    monkeypatch.setattr(tasks, "run", runner)
    tasks.dispatch("test-unit", ["2", "-k", "one"])
    markers = ["-m", "not integration"] if tasks.COMPONENT_PATHS else []
    runner.assert_called_once_with(
        [
            "uv",
            "run",
            "--no-sync",
            "python",
            "-m",
            "pytest",
            *tasks.UNIT_PATHS,
            *markers,
            "--numprocesses=2",
            "-k",
            "one",
        ]
    )


def test_package_selection_preserves_environment_override(tasks, monkeypatch):
    assert tasks.package_projects() == tasks.DEFAULT_PACKAGE_PROJECTS
    monkeypatch.setenv("PACKAGE_PROJECTS", '"package one" backend')
    assert tasks.package_projects() == ["package one", "backend"]


def test_build_uses_overridden_package_list_without_shell_evaluation(tasks, monkeypatch):
    monkeypatch.setenv("PACKAGE_PROJECTS", '"package one" backend')
    validated = []
    monkeypatch.setitem(
        sys.modules,
        "scripts.release_artifacts",
        SimpleNamespace(release_artifacts=lambda projects: validated.extend(projects)),
    )
    runner = Mock()
    monkeypatch.setattr(tasks, "run", runner)
    tasks.dispatch("build-package", [])
    assert [call.args[0] for call in runner.call_args_list] == [
        ["uv", "build", "--out-dir", "dist", "package one"],
        ["uv", "build", "--out-dir", "dist", "backend"],
    ]
    assert validated == [Path("package one"), Path("backend")]


@pytest.mark.parametrize("override", [None, "backend"])
def test_actual_just_preserves_package_defaults_overrides_and_literal_arguments(tmp_path, override):
    just = shutil.which("just")
    if just is None or os.name == "nt":
        pytest.skip("POSIX executable stub harness requires Just")
    shutil.copyfile(ROOT / "justfile", tmp_path / "justfile")
    shutil.copytree(ROOT / "justfiles", tmp_path / "justfiles")
    scripts = tmp_path / "scripts"
    scripts.mkdir()
    (scripts / "tasks.py").write_text(
        "import json, os, shlex, sys\n"
        'print(json.dumps({"projects": shlex.split(os.environ["PACKAGE_PROJECTS"]), "arguments": sys.argv[1:]}))\n'
    )
    binary = tmp_path / "bin"
    binary.mkdir()
    uv = binary / "uv"
    uv.write_text(
        f"#!{sys.executable}\nimport os, sys\n"
        'assert sys.argv[1:4] == ["run", "--no-sync", "python"]\n'
        "os.execv(sys.executable, [sys.executable, *sys.argv[4:]])\n"
    )
    uv.chmod(0o755)
    environment = {**os.environ, "PATH": str(binary) + os.pathsep + os.environ["PATH"]}
    environment.pop("PACKAGE_PROJECTS", None)
    arguments = ["two words", "quotes\"and'quotes", "$(touch unsafe); & | > literal"]
    command = [
        just,
        *(["PACKAGE_PROJECTS=" + override] if override else []),
        "build-package",
        *arguments,
    ]
    result = subprocess.run(
        command,
        cwd=tmp_path,
        env=environment,
        capture_output=True,
        text=True,
        encoding="utf-8",
        check=True,
    )
    recorded = json.loads(result.stdout)
    assert recorded["projects"] == ([override] if override else TASKS.DEFAULT_PACKAGE_PROJECTS)
    assert recorded["arguments"] == ["build-package", *arguments]
    assert not (tmp_path / "unsafe").exists()


def test_windows_script_uses_ps1_filename_and_literal_script_arguments(tmp_path):
    import json
    import os
    import shutil

    just = shutil.which("just")
    if just is None or os.name == "nt":
        pytest.skip("POSIX interpreter stub harness requires Just")
    shutil.copyfile(ROOT / "justfile", tmp_path / "justfile")
    (tmp_path / "justfiles").mkdir()
    for recipes in (ROOT / "justfiles").glob("*.just"):
        text = (
            recipes.read_text()
            .replace("[unix]", "[temporary-unix]")
            .replace("[windows]", "[unix]")
            .replace("[temporary-unix]", "[windows]")
        )
        (tmp_path / "justfiles" / recipes.name).write_text(text)
    scripts = tmp_path / "scripts"
    scripts.mkdir()
    interpreter = tmp_path / "powershell.exe"
    interpreter.write_text(
        f"#!{sys.executable}\nimport json, pathlib, sys\n"
        'index = sys.argv.index("-File") + 1\n'
        "script = pathlib.Path(sys.argv[index])\n"
        'print(json.dumps({"suffix": script.suffix, "body": script.read_text(), "arguments": sys.argv[index+1:]}))\n'
    )
    interpreter.chmod(0o755)
    arguments = ["two words.py", "quotes\"and'quotes", "$(touch unsafe);literal"]
    result = subprocess.run(
        [just, "format", *arguments],
        cwd=tmp_path,
        env={**os.environ, "PATH": str(tmp_path) + os.pathsep + os.environ["PATH"]},
        capture_output=True,
        text=True,
        encoding="utf-8",
        check=True,
    )
    recorded = json.loads(result.stdout)
    assert recorded["suffix"] == ".ps1"
    assert recorded["arguments"] == arguments
    assert "& uv run --no-sync python -m scripts.tasks format @args" in recorded["body"]
    assert recorded["body"].rstrip().endswith("exit $LASTEXITCODE")


@pytest.mark.parametrize(
    "task,path",
    [
        ("test-integration", "custom/integration"),
        ("test-integration-llm", "tests/integration/test_llm.py"),
        ("test-integration-ollama", "tests/integration/test_ollama.py"),
    ],
)
def test_integration_cli_preserves_paths_workers_and_reporter(tasks, monkeypatch, task, path):
    monkeypatch.setenv("INTEGRATION_PATHS", "custom/integration")
    runner = Mock()
    monkeypatch.setattr(tasks, "run", runner)
    tasks.dispatch(task, ["2", "-k", "one"])
    runner.assert_called_once_with(
        [
            "uv",
            "run",
            "--no-sync",
            "python",
            "-m",
            "pytest",
            "-p",
            "scripts.integration_results",
            "--junitxml=reports/integration.xml",
            "-ra",
            path,
            "-m",
            "integration",
            "--numprocesses=2",
            "-k",
            "one",
        ]
    )


def test_integration_collection_does_not_enable_live_reporter(tasks, monkeypatch):
    monkeypatch.setenv("INTEGRATION_PATHS", "custom/integration")
    runner = Mock()
    monkeypatch.setattr(tasks, "run", runner)
    tasks.dispatch("test-integration-check", ["-k", "one"])
    runner.assert_called_once_with(
        [
            "uv",
            "run",
            "--no-sync",
            "python",
            "-m",
            "pytest",
            "custom/integration",
            "-m",
            "integration",
            "--collect-only",
            "-q",
            "-k",
            "one",
        ]
    )


def test_task_banners_preserve_stdout_and_announce_success(tasks, monkeypatch, capsys):
    monkeypatch.setenv("FORCE_COLOR", "1")
    monkeypatch.delenv("NO_COLOR", raising=False)
    monkeypatch.setattr(tasks, "_dispatch", lambda task, arguments: print('{"ok": true}'))
    tasks.dispatch("test-unit", [])
    captured = capsys.readouterr()
    assert captured.out == '{"ok": true}\n'
    assert "\033[36m=========> test-unit...\033[0m" in captured.err
    assert "\033[32mtest-unit complete\033[0m" in captured.err


def test_task_failure_is_red_and_preserves_native_status(tasks, monkeypatch, capsys):
    monkeypatch.setenv("FORCE_COLOR", "1")
    monkeypatch.delenv("NO_COLOR", raising=False)
    monkeypatch.setattr(
        tasks, "_dispatch", Mock(side_effect=subprocess.CalledProcessError(17, ["tool"]))
    )
    with pytest.raises(SystemExit) as caught:
        tasks.main(["test-unit"])
    assert caught.value.code == 17
    captured = capsys.readouterr()
    assert "test-unit complete" not in captured.err
    assert "\033[31mtest-unit failed:" in captured.err
    assert captured.out == ""


@pytest.mark.parametrize(
    ("environment", "terminal", "colored"),
    [
        ({}, True, True),
        ({}, False, False),
        ({"TERM": "dumb"}, True, False),
        ({"FORCE_COLOR": "1"}, False, True),
        ({"FORCE_COLOR": "0"}, True, False),
        ({"FORCE_COLOR": "1", "TERM": "dumb"}, False, True),
        ({"NO_COLOR": "1", "FORCE_COLOR": "1"}, True, False),
        ({"NO_COLOR": "0"}, True, False),
        ({"NO_COLOR": ""}, True, True),
    ],
)
def test_banner_color_policy(monkeypatch, environment, terminal, colored):
    stream = io.StringIO()
    monkeypatch.setattr(stream, "isatty", lambda: terminal)
    monkeypatch.setattr(sys, "stderr", stream)
    TASKS.emit("Building", environment=environment)
    assert ("\033[36m" in stream.getvalue()) == colored
    assert "Building" in stream.getvalue()


def test_nested_failure_has_no_success_banner(capsys):
    with (
        pytest.raises(ValueError, match="failed"),
        TASKS.task_status("outer", {}),
        TASKS.task_status("inner", {}),
    ):
        raise ValueError("failed")
    output = capsys.readouterr()
    assert output.out == ""
    assert "outer..." in output.err
    assert "inner..." in output.err
    assert "complete" not in output.err


def test_warning_goes_to_stderr(capsys):
    TASKS.emit("Hooks missing", "warning")
    output = capsys.readouterr()
    assert output.out == ""
    assert "Hooks missing" in output.err
