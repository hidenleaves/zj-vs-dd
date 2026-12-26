"""Exercise the two update routes with disposable keys, a local Git remote and test data."""
from contextlib import ExitStack
import hashlib
from io import BytesIO
import os
from pathlib import Path
import random
import subprocess as sp
import tempfile
import unittest
from unittest.mock import patch
import zipfile

from cryptography.hazmat.primitives import serialization
from cryptography.hazmat.primitives.asymmetric import rsa
from PIL import Image

import build
import build_release
import media_release
import source
import worker


def image(color):
    b = BytesIO()
    Image.new("RGB", (32, 32), color).save(b, "PNG")
    return b.getvalue()


class HotChannel(unittest.TestCase):
    def setUp(self):
        stack = ExitStack()
        self.addCleanup(stack.close)
        self.home = Path(stack.enter_context(tempfile.TemporaryDirectory()))
        stack.enter_context(patch.dict(os.environ, GIT_CONFIG_GLOBAL=os.devnull,
                                       GIT_CONFIG_NOSYSTEM="1", GIT_ALLOW_PROTOCOL="file",
                                       ZJDD_SIGN_PASSWORD=""))
        self.archive = self.home/"channel"
        self.repo = self.home/"source"
        self.repo.mkdir()
        self.remote = str(self.home/"remote.git")
        self.git("init", "-b", "main")
        self.git("config", "user.name", "Test")
        self.git("config", "user.email", "test@example.invalid")
        self.git("config", "core.autocrlf", "false")
        self.git("init", "-q", "--bare", self.remote)
        self.git("remote", "add", "origin", self.remote)
        self.put("scripts/update/policy.gd", b"const MEDIA_FORMAT := 1\n")
        for tag in ("a", "b"):
            self.put("assets/"+tag+".png", image("red"))
            self.put("assets/"+tag+".png.import", (
                f'[remap]\nimporter="texture"\nuid="uid://{tag}"\n[deps]\n'
                f'source_file="res://assets/{tag}.png"\n[params]\n').encode())
            self.put("scripts/"+tag+".gd", f'var img=load("res://assets/{tag}.png")\n'.encode())
        self.base = self.push()
        key = rsa.generate_private_key(public_exponent=65537, key_size=2048)
        self.key = self.home/"test.pem"
        self.key.write_bytes(key.private_bytes(serialization.Encoding.PEM,
                             serialization.PrivateFormat.PKCS8, serialization.NoEncryption()))
        pub = key.public_key().public_bytes(serialization.Encoding.PEM,
                                           serialization.PublicFormat.SubjectPublicKeyInfo)
        (self.home/"public.pem").write_bytes(pub)
        self.cfg = dict(repo=self.repo, backup=self.repo, git="git", remote=self.remote,
                        base=self.base, delta=self.base, sign=self.home, channel=self.archive,
                        pub=hashlib.sha256(pub).hexdigest(), python="python", pwsh="pwsh")
        self.data = random.Random(13).randbytes(262144)
        self.package(21, "0.7.10", self.data)
        self.state = dict(source=self.base, live=21, seen=source.tips(self.cfg),
                          fingerprint=source.fingerprint(source.tree(self.cfg, self.base)))
        self.initial = self.current()
        self.sign = stack.enter_context(patch("build.run", side_effect=self.local_signer))
        stack.enter_context(patch("worker.current_jd", return_value=True))
        stack.enter_context(patch("worker.upload"))
        stack.enter_context(patch("worker.backup.publish", return_value="git-backup"))

    def put(self, name, payload):
        path = self.repo/name
        path.parent.mkdir(parents=True, exist_ok=True)
        path.write_bytes(payload)

    def git(self, *args):
        return sp.check_output(["git", "-C", self.repo, *args]).decode().strip()

    def push(self):
        self.git("add", ".")
        self.git("commit", "-qm", "fixture")
        self.git("push", "-q", "origin", "main")
        return self.git("rev-parse", "HEAD")

    def package(self, seq, version, data, previous=None):
        dest = self.archive/str(seq)/"release"
        apk = self.home/"fixture.apk"
        with zipfile.ZipFile(apk, "w") as zipped:
            zipped.writestr("assets/unchanged.bin", data[:262144])
            zipped.writestr("assets/config", data[262144:])
        args = build_release.parse(["--key", str(self.key), "--out", str(dest),
                                    "--sequence", str(seq), "--mandatory", "--android", str(apk),
                                    "--version", version, "--rules", "trial"])
        with patch("build_release.protocols", return_value=(41,43)):
            build_release.build(args, previous=previous)

    def local_signer(self, *cmd):
        def get(k):
            return cmd[cmd.index(k) + 1]
        self.assertEqual(get("-SignDir"), self.home)
        self.assertNotIn("-Unsigned", cmd)
        media_release.sign_overlay(self.key, get("-Previous"), get("-Destination"),
                                   get("-MediaDirectory"), get("-Code"))

    def folder(self):
        return self.archive/str(self.state["live"])/"release"

    def current(self):
        return build.read_signed(self.cfg, self.folder(), full=True)

    def hot(self, seq):
        self.push()
        with patch("build.prepare", side_effect=AssertionError("unexpected APK")):
            worker.process(self.home, self.cfg, self.state)
        m = self.current()
        self.assertEqual(self.state["kind"], "media")
        self.assertEqual(self.state["apk_source"], self.base)
        self.assertEqual(m["platforms"], self.initial["platforms"])
        self.assertEqual((m["sequence"],m["assets"]["base_build"],m["assets"]["build"]), (seq,21,seq))
        payload = b"".join((self.folder()/"chunks"/c["sha256"]).read_bytes()
                           for c in m["assets"]["chunks"])
        with zipfile.ZipFile(BytesIO(payload)) as z:
            return {name:z.read(name) for name in z.namelist()}

    def test_skip_revert_then_delta(self):
        self.put("assets/a.png", image("blue"))
        self.assertEqual(self.hot(22), {"assets/a.png": image("blue")})
        self.put("assets/b.png", image("white"))
        self.assertEqual(self.hot(23), {"assets/a.png": image("blue"), "assets/b.png": image("white")})
        self.put("assets/a.png", image("red"))
        self.assertEqual(self.hot(24), {"assets/b.png": image("white")})
        self.put("assets/b.png", image("red"))
        self.assertEqual(self.hot(25), {})
        worker.process(self.home, self.cfg, self.state)
        self.assertEqual(self.sign.call_count, 4)
        old = self.current()
        self.assertEqual(build.next_version(old), (26, "0.7.11"))
        self.package(26, "0.7.11", self.data+b"revised", self.folder())
        result = build.verify_successor(self.cfg, old, self.archive/"26/release")
        self.assertNotIn("assets", result)
        self.assertEqual([d["base_build"] for d in result["platforms"]["android"]["deltas"]], [21])

    def test_crash_retry_and_code_change(self):
        self.put("assets/a.png", image("blue"))
        self.push()
        with patch("worker.backup.publish",side_effect=RuntimeError("offline")):
            with self.assertRaisesRegex(RuntimeError,"offline"):
                worker.process(self.home,self.cfg,self.state)
        self.state = worker.load(self.home/"state.json")
        worker.process(self.home,self.cfg,self.state)
        self.assertEqual(self.sign.call_count,1)
        self.assertEqual(self.state["apk_source"], self.base)
        self.put("scripts/a.gd", b"var damage=10")
        self.push()
        with patch("build.prepare", side_effect=RuntimeError("APK route")):
            with self.assertRaisesRegex(RuntimeError,"APK route"):
                worker.process(self.home,self.cfg,self.state)
        self.assertEqual(self.sign.call_count, 1)

    def test_tamper_rejected(self):
        self.put("assets/a.png",image("blue"))
        self.hot(22)
        chunk = self.current()["assets"]["chunks"][0]["sha256"]
        (self.folder()/"chunks"/chunk).write_bytes(b"wrong")
        with self.assertRaises(ValueError):
            self.current()
