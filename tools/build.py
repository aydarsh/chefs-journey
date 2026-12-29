"""Export and check the Android debug APK before replacing the previous build."""
import hashlib
import os
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile
import zipfile

ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / "dist/chefs-journey-debug.apk"


def verify(apk):
    with zipfile.ZipFile(apk) as archive:
        files = set(archive.namelist())
    if not {"AndroidManifest.xml", "assets/project.binary"} <= files:
        sys.exit("Missing Android manifest or Godot project")
    if not {"assets/main.tscn", "assets/main.tscn.remap"} & files:
        sys.exit("Missing kitchen scene")
    if any(f.startswith("assets/tests/") or f.endswith(("export_credentials.cfg", "override.cfg")) for f in files):
        sys.exit("Tests or private settings in APK")


def build():
    OUT.parent.mkdir(exist_ok=True)
    # Keep the temporary APK on the same filesystem for atomic replacement.
    with tempfile.TemporaryDirectory(dir=OUT.parent) as tmp:
        game, apk = Path(tmp) / "game", Path(tmp) / "game.apk"
        ignore = shutil.ignore_patterns(".godot", ".git", "tests", "export_credentials.cfg", "override.cfg")
        shutil.copytree(ROOT / "game", game, ignore=ignore)
        if 'run/main_scene="res://main.tscn"' not in (game / "project.godot").read_text().splitlines():
            sys.exit("Unexpected main scene")
        command = [os.getenv("GODOT") or "godot", "--headless", "--path", game]
        for step in (["--import"], ["--export-debug", "Android", apk]):
            result = subprocess.run(command + step, text=True, errors="replace", timeout=600,
                                    stdout=subprocess.PIPE, stderr=subprocess.STDOUT)
            output = result.stdout
            if sys.platform == "darwin":
                output = output.replace('ERROR: Condition "ret != noErr" is true. Returning: ""', "")
            if result.returncode or "ERROR:" in output:
                sys.exit(f"{step[0]} failed (exit {result.returncode})\n{output}")
        verify(apk)
        apk.replace(OUT)
    with OUT.open("rb") as stream:
        print(OUT, hashlib.file_digest(stream, "sha256").hexdigest())


if __name__ == "__main__":
    try:
        build()
    except (OSError, subprocess.SubprocessError, zipfile.BadZipFile) as error:
        sys.exit(f"Android export failed: {error}")
