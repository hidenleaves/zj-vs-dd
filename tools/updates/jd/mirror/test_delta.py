"""Offline fake-feed tests. Run python -B -m unittest discover -s tools/updates/jd/mirror."""
from contextlib import ExitStack
import copy
import hashlib
import io
import wave
import zipfile
import json
import os
from pathlib import Path
import subprocess
import sys
import tempfile
import unittest
from unittest.mock import patch

from cryptography.hazmat.primitives import hashes, serialization
from cryptography.hazmat.primitives.asymmetric import padding, rsa

import mirror


def sha(data):
    return hashlib.sha256(data).hexdigest()


class TestDelta(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.signer = rsa.generate_private_key(public_exponent=65537, key_size=2048)
        cls.key = cls.signer.public_key()

    def setUp(self):
        stack = ExitStack()
        self.addCleanup(stack.close)
        base = Path(stack.enter_context(tempfile.TemporaryDirectory())).resolve()
        self.source = base / "release"
        self.root = base / "mirror"
        self.root.mkdir()
        self.cache = self.source / "chunks"
        self.cache.mkdir(parents=True)
        self.public = base / "test.pem"
        self.public.write_bytes(self.key.public_bytes(
            serialization.Encoding.PEM, serialization.PublicFormat.SubjectPublicKeyInfo))
        if os.name == "nt":
            # Windows CI need not hold symlink creation rights.
            current = self.root / "current"
            original = os.readlink
            stack.enter_context(patch.object(mirror, "sync_dir", lambda _: None))
            stack.enter_context(patch.object(mirror, "switch", lambda _, n: current.write_text(f"versions/{n}")))
            stack.enter_context(patch.object(os, "readlink", lambda p: current.read_text()
                                             if p == current else original(p)))
        self.apk = self.artifact("apk", [b"first" * 40, b"second" * 60])
        self.plan = dict(schema=1, mandatory=False, sequence=15, lobby=33, direct=35,
                         version="0.7.4", rules="test", platforms=dict(android=self.apk))

    def artifact(self, kind, parts):
        chunks = []
        for part in parts:
            (self.cache / sha(part)).write_bytes(part)
            chunks.append(dict(sha256=sha(part), size=len(part)))
        whole = b"".join(parts)
        return dict(kind=kind, build=15, sha256=sha(whole), size=len(whole), chunks=chunks)

    def delta(self, n):
        return dict(self.artifact("apk_delta", [b"ZJDELTA1", bytes([n])]),
                    format=1, base_build=n, base_sha256=sha(bytes([n])), base_size=500)

    def sign(self):
        raw = json.dumps(self.plan).encode()
        sig = self.signer.sign(raw, padding.PKCS1v15(), hashes.SHA256())
        (self.source / "release.json").write_bytes(raw)
        (self.source / "release.json.sig").write_bytes(sig)
        return raw, sig

    def preflight(self):
        return subprocess.run([sys.executable, "-B", Path(__file__).resolve().parents[1] / "verify-release.py",
                               self.source, self.public], capture_output=True)

    def test_legacy_then_atomic_delta_switch(self):
        self.sign()
        self.assertEqual(self.preflight().returncode, 0)
        mirror.mirror(self.root, self.key, self.source)
        self.plan["sequence"] += 1
        self.apk["deltas"] = [self.delta(13), self.delta(14)]
        raw, _ = self.sign()
        self.assertEqual(self.preflight().returncode, 0)
        # Mirror only missing data from an upload or GitHub. A broken last patch
        # must not change current, even if the full APK is already available.
        damaged = self.cache / sha(bytes([14]))
        damaged.write_bytes(b"x")
        self.assertNotEqual(self.preflight().returncode, 0)
        with self.assertRaises(ValueError):
            mirror.mirror(self.root, self.key, self.source)
        self.assertEqual(os.readlink(self.root / "current"), "versions/15")
        self.assertFalse((self.root / "versions/16").exists())
        damaged.write_bytes(bytes([14]))
        for item in self.apk["chunks"]:
            (self.cache / item["sha256"]).unlink()
        mirror.mirror(self.root, self.key, self.source)
        self.assertEqual(os.readlink(self.root / "current"), "versions/16")
        self.assertEqual((self.root / "versions/16/release.json").read_bytes(), raw)
        self.assertTrue(mirror.valid_apk(self.root / "versions/16/app.apk", self.apk))
        self.assertEqual(len(list((self.root / "chunks").iterdir())), 5)
        # GitHub source mode, using a stub so no network access is needed.
        (self.root / "chunks" / damaged.name).write_bytes(b"x")
        fetched = []
        def origin(folder, name, limit):
            self.assertIsNone(folder)
            fetched.append(name)
            return mirror.contents(self.source / name, limit)
        with patch.object(mirror, "read_origin", origin):
            mirror.mirror(self.root, self.key, None)
        self.assertEqual(fetched, ["release.json", "chunks/" + damaged.name])

    def test_remote_reuse_requires_identical_bytes_and_valid_signature(self):
        self.apk["deltas"] = [self.delta(14)]
        _, old_signature = self.sign()
        mirror.mirror(self.root, self.key, self.source)
        reads = []

        def fetch(folder, name, limit):
            self.assertIsNone(folder)
            reads.append(name)
            return mirror.contents(self.source / name, limit)

        with patch.object(mirror, "read_origin", fetch):
            mirror.mirror(self.root, self.key, None)
            self.assertEqual(reads, ["release.json"])
            self.plan["sequence"] += 1
            self.sign()
            (self.source / "release.json.sig").write_bytes(old_signature)
            with self.assertRaises(mirror.InvalidSignature):
                mirror.mirror(self.root, self.key, None)
            self.assertEqual(reads[-2:], ["release.json", "release.json.sig"])
            self.assertEqual(os.readlink(self.root / "current"), "versions/15")
            self.sign()
            mirror.mirror(self.root, self.key, None)
            self.assertEqual(os.readlink(self.root / "current"), "versions/16")
            (self.root / "versions/16/release.json.sig").write_bytes(old_signature)
            with self.assertRaises(mirror.InvalidSignature):
                mirror.mirror(self.root, self.key, None)

    def test_bad_aggregate_hash(self):
        self.apk["deltas"] = [dict(self.delta(14), sha256="0" * 64)]
        self.sign()
        self.assertNotEqual(self.preflight().returncode, 0)
        with self.assertRaisesRegex(ValueError, "apk_delta hash mismatch"):
            mirror.mirror(self.root, self.key, self.source)
        self.assertFalse((self.root / "current").exists())

    def test_metadata_timeout_switches_host_but_chunks_keep_raw_origin(self):
        for name in ("release.json", "release.json.sig", "chunks/" + "a" * 64):
            with self.subTest(name=name), patch.object(mirror.time, "sleep"), \
                    patch.object(mirror.urllib.request, "build_opener") as factory:
                op = factory.return_value.open
                response = factory.return_value
                response.__enter__.return_value.status = 200
                response.__enter__.return_value.read.return_value = b"payload"
                op.side_effect = [TimeoutError(), response]
                self.assertEqual(mirror.read_origin(None, name, 128), b"payload")
                first, retry = (call.args[0] for call in op.call_args_list)
                self.assertEqual(first.full_url, mirror.ORIGIN + name)
                if name.startswith("chunks/"):
                    self.assertEqual(retry.full_url, first.full_url)
                else:
                    self.assertEqual(retry.full_url, mirror.METADATA_API + name + "?ref=android-updates")
                    self.assertEqual(retry.get_header("Accept"), "application/vnd.github.raw+json")

    def test_descriptor_limits(self):
        delta = self.delta(14)
        self.apk["deltas"] = [self.delta(i) for i in range(10, 15)]
        mirror.verify(self.key, *self.sign())
        cases = [None, self.apk["deltas"] + [self.delta(9)], [delta, delta],
                 [delta, dict(self.delta(13), base_sha256=delta["base_sha256"])]]
        for fields in (dict(format=2), dict(format=True), dict(kind="apk"), dict(base_build=15),
                       dict(build=14), dict(base_sha256="../bad"), dict(base_size=0),
                       dict(base_size=mirror.APK_LIMIT + 1), dict(size=mirror.DELTA_LIMIT + 1),
                       dict(size=self.apk["size"]), dict(chunks=[]), dict(size=10)):
            cases.append([dict(delta, **fields)])
        conflict = copy.deepcopy(delta)
        conflict["chunks"][0]["sha256"] = self.apk["chunks"][0]["sha256"]
        cases.append([conflict])
        for i, value in enumerate(cases):
            with self.subTest(case=i), self.assertRaises(ValueError):
                self.apk["deltas"] = value
                mirror.verify(self.key, *self.sign())

    def pack(self, sequence, entries=None):
        if entries is None:
            audio = io.BytesIO()
            with wave.open(audio, 'wb') as f:
                f.setparams((1, 1, 8000, 0, 'NONE', 'not compressed'))
                f.writeframes(bytes(range(128)))
            entries = [("assets/audio/strike.wav", audio.getvalue())]
        body = io.BytesIO()
        with zipfile.ZipFile(body, "w", zipfile.ZIP_DEFLATED) as z:
            for name, payload in entries:
                z.writestr(name, payload)
        data = body.getvalue()
        media = self.artifact("pack", [data[:9], data[9:]])
        media.update(base_build=self.apk["build"], build=sequence)
        self.plan.update(sequence=sequence, assets=media)
        return media

    def test_hotfix_keeps_apk_and_patches_then_empty_pack_and_new_apk(self):
        self.apk["deltas"] = [self.delta(13), self.delta(14)]
        self.sign()
        mirror.mirror(self.root, self.key, self.source)
        old = self.root / "versions/15/app.apk"
        media = self.pack(16)
        self.sign()
        self.assertEqual(self.preflight().returncode, 0)
        # JD only receives new chunks. Existing Android artifacts stay available.
        for art in (self.apk, *self.apk["deltas"]):
            for chunk in art["chunks"]:
                (self.cache / chunk["sha256"]).unlink(missing_ok=True)
        with patch.object(mirror.os, "link", wraps=os.link) as link:
            mirror.mirror(self.root, self.key, self.source)
        link.assert_called_once()
        new = self.root / "versions/16/app.apk"
        self.assertTrue(mirror.valid_apk(new, self.apk))
        if os.name != "nt":  # Windows CI sandboxes can deny hard links.
            self.assertTrue(old.samefile(new))
        self.assertEqual(os.readlink(self.root / "current"), "versions/16")
        for item in mirror.artifacts(self.plan):
            mirror.check_artifact(self.root / "chunks", item)

        self.pack(17, [])
        self.sign()
        with patch.object(mirror.os, "link", side_effect=OSError("simulated fallback")):
            mirror.mirror(self.root, self.key, self.source)
        self.assertEqual(os.readlink(self.root / "current"), "versions/17")
        self.assertTrue(mirror.valid_apk(self.root / "versions/17/app.apk", self.apk))
        # Older releases can still access their cached overlay.
        mirror.check_media(self.root / "chunks", media)

        self.plan.pop("assets")
        self.plan["sequence"] = 18
        self.apk = dict(self.artifact("apk", [b"new binary" * 10]), build=16)
        self.plan["platforms"]["android"] = self.apk
        self.sign()
        mirror.mirror(self.root, self.key, self.source)
        self.assertEqual(os.readlink(self.root / "current"), "versions/18")
        self.assertTrue(mirror.valid_apk(self.root / "versions/18/app.apk", self.apk))

    def test_reject_wrong_hotfix_target_protocol_or_rollback(self):
        media = self.pack(16)
        for bad in (None, dict(media, build=15), dict(media, base_build=14),
                    dict(media, base_build=True), dict(media, build=17),
                    dict(media, kind="apk"), dict(media, size=mirror.PACK_LIMIT + 1)):
            with self.subTest(bad=bad), self.assertRaises(ValueError):
                self.plan["assets"] = bad
                mirror.verify(self.key, *self.sign())
        self.plan["assets"] = media
        self.sign()
        mirror.mirror(self.root, self.key, self.source)
        self.pack(17)
        for field, value in [("rules", "other"), ("lobby", 34), ("direct", 36)]:
            saved = self.plan[field]
            self.plan[field] = value
            self.sign()
            with self.assertRaisesRegex(ValueError, "compatibility"):
                mirror.mirror(self.root, self.key, self.source)
            self.plan[field] = saved
        self.plan.pop("assets")
        self.sign()
        with self.assertRaisesRegex(ValueError, "empty media zip"):
            mirror.mirror(self.root, self.key, self.source)
        self.plan["platforms"]["android"] = self.artifact("apk", [b"replacement"])
        self.sign()
        with self.assertRaisesRegex(ValueError, "without build bump"):
            mirror.mirror(self.root, self.key, self.source)
        self.assertEqual(os.readlink(self.root / "current"), "versions/16")

    def test_bad_media_chunk_digest_crc_and_unsafe_assets_do_not_activate(self):
        self.sign()
        mirror.mirror(self.root, self.key, self.source)
        media = self.pack(16)
        self.sign()
        bad = self.cache / media["chunks"][-1]["sha256"]
        original = bad.read_bytes()
        bad.write_bytes(b"?" * len(original))
        self.assertNotEqual(self.preflight().returncode, 0)
        with self.assertRaisesRegex(ValueError, "bad block"):
            mirror.mirror(self.root, self.key, self.source)
        bad.write_bytes(original)
        media["sha256"] = "0" * 64
        self.sign()
        with self.assertRaisesRegex(ValueError, "pack hash mismatch"):
            mirror.mirror(self.root, self.key, self.source)
        broken = bytearray((self.cache / media["chunks"][0]["sha256"]).read_bytes() + original)
        broken[broken.index(b"PK\x01\x02") + 16] ^= 1  # central-directory CRC
        self.plan["assets"] = dict(self.artifact("pack", [broken]), build=16, base_build=15)
        self.sign()
        with self.assertRaisesRegex(ValueError, "invalid media archive"):
            mirror.mirror(self.root, self.key, self.source)
        png = b"\x89PNG\r\n\x1a\n"
        for entries in [[("assets/../bad.png", png)], [("assets/file.gd", png)],
                        [("assets/a.png", png), ("assets/A.png", png)],
                        [("assets/a.png", b"not a PNG")], [("outside/item.png", png)]]:
            self.pack(16, entries)
            self.sign()
            with self.subTest(entries=entries), self.assertRaises(ValueError):
                mirror.mirror(self.root, self.key, self.source)
        self.assertEqual(os.readlink(self.root / "current"), "versions/15")
        self.assertFalse((self.root / "versions/16").exists())

    def test_signed_media_repair_from_github(self):
        pack = self.pack(16)
        self.sign()
        mirror.mirror(self.root, self.key, self.source)
        name = "chunks/" + pack["chunks"][1]["sha256"]
        (self.root / name).write_bytes(b"corrupt cache")
        fetched = []
        def origin(folder, path, limit):
            fetched.append(path)
            return mirror.contents(self.source / path, limit)
        with patch.object(mirror, "read_origin", origin):
            mirror.mirror(self.root, self.key, None)
        self.assertEqual(fetched, ["release.json", name])
        mirror.check_media(self.root / "chunks", pack)
