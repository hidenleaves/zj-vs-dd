"""Build the static Web distribution without modifying desktop assets."""
import argparse
import gzip
import hashlib
import json
import re
import shutil
import subprocess
import tempfile
from pathlib import Path
from stages import prepare_web, split
from fontTools import subset
from fontTools.ttLib import TTFont

ROOT = Path(__file__).resolve().parents[2]
HERE = Path(__file__).resolve().parent


def prepare(stage):
    for name in ("assets", "scenes", "scripts", "shaders", "resources", "third_party"):
        shutil.copytree(ROOT / name, stage / name)
    for name in ("project.godot", "default_bus_layout.tres", "export_presets.cfg"):
        shutil.copy2(ROOT / name, stage / name)
    chars = set(range(32, 256)) | set(range(0x3000, 0x3040)) | set(range(0xff01, 0xff60))
    for f in stage.rglob("*"):
        if f.suffix in (".gd", ".tscn", ".tres", ".json", ".godot", ".csv"):
            chars.update(map(ord, f.read_text(encoding="utf-8")))
    path = stage / "assets/fonts/NotoSansSC-VF.ttf"
    font = TTFont(path)
    expected = chars.intersection(font.getBestCmap())
    sub = subset.Subsetter()
    sub.populate(unicodes=expected)
    sub.subset(font)
    font.save(path)
    assert expected.issubset(TTFont(path).getBestCmap())
    print("Web font glyphs:", len(expected), flush=True)


def pieces(data):
    # Content-defined cuts let later assets keep their URLs when early files shift.
    start = 0
    while start < len(data):
        match = re.compile(rb"\x9d\x73[\x00-\x0f]").search(data, start + 524288, start + 2097152)
        end = match.end() if match else min(len(data), start + 2097152)
        yield data[start:end]
        start = end


def package(raw, out):
    out.mkdir(parents=True, exist_ok=True)
    manifest = {}
    for name in ["index.wasm"] + sorted(f.name for f in raw.glob("*.pck")):
        data = (raw / name).read_bytes()
        parts = []
        for piece in pieces(data):
            packed = gzip.compress(piece, compresslevel=6, mtime=0)
            key = hashlib.sha256(packed).hexdigest()[:32]
            (out / (key + ".bin")).write_bytes(packed)
            parts.append([key, len(packed), len(piece)])
        manifest[name] = parts
        print(name, len(data), "=>", sum(p[1] for p in parts), "bytes", flush=True)
    for f in raw.glob("index.*"):
        if f.suffix == ".png" or f.name.endswith("worklet.js"):
            shutil.copy2(f, out)
    js = (raw / "index.js").read_text(encoding="utf8")
    hook = "return fetch(file).then(function (response) {"
    if js.count(hook) != 1:
        raise RuntimeError("Unknown Godot preloader, review the Web loader hook")
    loader = (HERE / "loader.js").read_text(encoding="utf8").replace("__PARTS__", json.dumps(manifest))
    js = loader + "\n" + js.replace(hook, hook.replace("fetch(file)", "loadGameFile(file)"))
    # Propagate network errors through Godot's progress stream to its retry UI.
    js, count = re.subn(r"(onloadprogress\(reader, controller\).then\(function \(\) \{\s*controller.close\(\);\s*\})\);", r"\1, error => controller.error(error));", js)
    if count != 1:
        raise RuntimeError("Unknown progress stream")
    script = "game-" + hashlib.sha256(js.encode()).hexdigest()[:20] + ".js"
    (out / script).write_text(js, encoding="utf8")
    html = (raw / "index.html").read_text(encoding="utf8")
    assert 'src="index.js"' in html
    (out / "index.html").write_text(html.replace('src="index.js"', 'src="' + script + '"'), encoding="utf8")
    shutil.copy2(ROOT / "assets/fonts/OFL.txt", out)
    shutil.copy2(ROOT / "assets/inn/letters/OFL-Brush.txt", out)
    shutil.copy2(ROOT / "THIRD_PARTY_NOTICES.md", out)


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("--godot", required=True)
    parser.add_argument("--output", type=Path, default=ROOT / "build/web-fast.zip")
    args = parser.parse_args()
    with tempfile.TemporaryDirectory() as tmp:
        stage = Path(tmp) / "game"
        raw = Path(tmp) / "raw"
        raw.mkdir()
        prepare(stage)
        prepare_web(stage, args.godot)
        engine = [args.godot, "--headless", "--path", str(stage)]
        project = stage / "project.godot"
        original = project.read_bytes()
        # The custom font has no imported representation until this first scan.
        project.write_bytes(re.sub(rb"(?m)^theme/custom_font=.*$", b"", original))
        subprocess.run(engine + ["--import"], check=True)
        project.write_bytes(original)
        subprocess.run(engine + ["--export-release", "Web", str(raw / "index.html")], check=True)
        verified = Path(tmp) / "web-art.txt"
        subprocess.run(engine + ["--script", str(HERE / "check_art.gd"), "--", str(verified)], check=True)
        split(raw, stage, set(verified.read_text(encoding="utf8").splitlines()))
        with tempfile.TemporaryDirectory() as dest:
            package(raw, Path(dest))
            args.output.parent.mkdir(parents=True, exist_ok=True)
            shutil.make_archive(str(args.output.with_suffix("")), "zip", dest)
