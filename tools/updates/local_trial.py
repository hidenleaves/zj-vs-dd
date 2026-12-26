"""Run only on loopback with an ephemeral release key and isolated user profile."""

from pathlib import Path
import json, os, re, tempfile, threading, subprocess, sys, shutil
from http.server import SimpleHTTPRequestHandler, ThreadingHTTPServer
from cryptography.hazmat.primitives.asymmetric import rsa
from cryptography.hazmat.primitives import serialization
from PIL import Image
import build_release as b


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
                ],
                env=env,
                timeout=70,
            )
            server.shutdown()
            print("chunk GET counts", hits)
            assert result.returncode == 0 and hits == [1, 2]


if __name__ == "__main__":
    test(sys.argv[1])
