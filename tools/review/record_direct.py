"""Record a live two-client game on localhost. Run an import first. Windows, Godot 4.8."""
from pathlib import Path
import argparse
import re
import subprocess
import uuid
import sys
import contextlib

ROOT = Path(__file__).resolve().parents[2]


def capture(engine: Path, directory: Path, dry: bool = False):
    engine = engine.with_name(engine.name.replace('_console.exe', '.exe'))
    directory = directory.resolve()
    directory.mkdir(exist_ok=False, parents=True)
    name = uuid.uuid4().hex
    logs = {}
    processes = []
    base = [engine, "--path", ROOT, "--quit-after", "14000"]
    tail = ["--script", "res://tools/review/direct_film.gd", "--"]
    with contextlib.ExitStack() as scope:
        for side in ("guest", "host"):
            file = directory / (side + ".log")
            logs[side] = file
            out = scope.enter_context(file.open("wb"))
            flags = ["--headless", "--max-fps", "60"]
            if side == "host" and not dry:
                flags = ["--position", "3000,0", "--resolution", "1280x720", "--disable-vsync",
                         "--fixed-fps", "60", "--write-movie", directory / "scene.png"]
            child = subprocess.Popen(base + flags + tail + [side, name, "--loopback-test"],
                                     stdout=out, stderr=subprocess.STDOUT, cwd=ROOT,
                                     creationflags=getattr(subprocess, "CREATE_NO_WINDOW", 0))
            processes.append(child)
            scope.callback(stop, child)
        rc = [process.wait(timeout=240) for process in reversed(processes)]
    results = []
    for side, file in logs.items():
        trace = file.read_text(encoding="utf8", errors="replace")
        print(side)
        print(trace, flush=True)
        results.append(re.findall(r"^FILM_SYNC .+$", trace, re.M))
        if not re.search("FILM_DONE direct frames=[0-9]+ errors=0 logged=2", trace) or re.search("ERROR:|FILM_FAIL", trace):
            return 1
    return int(any(rc) or results[0] != results[1] or len(results[0]) != 2)


def stop(process):
    if process.poll() is None:
        process.terminate()
    process.wait(timeout=10)


if __name__ == "__main__":
    p = argparse.ArgumentParser()
    p.add_argument("--godot", type=Path, required=True)
    p.add_argument("--output", type=Path, required=True)
    p.add_argument("--dry", action="store_true")
    a = p.parse_args()
    sys.exit(capture(a.godot, a.output, a.dry))
