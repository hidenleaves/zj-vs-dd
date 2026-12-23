"""Offline integration: python -m unittest discover -s tools/updates -v."""

import contextlib
import hashlib
import io
import json
import os
from pathlib import Path
import tempfile
import unittest
from unittest import mock
import wave
import zipfile
from cryptography.exceptions import InvalidSignature
from cryptography.hazmat.primitives import hashes, serialization
from cryptography.hazmat.primitives.asymmetric import padding, rsa
from PIL import Image
import build_release as br
import package_release as bundle


class ReleaseTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.key = rsa.generate_private_key(public_exponent=65537, key_size=2048)

    def setUp(self):
        tmp = tempfile.TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        self.temp = Path(tmp.name)
        self.pem = self.temp / "private.pem"
        self.pem.write_bytes(
            self.key.private_bytes(
                serialization.Encoding.PEM,
                serialization.PrivateFormat.PKCS8,
                serialization.NoEncryption(),
            )
        )
        self.out = self.temp / "dist"
        self.source = self.temp / "media"
        self.source.mkdir()
        self.pck = self.temp / "demo.pck"
        self.apk = self.temp / "demo.apk"
        self.apk.write_bytes(b"APK test payload")
        self.pck.write_bytes(
            b"a" * br.BLOCK + b"b" * br.BLOCK + b"a" * br.BLOCK + b"end"
        )
        self.env = mock.patch.dict(os.environ, {"ZJDD_SIGN_PASSWORD": ""})
        self.env.start()
        self.addCleanup(self.env.stop)

    def build(self, *args, seq=1):
        cmd = [
            "--key",
            self.pem,
            "--out",
            self.out,
            "--sequence",
            seq,
            "--version",
            "1.2.3",
            "--rules",
            "battle-demo",
            *args,
        ]
        return br.build(br.parse(list(map(str, cmd))))

    def verify(self):
        body = (self.out / "release.json").read_bytes()
        sig = (self.out / "release.json.sig").read_bytes()
        self.assertEqual(len(sig), 256)
        self.key.public_key().verify(sig, body, padding.PKCS1v15(), hashes.SHA256())
        with self.assertRaises(InvalidSignature):
            self.key.public_key().verify(
                sig, body + b" ", padding.PKCS1v15(), hashes.SHA256()
            )
        return json.loads(body)

    def unpack(self, part):
        data = bytearray()
        for chunk in part["chunks"]:
            piece = (self.out / "chunks" / chunk["sha256"]).read_bytes()
            self.assertLessEqual(len(piece), 2 * 1024**2)
            self.assertEqual(len(piece), chunk["size"])
            self.assertEqual(hashlib.sha256(piece).hexdigest(), chunk["sha256"])
            data.extend(piece)
        self.assertEqual(hashlib.sha256(data).hexdigest(), part["sha256"])
        self.assertEqual(len(data), part["size"])
        return bytes(data)

    def test_all_platforms_and_signature(self):
        self.build(
            "--android",
            self.apk,
            "--android-build",
            42,
            "--windows",
            self.pck,
            "--web-build",
            11,
            "--mandatory",
            "--announcement",
            "修复联机",
        )
        m = self.verify()
        self.assertEqual((m["lobby"], m["direct"]), br.protocols())
        self.assertEqual(m["announcement"], "修复联机")
        self.assertTrue(m["mandatory"])
        p = m["platforms"]
        self.assertEqual(p["web"], {"kind": "reload", "build": 11})
        self.assertEqual(p["android"]["build"], 42)
        self.assertEqual(self.unpack(p["windows"]), self.pck.read_bytes())
        self.assertEqual(self.unpack(p["android"]), self.apk.read_bytes())

    def test_incremental_deduplication_repair_and_rollback(self):
        stats = self.build("--windows", self.pck)
        self.assertEqual(stats["new"], 3)
        self.assertEqual(stats["reused"], 1)
        self.assertEqual(self.build("--windows", self.pck)["new_bytes"], 0)
        with self.pck.open("r+b") as f:
            f.seek(br.BLOCK + 123)
            f.write(b"c")
        stats = self.build("--windows", self.pck, seq=2)
        self.assertEqual(stats, {"new": 1, "reused": 3, "new_bytes": br.BLOCK})
        p = self.verify()["platforms"]["windows"]
        self.assertEqual(self.unpack(p), self.pck.read_bytes())
        (self.out / "chunks" / p["chunks"][0]["sha256"]).write_bytes(b"bad")
        self.assertEqual(self.build("--windows", self.pck, seq=2)["new"], 1)
        with self.assertRaises(ValueError):
            self.build("--web-build", 4)
        self.assertEqual(self.verify()["sequence"], 2)

    def test_partial_and_encrypted_pem(self):
        self.pem.write_bytes(
            self.key.private_bytes(
                serialization.Encoding.PEM,
                serialization.PrivateFormat.PKCS8,
                serialization.BestAvailableEncryption(b"temporary-test"),
            )
        )
        with mock.patch.dict(os.environ, {"ZJDD_SIGN_PASSWORD": "temporary-test"}):
            self.build("--web-build", 3)
        self.assertEqual(
            self.verify()["platforms"], {"web": {"kind": "reload", "build": 3}}
        )

    def assemble(self, out, *args, seq=1):
        cmd = [
            "--key",
            self.pem,
            "--out",
            out,
            "--sequence",
            seq,
            "--version",
            "1.2.3",
            *args,
        ]
        return bundle.assemble(bundle.parse(list(map(str, cmd))))

    def test_bundle_incremental_and_failure_isolation(self):
        self.pck.write_bytes(b"GDPC" + b"x" * br.BLOCK)
        web = self.temp / "web.zip"
        with zipfile.ZipFile(web, "w") as z:
            z.writestr("index.html", '<script src="index.js"></script>')
            for ext in ("pck", "js", "wasm"):
                z.writestr("index." + ext, b"sample")
        initial = self.assemble(self.out, "--windows-pck", self.pck, "--web-zip", web)
        self.assertEqual(initial["new"], 2)
        self.assertEqual(self.verify()["platforms"]["web"]["build"], 1)
        self.assertEqual((self.out / "web.zip").read_bytes(), web.read_bytes())
        protected = (self.out / "release.json").read_bytes()
        with self.assertRaises(FileExistsError):
            self.assemble(self.out, "--web-zip", web)
        bad = self.temp / "bad"
        with zipfile.ZipFile(web, "a") as z:
            z.writestr("../bad.js", b"invalid")
        with self.assertRaises(ValueError):
            self.assemble(bad, "--web-zip", web)
        with (
            mock.patch.object(br, "replace", side_effect=OSError("full disk")),
            self.assertRaises(OSError),
        ):
            self.assemble(bad, "--windows-pck", self.pck)
        self.assertFalse(bad.exists())
        self.assertEqual(protected, (self.out / "release.json").read_bytes())
        next_out = self.temp / "next"
        result = self.assemble(
            next_out, "--previous", self.out, "--windows-pck", self.pck, seq=2
        )
        self.assertEqual(result["new_bytes"], 0)
        self.assertEqual(result["reused"], 2)
        self.assertEqual(len(list((next_out / "chunks").iterdir())), 2)
        (self.out / "release.json").write_bytes(protected + b" ")
        with self.assertRaises(InvalidSignature):
            self.assemble(bad, "--previous", self.out, "--windows-pck", self.pck, seq=3)
        self.assertFalse(bad.exists())

    def test_web_loader_hash(self):
        data = b"compressed"
        h = hashlib.sha256(data).hexdigest()[:32]
        chunks = [[h, len(data), 22]]
        js = (
            "const files = "
            + json.dumps({"index.pck": chunks, "index.wasm": chunks})
            + ";"
        ).encode()
        name = "game-" + hashlib.sha256(js).hexdigest()[:20] + ".js"
        for corrupt in (False, True):
            path = self.temp / "web.zip"
            with zipfile.ZipFile(path, "w") as z:
                z.writestr("index.html", f'<script src="{name}"></script>')
                z.writestr(name, js)
                z.writestr(h + ".bin", data if not corrupt else b"oops")
            if corrupt:
                with self.assertRaises(ValueError):
                    bundle.check_web(path)
            else:
                bundle.check_web(path)

    def test_release_apk_needs_pin(self):
        with self.assertRaisesRegex(ValueError, "android-cert"):
            self.assemble(self.out, "--android-release", self.apk, "--android-build", 8)
        self.assertFalse(self.out.exists())

    def test_key_location(self):
        with self.assertRaises(ValueError):
            self.build("--web-build", 2, "--out", self.temp)

    def test_deterministic_assets(self):
        sub = self.source / "ui"
        sub.mkdir()
        for ext in ("png", "webp"):
            Image.new("RGB", (12, 9), "teal").save(sub / f"picture.{ext}")
        with wave.open(str(sub / "chime.wav"), "wb") as w:
            w.setparams((1, 2, 8000, 0, "NONE", ""))
            w.writeframes(bytes(200))
        (sub / "water.ogg").write_bytes(
            (br.ROOT / "assets/audio/ambience/altar.ogg").read_bytes()
        )
        self.build("--assets", self.source)
        m = self.verify()
        self.assertEqual(m["platforms"], {})
        self.assertEqual(m["assets"]["kind"], "pack")
        with zipfile.ZipFile(io.BytesIO(self.unpack(m["assets"]))) as z:
            self.assertEqual(
                z.namelist(), sorted("assets/ui/" + p.name for p in sub.iterdir())
            )
            for name in z.namelist():
                self.assertEqual(z.read(name), (sub / Path(name).name).read_bytes())
        self.assertEqual(self.build("--assets", self.source)["new_bytes"], 0)

    def test_unsafe_or_fake_media(self):
        for file in (
            "cmd.gd",
            "cmd.gdc",
            "data.zip",
            "file.png",
            "file.ogg",
            "file.wav",
            "file.webp",
            ".hidden.png",
        ):
            path = self.source / file
            path.write_bytes(b"extends Node")
            with self.subTest(file=file), self.assertRaises(ValueError):
                br.asset_zip(self.source, io.BytesIO())
            path.unlink()
        self.assertFalse((self.out / "release.json").exists())

    def test_duplicates(self):
        for name in ("\u00e9.png", "e\u0301.png"):
            Image.new("RGB", (1, 1)).save(self.source / name)
        if len(list(self.source.iterdir())) < 2:
            self.skipTest("Filesystem normalizes filenames")
        with self.assertRaisesRegex(ValueError, "Duplicate"):
            br.asset_zip(self.source, io.BytesIO())

    def test_limits(self):
        for i in range(2):
            Image.new("RGB", (1, 1)).save(self.source / f"{i}.png")
        for field in ("MAX_FILE", "MAX_TOTAL", "MAX_COUNT"):
            with (
                mock.patch.object(br, field, 1),
                self.assertRaisesRegex(ValueError, "size/count"),
            ):
                br.asset_zip(self.source, io.BytesIO())

    def test_policy_limits(self):
        for args in [
            [],
            ["--web-build", "0"],
            ["--web-build", "2147483648"],
            ["--web-build", "1", "--announcement", "a" * 1025],
            ["--web-build", "1", "--rules", ""],
            ["--windows-build", "1"],
        ]:
            with (
                contextlib.redirect_stderr(io.StringIO()),
                self.assertRaises(SystemExit),
            ):
                self.build(*args)


if __name__ == "__main__":
    unittest.main()
