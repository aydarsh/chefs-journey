"""Run game tests in a disposable Godot project with its own user:// profile."""
import hashlib
import os
from pathlib import Path
import re
import shutil
import subprocess
import sys
import tempfile

GAME = Path(__file__).resolve().parents[1] / "game"
EXCLUDE = {".godot", ".git", "export_credentials.cfg", "override.cfg"}
# Accept "failures 0" and "0 failures", including "12 paths 0 failures".
SUMMARY = re.compile(r'\bfailures"?[:=\s]+(\d+)\b|\b(\d+)\s+failures\b(?![:=\s]+\d)', re.I)


def snapshot():
    return {p: hashlib.sha256(p.read_bytes()).digest() for p in GAME.rglob("*")
            if EXCLUDE.isdisjoint(p.relative_to(GAME).parts) and p.is_file()}


def run(game, env, test=None):
    command = [os.getenv("GODOT") or "godot", "--headless", "--path", game]
    command.extend(["--script", "res://tests/" + test.name] if test else ["--import"])
    result = subprocess.run(command, env=env, text=True, errors="replace", timeout=300,
                            stdout=subprocess.PIPE, stderr=subprocess.STDOUT)
    output = result.stdout.strip()
    if sys.platform == "darwin":
        output = output.replace('ERROR: Condition "ret != noErr" is true. Returning: ""', "")
    # An earlier failure must not be hidden by a final successful summary.
    found = failed = False
    for line in output.splitlines():
        for match in SUMMARY.finditer(line):
            failed |= int(match[1] or match[2]) != 0
            found |= not line[match.end():].strip()
    name = test.stem if test else "import"
    if result.returncode or not output or "ERROR:" in output or failed or (test and not found):
        sys.exit(f"{name} failed (exit {result.returncode})\n{output}")
    print(name, "PASS", flush=True)


def main():
    before = snapshot()
    with tempfile.TemporaryDirectory(prefix="chef-tests-") as home:
        game = Path(home) / "game"
        shutil.copytree(GAME, game, ignore=shutil.ignore_patterns(*EXCLUDE))
        config = game / "project.godot"
        text = config.read_text(encoding="utf-8")
        name = f'config/name="{game.parent.name}"'
        isolated, changes = re.subn("^config/name=.*$", name, text, flags=re.M)
        if "custom_user_dir" in text or text.count("config/name") != 1 or changes != 1:
            sys.exit("Cannot isolate user:// in project.godot")
        config.write_text(isolated, encoding="utf-8")
        env = dict(os.environ, HOME=home, XDG_DATA_HOME=home, XDG_CONFIG_HOME=home,
                   XDG_CACHE_HOME=home, APPDATA=home, LOCALAPPDATA=home)
        tests = sorted((game / "tests").glob("test_*.gd"))
        if not tests:
            sys.exit("No Godot tests found")
        run(game, env)
        for test in tests:
            run(game, env, test)
    if before != snapshot():
        sys.exit("Inputs changed during regression")
    print(f"{len(tests)} tests passed")


if __name__ == "__main__":
    try:
        main()
    except (OSError, subprocess.SubprocessError) as error:
        sys.exit(f"Godot failed: {error}")
