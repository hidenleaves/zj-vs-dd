"""Build a private Win64 preview and loopback room server from a clean tree."""
import argparse
import hashlib
import re
import shutil
import subprocess
import tempfile
from pathlib import Path

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[1]


def prepare(stage):
    for folder in ("assets", "scenes", "scripts", "shaders", "resources", "third_party"):
        shutil.copytree(ROOT / folder, stage / folder)
    for filename in ("project.godot", "default_bus_layout.tres", "export_presets.cfg"):
        shutil.copy2(ROOT / filename, stage)
    (stage / "tools").mkdir()
    shutil.copy2(ROOT / "tools/xuanling_params_schema.json", stage / "tools")
    project = stage / "project.godot"
    config = project.read_text(encoding="utf8").replace("[application]", """[application]
config/use_custom_user_dir=true
config/custom_user_dir_name="ZJDD-SixPeaks-Preview"
config/duel_preview=true""")
    project.write_text(config, encoding="utf8", newline="\n")
    return project


def desktop(engine, dest):
    engine = engine.resolve()
    dest = dest.resolve()
    main = engine.with_name("Godot_v4.8-stable_win64.exe")
    if not engine.is_file() or not main.is_file() or not engine.name.endswith("_console.exe"):
        raise ValueError("Pass the Godot 4.8 Win64 console executable.")
    actual = subprocess.check_output([str(engine), "--version"]).decode("utf8").strip()
    if not actual.startswith("4.8.stable.official."):
        raise ValueError(actual)
    dest.mkdir(parents=True, exist_ok=False)
    pck = dest / "versus.pck"
    with tempfile.TemporaryDirectory(prefix="six-peaks-") as temp:
        stage = Path(temp) / "app"
        project = prepare(stage)
        config = project.read_bytes()
        # Import fonts before enabling the custom theme in a new checkout.
        project.write_bytes(re.sub(rb"(?m)^theme/custom_font=.*$", b"", config))
        cmd = [engine, "--headless", "--path", stage]
        subprocess.run(cmd + ["--import"], check=True)
        project.write_bytes(config)
        subprocess.run(cmd + ["--export-pack", "Windows Desktop", pck], check=True)
    if not pck.is_file() or pck.stat().st_size < 1024 * 1024:
        raise RuntimeError("Empty pack")
    shutil.copy2(main, dest / "versus.exe")
    shutil.copy2(engine, dest / "versus_console.exe")
    for name in ("server/GODOT-LICENSE.txt", "assets/fonts/OFL.txt",
                 "assets/inn/letters/OFL-Brush.txt", "THIRD_PARTY_NOTICES.md"):
        shutil.copy2(ROOT / name, dest)
    shutil.copytree(ROOT / "third_party", dest / "third_party")
    for name in ("launch-game.cmd", "启动游戏.cmd", "启动故障诊断.cmd", "diagnose-environment.cmd"):
        shutil.copy2(HERE / name, dest)
    shutil.copytree(HERE / "environment", dest / "environment")
    # The preview keeps both gameplay saves and Windows diagnostics separate.
    for launcher in (dest / "environment").glob("*.ps1"):
        before = launcher.read_bytes()
        after = before.replace(b"'zj-vs-dd'", b"'ZJDD-SixPeaks-Preview'")
        if after != before:
            launcher.write_bytes(after)
    for kind, port, panel, label in [
            ("enet", 24760, 24761, "房间服-桌面"),
            ("ws", 24762, 24763, "房间服-网页")]:
        (dest / (label + ".cmd")).write_text(
            '@echo off\ncd /d "%~dp0"\n'
            f'echo Loopback room server on 127.0.0.1:{port}. Close this window to stop.\n'
            '"%~dp0versus_console.exe" --headless --main-pack "%~dp0versus.pck" -- '
            f'--server --transport {kind} --bind 127.0.0.1 --port {port} --panel-bind 127.0.0.1 --panel {panel}\n'
            'if errorlevel 1 pause\n', encoding="ascii", newline="\r\n")
    for file in sorted(dest.glob("versus.*")):
        print("BUNDLE", file.name, file.stat().st_size, hashlib.sha256(file.read_bytes()).hexdigest())


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("--godot", required=True, type=Path)
    parser.add_argument("--dest", required=True, type=Path, help="New output directory")
    args = parser.parse_args()
    desktop(args.godot, args.dest)
