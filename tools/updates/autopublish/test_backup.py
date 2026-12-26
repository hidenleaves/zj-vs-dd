import hashlib
import json
import os
from pathlib import Path
import subprocess
import tempfile
import unittest
from unittest import mock

import backup


def chunk(data):
    return "chunks/" + hashlib.sha256(data).hexdigest()


def artifact(*parts):
    return {"sha256": hashlib.sha256(b"".join(parts)).hexdigest(), "size": sum(map(len, parts)),
            "chunks": [{"sha256": hashlib.sha256(part).hexdigest(), "size": len(part)} for part in parts]}


class BackupTest(unittest.TestCase):
    def git(self, *args, remote=False):
        return subprocess.run(["git", *args], cwd=self.remote if remote else self.repo,
                              capture_output=True, check=True).stdout

    def setUp(self):
        self.enterContext(mock.patch.dict(os.environ, GIT_ALLOW_PROTOCOL="file",
                                          GIT_CONFIG_GLOBAL=os.devnull, GIT_CONFIG_NOSYSTEM="1"))
        self.enterContext(mock.patch.object(backup, "BATCH", 4))
        root = Path(self.enterContext(tempfile.TemporaryDirectory()))
        self.repo, self.remote, self.release = root / "work", root / "remote.git", root / "release"
        for folder in (self.repo, self.release):
            (folder / "chunks").mkdir(parents=True)
        self.git("init", "-b", "android-updates")
        self.git("config", "user.name", "Test")
        self.git("config", "user.email", "test@example.invalid")
        old = {"sequence": 1, "platforms": {"android": dict(artifact(b"ok", b"old"), build=1)}}
        self.previous = json.dumps(old).encode()
        (self.repo / "release.json").write_bytes(self.previous)
        (self.repo / "release.json.sig").write_bytes(b"old signature")
        for data in (b"ok", b"old"):
            (self.repo / chunk(data)).write_bytes(data)
        self.git("add", ".")
        self.git("commit", "-m", "previous")
        self.git("clone", "--bare", str(self.repo), str(self.remote))
        self.git("remote", "add", "origin", str(self.remote))
        self.git("switch", "--detach")
        self.git("config", "core.autocrlf", "true")
        self.base = self.git("rev-parse", "HEAD").decode().strip()
        (self.repo / "private").write_bytes(b"private")
        self.git("add", "private")
        (self.repo / "release.json").write_bytes(b"local edits")
        self.status = self.git("status", "--porcelain")

        apk = dict(artifact(b"ok", b"aa", b"bb", b"aa"), build=2, deltas=[artifact(b"cc")])
        self.plan = {"sequence": 2, "platforms": {"android": apk}}
        for data in (b"ok", b"aa", b"bb", b"cc", b"unused"):
            (self.release / chunk(data)).write_bytes(data)
        (self.release / "private.pem").write_bytes(b"private")
        (self.release / "release.json.sig").write_bytes(b"sig\x00\r\n\xff")

    def publish(self):
        (self.release / "release.json").write_bytes(json.dumps(self.plan).encode() + b"\n")
        return backup.publish(self.repo, self.release, "a" * 40)

    def show(self, path, revision="android-updates"):
        return self.git("show", f"{revision}:{path}", remote=True)

    def test_interruption_resume_and_idempotence(self):
        push = backup._push

        def interrupted(run, parent, commit):
            if parent != self.base:
                raise RuntimeError("interrupted")
            push(run, parent, commit)

        with mock.patch.object(backup, "_push", interrupted), self.assertRaisesRegex(RuntimeError, "interrupted"):
            self.publish()
        self.assertEqual(self.show("release.json"), self.previous)
        self.assertEqual(self.show("release.json.sig"), b"old signature")
        self.assertEqual(self.show(chunk(b"aa")), b"aa")
        self.assertEqual(self.show(chunk(b"bb")), b"bb")
        tip = self.publish()
        self.assertEqual(tip, self.publish())
        self.assertEqual(self.git("rev-parse", "android-updates", remote=True).decode().strip(), tip)
        self.assertEqual(self.git("rev-list", "--count", f"{self.base}..{tip}", remote=True).strip(), b"3")
        self.assertEqual(self.show("release.json", tip + "^"), self.previous)
        self.assertEqual(self.show("release.json.sig", tip + "^"), b"old signature")
        self.assertEqual(self.show(chunk(b"cc"), tip + "^"), b"cc")
        for path in ("release.json", "release.json.sig"):
            self.assertEqual(self.show(path), (self.release / path).read_bytes())
        expected = {"release.json", "release.json.sig", *(chunk(d) for d in (b"old", b"ok", b"aa", b"bb", b"cc"))}
        self.assertEqual(set(self.git("ls-tree", "--name-only", "-r", tip, remote=True).decode().splitlines()), expected)
        self.assertEqual(self.git("rev-parse", "HEAD").decode().strip(), self.base)
        self.assertEqual(self.git("status", "--porcelain"), self.status)

    def test_disconnected_after_acceptance(self):
        run = subprocess.run

        def disconnect(args, **kwargs):
            result = run(args, **kwargs)
            if "push" in args:
                raise subprocess.TimeoutExpired(args, 300)
            return result

        with mock.patch.object(subprocess, "run", disconnect):
            tip = self.publish()
        self.assertEqual(self.git("rev-parse", "android-updates", remote=True).decode().strip(), tip)

    def test_concurrent_writer_is_never_overwritten(self):
        run = subprocess.run
        other = []

        def race(args, **kwargs):
            if "push" in args:
                commit = run(["git", "commit-tree", "android-updates^{tree}", "-p", self.base, "-m", "other"],
                             cwd=self.remote, env=kwargs["env"], capture_output=True, check=True).stdout.strip()
                self.git("update-ref", backup.BRANCH, commit.decode(), self.base, remote=True)
                other.append(commit)
            return run(args, **kwargs)

        with mock.patch.object(subprocess, "run", race), self.assertRaisesRegex(RuntimeError, "concurrently"):
            self.publish()
        self.assertEqual(other, [self.git("rev-parse", "android-updates", remote=True).strip()])

    def test_git_errors_do_not_log_secrets(self):
        failure = subprocess.CalledProcessError(128, "git", stderr=b"proxy password")
        with mock.patch.object(subprocess, "run", side_effect=failure) as call, \
                self.assertRaisesRegex(RuntimeError, "^Android backup: git fetch failed$"):
            self.publish()
        env = call.call_args.kwargs["env"]
        self.assertEqual(env["GIT_TERMINAL_PROMPT"], "0")
        self.assertEqual(env["GCM_INTERACTIVE"], "Never")

    def test_refuse_stale_and_conflicting_releases(self):
        for seq, build, reason in ((0, 2, "roll back"), (1, 2, "sequence"), (2, 0, "roll back"), (2, 1, "build")):
            self.plan["sequence"] = seq
            self.plan["platforms"]["android"]["build"] = build
            with self.subTest(seq=seq, build=build), self.assertRaisesRegex(ValueError, reason):
                self.publish()
        self.assertEqual(self.git("rev-parse", "android-updates", remote=True).decode().strip(), self.base)

    def test_assets_follow_same_binary_without_copying_old_release(self):
        self.plan["sequence"] = 3
        self.plan["assets"] = dict(artifact(b"art"), kind="pack", base_build=2, build=3)
        with self.assertRaises(FileNotFoundError):
            self.publish()
        self.assertEqual(self.show("release.json"), self.previous)
        (self.release / chunk(b"art")).write_bytes(b"art")
        self.publish()
        self.assertEqual(self.show(chunk(b"art")), b"art")
        self.assertEqual(json.loads(self.show("release.json")), self.plan)

    def test_reject_bad_delta_before_any_push(self):
        (self.release / chunk(b"cc")).write_bytes(b"XX")
        with self.assertRaisesRegex(ValueError, "Invalid Android chunk"):
            self.publish()
        self.assertEqual(self.git("rev-parse", "android-updates", remote=True).decode().strip(), self.base)
