"""Offline APK-delta codec and publishing tests. Use ephemeral manifests only."""

import hashlib
import io
import json
import os
from pathlib import Path
import random
import struct
import tempfile
import unittest
from unittest import mock
import zipfile
import zlib

from cryptography.exceptions import InvalidSignature
from cryptography.hazmat.primitives import hashes, serialization
from cryptography.hazmat.primitives.asymmetric import padding, rsa

import apk_delta as delta
import build_release as release
import package_release as bundle


def fake_apk(path, change, shared):
    with zipfile.ZipFile(path, "w") as z:
        z.writestr(zipfile.ZipInfo("new.bin"), change)
        z.writestr(
            zipfile.ZipInfo("unchanged.ogg"), shared, compress_type=zipfile.ZIP_DEFLATED
        )
        z.writestr(zipfile.ZipInfo("tiny"), b"end")
        z.comment = b"directory comment"


class DeltaTests(unittest.TestCase):
    def setUp(self):
        root = tempfile.TemporaryDirectory()
        self.addCleanup(root.cleanup)
        self.base = Path(root.name) / "old.apk"
        self.target = Path(root.name) / "new.apk"
        fake_apk(self.base, b"base", b"old" * 200)
        self.patch = io.BytesIO()

    def test_bad_frame_or_instruction(self):
        header = struct.pack("<II", 0, delta.PACKED + 1)
        cases = [b"bad", delta.MAGIC + header, delta.MAGIC + b"\x01"]
        for payload in [
            b"C" + struct.pack("<II", 0, 0),
            b"C" + struct.pack("<II", 0xFFFFFFFF, 1),
            b"L" + struct.pack("<I", 3) + b"x",
            b"C\x00",
            b"?",
        ]:
            packed = zlib.compress(payload)
            cases.append(
                delta.MAGIC + struct.pack("<II", len(payload), len(packed)) + packed
            )
        for stream in cases:
            with self.subTest(data=stream), self.assertRaises(ValueError):
                delta.verify(self.base, io.BytesIO(stream), 3, "0" * 64)

    def test_unhelpful_patch_suppressed(self):
        fake_apk(self.target, os.urandom(2048), os.urandom(4096))
        with mock.patch.object(delta, "LIMIT", 100):
            self.assertFalse(delta.create(self.base, self.target, self.patch))
        self.assertEqual(self.patch.getvalue(), b"")

    def test_replay_requires_exact_size_and_hash(self):
        shared = random.Random(17).randbytes(65536)
        fake_apk(self.base, b"old", shared)
        fake_apk(self.target, b"new" * 128, shared)
        self.assertTrue(delta.create(self.base, self.target, self.patch))
        expected = hashlib.sha256(self.target.read_bytes()).hexdigest()
        size = self.target.stat().st_size
        delta.verify(self.base, self.patch, size, expected)
        for length, digest in [
            (size - 1, expected),
            (size + 1, expected),
            (size, "0" * 64),
        ]:
            with self.subTest(length=length), self.assertRaises(ValueError):
                delta.verify(self.base, self.patch, length, digest)
        with self.assertRaises(ValueError):
            delta.verify(
                self.base, io.BytesIO(self.patch.getvalue()[:-1]), size, expected
            )


class SignedHistoryTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.key = rsa.generate_private_key(public_exponent=65537, key_size=2048)

    def setUp(self):
        tmp = tempfile.TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        self.root = Path(tmp.name)
        self.key_path = self.root / "test.pem"
        self.key_path.write_bytes(
            self.key.private_bytes(
                serialization.Encoding.PEM,
                serialization.PrivateFormat.PKCS8,
                serialization.NoEncryption(),
            )
        )
        self.shared = random.Random(42).randbytes(8192)
        self.apks = {}
        env = mock.patch.dict(os.environ, {"ZJDD_SIGN_PASSWORD": ""})
        env.start()
        self.addCleanup(env.stop)

    def publish(self, out, build, *opts, literal=None, sequence=None):
        apk = self.root / f"candidate-{build}.apk"
        fake_apk(
            apk, literal if literal is not None else bytes([build]) * build, self.shared
        )
        self.apks[build] = apk
        argv = [
            "--out",
            out,
            "--key",
            self.key_path,
            "--sequence",
            sequence or build,
            "--version",
            f"0.0.{build}",
            "--android-debug",
            apk,
            "--android-build",
            build,
            *opts,
        ]
        # These are synthetic APK containers, not installable debug builds.
        with mock.patch.object(bundle, "verify_apk"):
            bundle.assemble(bundle.parse(list(map(str, argv))))
        raw = (out / "release.json").read_bytes()
        self.key.public_key().verify(
            (out / "release.json.sig").read_bytes(),
            raw,
            padding.PKCS1v15(),
            hashes.SHA256(),
        )
        return json.loads(raw)["platforms"]["android"]

    def test_automatic_latest_five_direct_upgrades(self):
        for nested in (False, True):
            with self.subTest(nested=nested):
                # Folder numbering may lag behind the actual signed build.
                folders = [self.root / str(nested) / str(i) for i in range(1, 8)]
                if nested:
                    folders = [d / "release" for d in folders]
                first = self.publish(folders[0], 2)
                self.assertNotIn("deltas", first)
                for i in range(1, 6):
                    self.publish(folders[i], i + 2)
                last = self.publish(folders[6], 8, "--previous", folders[5])
                self.assertEqual(
                    [p["base_build"] for p in last["deltas"]], [7, 6, 5, 4, 3]
                )
                for part in last["deltas"]:
                    source = self.apks[part["base_build"]]
                    self.assertEqual(part["build"], 8)
                    self.assertEqual(part["kind"], "apk_delta")
                    self.assertEqual(part["format"], 1)
                    self.assertEqual(
                        part["base_sha256"],
                        hashlib.sha256(source.read_bytes()).hexdigest(),
                    )
                    self.assertEqual(part["base_size"], source.stat().st_size)
                    stream = self.read_patch(folders[-1], part)
                    delta.verify(source, stream, last["size"], last["sha256"])

    def read_patch(self, out, part):
        data = bytearray()
        for piece in part["chunks"]:
            block = (out / "chunks" / piece["sha256"]).read_bytes()
            self.assertEqual(len(block), piece["size"])
            self.assertLessEqual(len(block), release.BLOCK)
            self.assertEqual(hashlib.sha256(block).hexdigest(), piece["sha256"])
            data.extend(block)
        self.assertEqual(len(data), part["size"])
        self.assertEqual(hashlib.sha256(data).hexdigest(), part["sha256"])
        self.assertTrue(data.startswith(b"ZJDELTA1"))
        return io.BytesIO(data)

    def test_multipart_literal_and_shifted_apk_entry(self):
        prior = self.root / "old"
        info = self.publish(prior, 1)
        here = self.root / "new"
        literal = random.Random(77).randbytes(release.BLOCK + 10000)
        next_info = self.publish(here, 2, "--previous", prior, literal=literal)
        self.assertEqual(len(next_info["deltas"]), 1)
        part = next_info["deltas"][0]
        self.assertEqual(len(part["chunks"]), 2)
        self.assertEqual(part["base_sha256"], info["sha256"])
        self.assertLess(part["size"], next_info["size"])
        delta.verify(
            self.apks[1],
            self.read_patch(here, part),
            next_info["size"],
            next_info["sha256"],
        )

    def test_local_sidecar_and_explicit_history(self):
        prior = self.root / "old"
        older = self.publish(prior, 1)
        (prior / "ZJ-VS-DD.apk").write_bytes(self.apks[1].read_bytes())
        (prior / "chunks" / older["chunks"][0]["sha256"]).unlink()
        other = self.root / "other"
        self.publish(other, 2)
        info = self.publish(
            self.root / "next",
            3,
            "--previous",
            other,
            "--android-history",
            prior,
            "--android-history",
            prior,
        )
        self.assertEqual([p["base_build"] for p in info["deltas"]], [2, 1])

    def test_invalid_history_or_tampering_cannot_publish(self):
        prior = self.root / "old"
        older = self.publish(prior, 1)
        out = self.root / "untrusted"
        with self.assertRaisesRegex(ValueError, "Increase Android build"):
            self.publish(out, 1, "--previous", prior, sequence=2, literal=b"changed")
        with mock.patch.object(delta, "verify", side_effect=ValueError("bad replay")):
            with self.assertRaisesRegex(ValueError, "bad replay"):
                self.publish(out, 2, "--previous", prior)
        self.assertFalse(out.exists())
        block = prior / "chunks" / older["chunks"][0]["sha256"]
        block.write_bytes(b"!" * block.stat().st_size)
        with self.assertRaisesRegex(ValueError, "Corrupt base chunk"):
            self.publish(out, 2, "--android-history", prior)
        self.assertFalse(out.exists())
        (prior / "release.json").write_bytes(b"{}")
        with self.assertRaises(InvalidSignature):
            self.publish(out, 2, "--android-history", prior)
        self.assertFalse(out.exists())

    def test_large_delta_falls_back_to_normal_apk(self):
        prior = self.root / "old"
        self.publish(prior, 1)
        out = self.root / "next"
        with mock.patch.object(delta, "LIMIT", 100):
            result = self.publish(out, 2, "--previous", prior)
        self.assertNotIn("deltas", result)
        self.assertEqual(
            result["sha256"], hashlib.sha256(self.apks[2].read_bytes()).hexdigest()
        )
        self.assertEqual(len(list((out / "chunks").iterdir())), 1)

    def test_republished_announcement_never_patches_an_apk_to_itself(self):
        old = self.root / "old"
        current = self.publish(old, 1)
        again = self.publish(self.root / "again", 1, "--previous", old, sequence=2)
        self.assertEqual(current, again)
        with self.assertRaisesRegex(ValueError, "Identical APK digest"):
            self.publish(
                self.root / "duplicated", 2, "--previous", old, literal=b"\x01"
            )


if __name__ == "__main__":
    unittest.main()
