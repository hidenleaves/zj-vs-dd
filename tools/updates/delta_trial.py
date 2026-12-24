"""Offline integration trial: python -B tools/updates/delta_trial.py <Godot 4.8>.

Use temporary APK-shaped ZIP fixtures and a disposable signing key. Serve only
manifest bytes and named chunks on loopback. No install or external requests.
"""

import json
import os
import random
import re
import subprocess
import sys
import tempfile
import threading
import zipfile
from collections import Counter, defaultdict
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path
from unittest.mock import patch

from cryptography.hazmat.primitives import hashes, serialization
from cryptography.hazmat.primitives.asymmetric import padding, rsa

import build_release as release

ROOT = Path(__file__).resolve().parents[2]


def fixtures(base):
    channel = (ROOT / "scripts/update/channel.gd").read_text(encoding="utf-8-sig")
    build = json.loads(re.search(r"(?m)^const BUILD\s*:?=\s*(.+)$", channel)[1])["android"]
    rules = json.loads(re.search(r"(?m)^const RULES\s*:?=\s*(.+)$", channel)[1])
    key = rsa.generate_private_key(public_exponent=65537, key_size=2048)
    pem = base / "private.pem"
    pem.write_bytes(key.private_bytes(
        serialization.Encoding.PEM, serialization.PrivateFormat.PKCS8, serialization.NoEncryption()
    ))
    (base / "public.pem").write_bytes(key.public_key().public_bytes(
        serialization.Encoding.PEM, serialization.PublicFormat.SubjectPublicKeyInfo
    ))

    rng = random.Random(17)
    unchanged = rng.randbytes(2 * release.BLOCK)
    for name, number in [("old", build), ("new", build + 1)]:
        source = base / (name + ".apk")
        with zipfile.ZipFile(source, "w") as apk:
            apk.writestr(zipfile.ZipInfo("unchanged"), unchanged)
            apk.writestr(zipfile.ZipInfo("changed"), rng.randbytes(release.BLOCK + 32768))
        args = [
            "--out", str(base / (name + "-release")), "--key", str(pem),
            "--version", f"1.0.{number}", "--sequence", str(number), "--rules", rules,
            "--mandatory", "--android", str(source),
        ]
        if name == "new":
            args.extend(["--previous", str(base / "old-release")])
        release.build(release.parse(args))
    pem.unlink()
    wrong = bytearray((base / "old.apk").read_bytes())
    wrong[1234] ^= 1
    (base / "wrong.apk").write_bytes(wrong)

    folder = base / "new-release"
    raw = (folder / "release.json").read_bytes()
    sig = (folder / "release.json.sig").read_bytes()
    apk = json.loads(raw)["platforms"]["android"]
    full = [item["sha256"] for item in apk["chunks"]]
    delta = [item["sha256"] for item in apk["deltas"][0]["chunks"]]
    assert len(delta) == 2 and len(full) == 4 and set(delta).isdisjoint(full)
    chunks = {h: (folder / "chunks" / h).read_bytes() for h in full + delta}
    cache = base / "cached/chunks"
    cache.mkdir(parents=True)
    for digest in full[:-1]:
        (cache / digest).write_bytes(chunks[digest])

    # Count every HTTP block request, including rejected ones and retries.
    expected = {
        "normal": delta, "resume": delta + [delta[1]], "mismatch": full,
        "missing": [delta[0]] + full, "corrupt": [delta[0]] + full,
        "bad_patch": delta + full, "bad_target": delta + full, "cached": [full[-1]], "legacy": full,
        "bad_signature": [], "malformed": [], "rollback": [], "conflict": [],
    }
    feeds = {route: (raw, sig) for route in expected}
    for route in ["legacy", "bad_patch", "bad_target", "bad_signature", "malformed", "rollback", "conflict"]:
        doc = json.loads(raw)
        artifact = doc["platforms"]["android"]
        if route == "legacy":
            del artifact["deltas"]
        elif route == "bad_patch":
            # Valid block digests, incorrect signed aggregate hash.
            artifact["deltas"][0]["sha256"] = "0" * 64
        elif route == "bad_target":
            # Neither path may produce a ready APK if final verification fails.
            artifact["sha256"] = "0" * 64
        elif route == "malformed":
            doc["sequence"] += 1
            artifact["deltas"] *= 2
        elif route == "rollback":
            doc["sequence"] -= 1
        elif route == "bad_signature":
            doc["sequence"] += 1
        else:
            doc["announcement"] = "conflicting sequence"
        body = json.dumps(doc).encode()
        signed = key.sign(body, padding.PKCS1v15(), hashes.SHA256())
        feeds[route] = (body, sig if route == "bad_signature" else signed)
    return feeds, chunks, delta, expected


def exercise(godot, base):
    feeds, chunks, delta, expected = fixtures(base)
    hits = defaultdict(Counter)
    checked = Counter()

    class Handler(BaseHTTPRequestHandler):
        def log_message(self, *args):
            pass

        def do_GET(self):
            _, route, item = self.path.split("/", 2)
            if route not in feeds:
                return self.send_error(404)
            if item == "release.json":
                checked[route] += 1
                data = feeds[route][0]
            elif item == "release.json.sig":
                data = feeds[route][1]
            elif item.startswith("chunks/") and item[7:] in chunks:
                digest = item[7:]
                hits[route][digest] += 1
                data = chunks[digest]
                if route == "resume" and digest == delta[1] and hits[route][digest] == 1:
                    return self.send_error(503)
                if route == "missing" and digest in delta:
                    return self.send_error(404)
                if route == "corrupt" and digest in delta:
                    data = b"\x00" + data[1:]
            else:
                return self.send_error(404)
            self.send_response(200)
            self.send_header("Content-Length", str(len(data)))
            self.end_headers()
            self.wfile.write(data)

    env = os.environ.copy()
    for name in ["APPDATA", "LOCALAPPDATA", "XDG_DATA_HOME", "XDG_CONFIG_HOME"]:
        (base / name).mkdir()
        env[name] = str(base / name)
    with ThreadingHTTPServer(("127.0.0.1", 0), Handler) as server:
        threading.Thread(target=server.serve_forever, daemon=True).start()
        try:
            result = subprocess.run([
                godot, "--headless", "--path", str(ROOT), "--log-file", str(base / "trial.log"),
                "--script", "res://tests/test_delta_client.gd", "--",
                f"http://127.0.0.1:{server.server_port}", base.as_posix(),
            ], env=env, capture_output=True, text=True, encoding="utf-8", errors="replace", timeout=75)
        finally:
            server.shutdown()
    output = result.stdout + result.stderr
    print(output.strip())
    assert result.returncode == 0 and re.search(r"DELTA_CLIENT checks=\d+ failures=0", output)
    assert "ERROR:" not in output
    for route, blocks in expected.items():
        counts = hits[route]
        print(route, "patch GETs", [counts[h] for h in delta],
              "full GETs", sum(n for h, n in counts.items() if h not in delta))
        assert checked[route] == (2 if route == "resume" else 1), route
        assert counts == Counter(blocks), route
    print("DELTA_LOOPBACK_OK")


if __name__ == "__main__":
    with tempfile.TemporaryDirectory(prefix="zj-delta-") as tmp, patch.dict(os.environ):
        os.environ.pop("ZJDD_SIGN_PASSWORD", None)
        exercise(sys.argv[1], Path(tmp).resolve())
