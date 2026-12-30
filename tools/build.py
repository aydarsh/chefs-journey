"""Export an Android APK. The command line builds only the debug variant."""
import hashlib
import json
import os
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile
import zipfile

ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / "dist/chefs-journey-debug.apk"


def android_tools(godot):
    executable = Path(shutil.which(godot) or godot).resolve()
    home = Path.home()
    if sys.platform == "darwin":
        data = home / "Library/Application Support/Godot"
        config = data
    elif os.name == "nt":
        data = config = Path(os.environ["APPDATA"]) / "Godot"
    else:
        data = Path(os.getenv("XDG_DATA_HOME", home / ".local/share")) / "godot"
        config = Path(os.getenv("XDG_CONFIG_HOME", home / ".config")) / "godot"
    folder = executable.parent
    if folder.name == "MacOS" and folder.parent.name == "Contents":
        folder = folder.parents[2]
    if any((folder / marker).is_file() for marker in ("_sc_", "._sc_")):
        data = config = folder / "editor_data"
    template = data / "export_templates/4.8.stable/android_debug.apk"
    sdk = os.getenv("ANDROID_HOME") or os.getenv("ANDROID_SDK_ROOT")
    settings = config / "editor_settings-4.8.tres"
    if not sdk and settings.is_file():
        for line in settings.read_text(encoding="utf-8").splitlines():
            if line.startswith("export/android/android_sdk_path = "):
                sdk = json.loads(line.split(" = ", 1)[1])
                break
    aapt = "aapt2.exe" if os.name == "nt" else "aapt2"
    return template, Path(sdk) / "build-tools/36.1.0" / aapt if sdk else aapt


def prepare_icons(game, godot, variant):
    # Godot 4.8 consumes themed_icon.xml as icon.xml but leaves a dangling
    # resource entry. Remove only that entry, keeping the XML for the exporter.
    template, aapt = android_tools(godot)
    template = template.with_name(f"android_{variant}.apk")
    rules = game.parent / "resources.cfg"
    rules.write_text("mipmap/themed_icon#remove\n", encoding="utf-8")
    custom = game.parent / "template.apk"
    subprocess.run([aapt, "optimize", "--resources-config-path", rules, "-o", custom, template],
                   check=True, timeout=300)
    themed = "res/mipmap-anydpi-v26/themed_icon.xml"
    with zipfile.ZipFile(template) as src, zipfile.ZipFile(custom, "a") as dst:
        if themed not in dst.namelist():
            dst.writestr(themed, src.read(themed))
    with (game / "export_presets.cfg").open("a", encoding="utf-8") as preset:
        preset.write(f'\ncustom_template/{variant}="../template.apk"\n')
    return aapt


def verify(apk):
    with zipfile.ZipFile(apk) as archive:
        files = set(archive.namelist())
    if not {"AndroidManifest.xml", "assets/project.binary"} <= files:
        sys.exit("Missing Android manifest or Godot project")
    if not {"assets/main.tscn", "assets/main.tscn.remap"} & files:
        sys.exit("Missing kitchen scene")
    if any(f.startswith("assets/tests/") or f.endswith(("export_credentials.cfg", "override.cfg")) for f in files):
        sys.exit("Tests or private settings in APK")


def export_apk(apk, *, release=False):
    """Export to a staging path. Release signing belongs to the local publisher."""
    variant = "release" if release else "debug"
    with tempfile.TemporaryDirectory(dir=apk.parent) as tmp:
        game = Path(tmp) / "game"
        ignore = shutil.ignore_patterns(".godot", ".git", "tests", "export_credentials.cfg", "override.cfg")
        shutil.copytree(ROOT / "game", game, ignore=ignore)
        if 'run/main_scene="res://main.tscn"' not in (game / "project.godot").read_text().splitlines():
            sys.exit("Unexpected main scene")
        if release:
            preset = game / "export_presets.cfg"
            lines = preset.read_text(encoding="utf-8").splitlines()
            if lines.count("package/signed=true") != 1:
                sys.exit("Unexpected signing settings")
            lines[lines.index("package/signed=true")] = "package/signed=false"
            preset.write_text("\n".join(lines) + "\n", encoding="utf-8")
        command = [os.getenv("GODOT") or "godot", "--headless", "--path", game]
        aapt = prepare_icons(game, command[0], variant)
        for step in (["--import"], [f"--export-{variant}", "Android", apk]):
            result = subprocess.run(command + step, text=True, errors="replace", timeout=600,
                                    stdout=subprocess.PIPE, stderr=subprocess.STDOUT)
            output = result.stdout
            if sys.platform == "darwin":
                output = output.replace('ERROR: Condition "ret != noErr" is true. Returning: ""', "")
            if result.returncode or "ERROR:" in output:
                sys.exit(f"{step[0]} failed (exit {result.returncode})\n{output}")
        verify(apk)
        info = subprocess.run([aapt, "dump", "badging", apk], stdout=subprocess.DEVNULL,
                              stderr=subprocess.PIPE, text=True, timeout=60)
        if info.returncode or "themed_icon" in info.stderr:
            sys.exit(f"Android resource check failed: {info.stderr}")
        if info.stderr:
            print(info.stderr, file=sys.stderr, end="")


def build():
    OUT.parent.mkdir(exist_ok=True)
    with tempfile.TemporaryDirectory(dir=OUT.parent) as tmp:
        apk = Path(tmp) / "game.apk"
        export_apk(apk)
        apk.replace(OUT)
    with OUT.open("rb") as stream:
        print(OUT, hashlib.file_digest(stream, "sha256").hexdigest())


if __name__ == "__main__":
    try:
        build()
    except (OSError, subprocess.SubprocessError, zipfile.BadZipFile) as error:
        sys.exit(f"Android export failed: {error}")
