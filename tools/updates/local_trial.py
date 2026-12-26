"""Run only on loopback with an ephemeral release key and isolated user profile."""

from pathlib import Path
import io, json, os, re, tempfile, threading, subprocess, sys, shutil, zipfile
from http.server import SimpleHTTPRequestHandler, ThreadingHTTPServer
from cryptography.hazmat.primitives.asymmetric import rsa, padding
from cryptography.hazmat.primitives import serialization, hashes
from PIL import Image
import build_release as b


def hot_fixture(root, folder, key, rules, build):
    """A real, temporary signed Android feed. No signing or production settings required."""
    hero = "assets/characters/qingya/avatar.png"
    art = "assets/characters/xuanyi/finish/next.webp"
    audio = "assets/characters/xuanyi/finish/foley.ogg"
    sword = "assets/audio/combat/blade.wav"
    lobby, direct = b.protocols()
    for step, route in enumerate(["hot", "hot2", "badmedia", "reset", "newapk", "wrongbase", "mismatch"], 1):
        dest = folder / route
        chunks = dest / "chunks"
        chunks.mkdir(parents=True)
        seq = build + step
        apk = build + 1 if route == "newapk" else build - 1 if route == "wrongbase" else build
        data = io.BytesIO()
        with zipfile.ZipFile(data, "w") as archive:
            if route=="badmedia":
                archive.writestr("assets/unsafe.gd", b"not a supported media file")
            elif route!="reset":
                color = "#329687" if route != "hot2" else "#FF4455"
                with Image.open(root / hero) as original:
                    image = Image.new("RGB", original.size, color)
                png = io.BytesIO()
                image.save(png, "PNG")
                archive.writestr(hero, png.getvalue())
                if route == "hot":
                    for name in [art, audio, sword]:
                        archive.write(root / name, name)
        data.seek(0)
        stats = {"new": 0, "new_bytes": 0, "reused": 0}
        binary = b.package(io.BytesIO(b"dummy"), "apk", apk, chunks, stats)
        patch = b.package(data, "pack", seq, chunks, stats)
        patch["base_build"] = build + 3 if route == "mismatch" else apk
        manifest = dict(schema=1, sequence=seq, lobby=lobby, direct=direct, rules=rules,
                        version="1.2.3", mandatory=True, platforms={"android": binary}, assets=patch)
        body = json.dumps(manifest).encode()
        (dest / "release.json").write_bytes(body)
        (dest / "release.json.sig").write_bytes(key.sign(body, padding.PKCS1v15(), hashes.SHA256()))


def test(godot):
    root = Path(__file__).resolve().parents[2]
    channel = (root / "scripts/update/channel.gd").read_text(encoding="utf-8-sig")
    rules = json.loads(re.search(r"(?m)^const RULES\s*:?=\s*(.+)$", channel)[1])
    with tempfile.TemporaryDirectory() as tmp:
        base = Path(tmp)
        key = rsa.generate_private_key(public_exponent=65537, key_size=2048)
        private = base / "private.pem"
        private.write_bytes(
            key.private_bytes(
                serialization.Encoding.PEM,
                serialization.PrivateFormat.PKCS8,
                serialization.NoEncryption(),
            )
        )
        pub = base / "public.pem"
        pub.write_bytes(
            key.public_key().public_bytes(
                serialization.Encoding.PEM,
                serialization.PublicFormat.SubjectPublicKeyInfo,
            )
        )
        serverroot = base / "http"
        android = int(re.search(r'"android"\s*:\s*(\d+)', channel)[1])
        hot_fixture(root, serverroot, key, rules, android)
        (base / "test.pck").write_bytes(b"A" * b.BLOCK + b"B" * 9521)
        (base / "test.apk").write_bytes(b"dummy")
        (base / "assets/ui").mkdir(parents=True)
        Image.new("RGB", (32, 32), "#329687").save(base / "assets/ui/update_probe.png")
        (base / "assets/characters/qingya").mkdir(parents=True)
        shutil.copy2(base / "assets/ui/update_probe.png", base / "assets/characters/qingya/portrait.png")
        from configure_channel import configure
        staging=base/"staging"
        (staging/"scripts/update").mkdir(parents=True)
        for path in ["scripts/update/channel.gd","project.godot","export_presets.cfg"]:
            shutil.copy2(root/path,staging/path)
        configure(staging,["https://localhost/qa"],pub,"test-1",10,"0.9.6")
        assert "https://localhost/qa" in (staging/"scripts/update/channel.gd").read_text()
        assert "version/code=10" in (staging/"export_presets.cfg").read_text()
        for route, seq in [("older", 8), ("good", 10), ("media", 11)]:
            args = [
                "--out",
                str(serverroot / route),
                "--sequence",
                str(seq),
                "--key",
                str(private),
                "--version",
                "1.2.3",
                "--rules",
                rules,
            ]
            if route == "media":
                args += ["--assets", str(base / "assets")]
            else:
                args += [
                    "--windows",
                    str(base / "test.pck"),
                    "--android",
                    str(base / "test.apk"),
                    "--web-build",
                    str(seq),
                    "--mandatory",
                ]
            b.build(b.parse(args))
        shutil.copytree(serverroot / "good", serverroot / "broken")
        (serverroot / "broken/release.json").write_bytes(b"{}")
        chunks = json.loads((serverroot / "good/release.json").read_text())[
            "platforms"
        ]["windows"]["chunks"]
        hits = [0, 0]

        class Handler(SimpleHTTPRequestHandler):
            def __init__(self, *a, **kw):
                super().__init__(*a, directory=str(serverroot), **kw)

            def log_message(self, *a):
                pass

            def do_GET(self):
                if self.path.startswith("/broken/chunks/"):
                    return self.send_error(404)
                for i, c in enumerate(chunks):
                    if self.path.endswith(c["sha256"]):
                        hits[i] += 1
                        if i == 1 and hits[i] == 1:
                            return self.send_error(503)
                return super().do_GET()

        with ThreadingHTTPServer(("127.0.0.1", 0), Handler) as server:
            threading.Thread(target=server.serve_forever, daemon=True).start()
            env = dict(
                os.environ,
                APPDATA=str(base / "profile"),
                LOCALAPPDATA=str(base / "local"),
                XDG_DATA_HOME=str(base / "xdg"),
            )
            for var in ["APPDATA", "LOCALAPPDATA", "XDG_DATA_HOME"]:
                Path(env[var]).mkdir()
            result = subprocess.run(
                [
                    godot,
                    "--headless",
                    "--path",
                    str(root),
                    "--script",
                    "res://tests/test_version_client.gd",
                    "--",
                    f"http://127.0.0.1:{server.server_port}",
                    str(pub),
                    "--mobile-preview",
                ],
                env=env,
                timeout=70,
            )
            server.shutdown()
            print("chunk GET counts", hits)
            assert result.returncode == 0 and hits == [1, 2]


if __name__ == "__main__":
    test(sys.argv[1])
