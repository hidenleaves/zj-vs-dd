"""No production signing, no external network. Exercise Git push detection end to end."""
import contextlib
import os
from pathlib import Path
import shutil
import subprocess as sp
from tempfile import TemporaryDirectory
import unittest
from unittest.mock import patch

import build
import source
import worker


class ScheduledRelease(unittest.TestCase):
    def test_powershell_waits_for_console_packager_and_upload_verifier(self):
        cfg = dict(pwsh="pwsh.exe", python="venv/python.exe", sign="sign", identity="identity",
                   toolchain="android", cert="cert")
        previous = dict(sequence=15, version="0.7.4", rules="trial", platforms={"android": {"build": 15}})
        with TemporaryDirectory() as tmp, patch("sys.executable", "venv/pythonw.exe"), \
                patch("build.read_signed", return_value=previous), patch("build.verify_successor"), \
                patch("worker.current_jd", side_effect=[False, True, True]), patch("build.run") as run:
            stage = Path(tmp)
            build.package(cfg, stage, stage/"app.apk", stage/"old", stage/"signed")
            worker.upload(cfg, stage/"old", stage/"signed/release")
            self.assertEqual(run.call_count, 2)
            for call in run.call_args_list:
                args = call.args
                self.assertEqual(args[args.index("-Python") + 1], cfg["python"])


class Trigger(unittest.TestCase):
    def setUp(self):
        stack = contextlib.ExitStack()
        self.addCleanup(stack.close)
        stack.enter_context(patch.dict(os.environ, GIT_ALLOW_PROTOCOL="file", GIT_CONFIG_NOSYSTEM="1",
                                     GIT_CONFIG_GLOBAL=os.devnull))
        self.home = Path(stack.enter_context(TemporaryDirectory()))
        self.repo = self.home/"local"
        self.remote = str((self.home/"origin.git").absolute().as_posix())
        self.repo.mkdir()
        self.git("init", "-q", "--bare", self.remote)
        self.git("init", "-q", "-b", "main")
        self.git("config", "user.name", "QA")
        self.git("config", "user.email", "test@example.invalid")
        self.git("remote", "add", "origin", self.remote)
        self.sha = self.commit("first")
        self.git("push", "-q", "origin", "main")
        self.cfg = dict(git=shutil.which("git"), channel=str(self.home/"channel"),
                        repo=str(self.repo), backup=self.repo, remote=self.remote,
                        delta=self.sha, base=self.sha)
        (self.home/"channel/15/release").mkdir(parents=True)
        self.state = dict(live=15, seen=source.tips(self.cfg), source=None,
                          fingerprint=source.fingerprint(source.tree(self.cfg, self.sha)))
        worker.save(self.home/"state.json", self.state)
        self.assertEqual(self.state["seen"]["main"][1], self.sha)

    def git(self, *args):
        return sp.check_output(["git", "-C", self.repo, *args]).decode().strip()

    def commit(self, text, name="project.godot"):
        (self.repo/name).write_text(text)
        self.git("add", "--", name)
        self.git("commit", "-qm", text)
        return self.git("rev-parse", "HEAD")

    def test_only_successful_game_push(self):
        with patch("worker.current_jd") as live:
            self.commit("second")
            self.git("push", "--dry-run", "-q", "origin", "main")
            self.git("push", "-q", "origin", "HEAD:refs/heads/android-updates")
            self.git("push", "-q", "origin", "HEAD:refs/heads/test")
            worker.process(self.home, self.cfg, self.state)
            live.assert_not_called()
        self.git("push", "-q", "origin", "main")
        sha = self.git("rev-parse", "HEAD")
        source.confirm(self.cfg, "main", sha)
        with self.assertRaises(RuntimeError):
            source.confirm(self.cfg, "main", self.sha)
        self.git("update-ref", "-m", "fetch origin: fast-forward", "refs/remotes/origin/main", self.sha)
        self.assertEqual(source.tips(self.cfg), {})

    def test_unchanged_and_uncommitted_ignored(self):
        self.commit("docs", "README.md")
        self.git("push", "-q", "origin", "main")
        (self.repo/"project.godot").write_text("not pushed")
        with patch("worker.current_jd") as live:
            worker.process(self.home, self.cfg, self.state)
            self.assertEqual(self.state["status"], "unchanged")
            worker.process(self.home, self.cfg, self.state)
            live.assert_not_called()
        out = self.home/"export"
        source.export(self.cfg, source.tree(self.cfg, self.sha), out)
        self.assertEqual((out/"project.godot").read_text(), "first")

    def test_resume_same_release_after_jd_success(self):
        sha = self.commit("second")
        self.git("push", "-q", "origin", "main")
        old = dict(sequence=15, version="0.7.4", platforms={"android": {"build":15}})
        def fake_package(cfg, temp, unsigned, previous, output):
            (output/"release").mkdir(parents=True)
        with patch("worker.current_jd", return_value=True), patch("worker.build.read_signed", return_value=old), \
                patch("worker.build.prepare") as export, patch("worker.build.package", side_effect=fake_package), \
                patch("worker.build.verify_successor"), patch("worker.upload"), \
                patch("worker.backup.publish", side_effect=[RuntimeError("offline"), "ok"]) as backup:
            with self.assertRaisesRegex(RuntimeError, "offline"):
                worker.process(self.home, self.cfg, self.state)
            restored = worker.load(self.home/"state.json")
            self.assertEqual(restored["status"], "jd_verified")
            worker.process(self.home, self.cfg, restored)
            worker.process(self.home, self.cfg, restored)
            self.assertEqual((restored["live"], restored["source"]), (16, sha))
            self.assertEqual(export.call_count, 1)
            self.assertEqual(backup.call_count, 2)

    def test_legacy_overlay_conflict(self):
        new = source.overlay({"a":"old"}, {"a":"updater"}, {"a":"old", "b":"run"}, None)
        self.assertEqual(new, {"a":"updater","b":"run"})
        with self.assertRaisesRegex(ValueError, "Conflicting"):
            source.overlay({}, {"a":"old"}, {"a":"custom"}, None)

    def test_no_full_only_release(self):
        previous = dict(sequence=15, version="0.7.4", platforms={"android":dict(build=15,sha256="a")},
                        rules="battle", lobby=33, direct=35)
        target = dict(previous, sequence=16, version="0.7.5", mandatory=True,
                      platforms={"android":dict(build=16, deltas=[])})
        with patch("build.read_signed",return_value=target):
            with self.assertRaisesRegex(ValueError, "Missing direct delta"):
                build.verify_successor(self.cfg, previous, self.home)


if __name__ == "__main__":
    unittest.main()
