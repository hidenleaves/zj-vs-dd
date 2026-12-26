"""One bounded poll of this Windows user's local pushes. No server-side signing."""
from __future__ import annotations
import argparse
import contextlib
import datetime as dt
import json
import os
from pathlib import Path
import shutil
import subprocess as sp
import sys
import tempfile
import time
import traceback

import backup
import build
import source


def save(path, data):
    tmp = path.with_suffix(".tmp")
    with tmp.open("w", encoding="utf8") as f:
        json.dump(data, f, ensure_ascii=False, indent=2)
        f.flush()
        os.fsync(f.fileno())
    os.replace(tmp, path)


def load(path):
    return json.loads(path.read_text(encoding="utf8"))


def init(cfg, previous):
    plan = build.read_signed(cfg, previous, full=True)
    if not plan["mandatory"] or previous.parent.name != str(plan["sequence"]):
        raise ValueError("Expected signed live channel in its numbered directory")
    return dict(live=plan["sequence"], version=plan["version"], seen=source.tips(cfg),
                fingerprint=source.fingerprint(source.tree(cfg, cfg["delta"])), source=None,
                status="ready")


def choose(events, seen):
    changed = [(t, sha, branch) for branch, (t, sha) in events.items()
               if seen.get(branch) != [t, sha]]
    return max(changed) if changed else None


def guard_remote(cfg):
    for opt in [[], ["--push"]]:
        url = sp.check_output([cfg["git"], "-C", cfg["backup"], "remote", "get-url",
                               *opt, "--all", "origin"], timeout=20,
                              creationflags=getattr(sp, "CREATE_NO_WINDOW", 0)).decode().splitlines()
        if url != [cfg["remote"]]:
            raise ValueError("Check Android backup repository")


def current_jd(folder):
    return all(sp.check_output(["curl.exe", "-q", "--fail", "--silent", "--show-error",
                                "--max-time", "25", "--max-filesize", "2097152",
                                "-H", "Cache-Control: no-cache", build.JD + "/" + filename],
                               timeout=35,
                               creationflags=getattr(sp, "CREATE_NO_WINDOW", 0)
                               ) == (folder/filename).read_bytes()
               for filename in ("release.json", "release.json.sig"))


def upload(cfg, previous, target):
    if current_jd(target):
        return
    if not current_jd(previous):
        raise ValueError("Live Android manifest differs from the previous signed archive")
    build.run(cfg["pwsh"], "-NoProfile", "-NonInteractive", "-File",
              build.UPDATES/"jd/publish-jd.ps1", "-Release", target,
              "-IdentityFile", cfg["identity"], "-PublicKey", Path(cfg["sign"])/"public.pem",
              "-Python", cfg["python"])
    if not current_jd(target):
        raise ValueError("New JD manifest did not verify")


def route_update(cfg, state, old, files, temp):
    """Compare against the installed APK, NOT the last published overlay."""
    if "assets" in old:
        sha = state.get("apk_source")
        fingerprint = state.get("apk_fingerprint")
        if state.get("apk_build") != old["platforms"]["android"]["build"]:
            return None, "missing APK build provenance"
    else:
        sha, fingerprint = state.get("source"), state["fingerprint"]
    if not sha or not fingerprint:
        return None, "initial APK baseline"
    base_dir = temp/"baseline"
    base_dir.mkdir()
    before = source.compose(cfg, sha, base_dir)
    if source.fingerprint(before) != fingerprint:
        raise ValueError("APK source fingerprint does not match published revision")

    def read(blob):
        return blob if isinstance(blob, bytes) else source.git(cfg, "cat-file", "blob", blob).stdout

    def read_many(mapping):
        with tempfile.TemporaryDirectory(dir=temp) as batch:
            dest = Path(batch)/"source"
            source.export(cfg, mapping, dest)
            return {name:(dest/name).read_bytes() for name in mapping}

    policy = before.get("scripts/update/policy.gd")
    if policy is None or b"const MEDIA_FORMAT := 1" not in read(policy).splitlines():
        return None, "client requires the media-aware APK"
    import hot_media
    return hot_media.classify(before, files, read, read_many)


def process(home, cfg, state):
    statefile = home/"state.json"
    archive = Path(cfg["channel"])
    previous = archive/str(state["live"])/"release"
    pending = state.get("pending")
    if not pending:
        events = source.tips(cfg)
        selected = choose(events, state["seen"])
        if not selected:
            return
        _, sha, branch = selected
        print("PUSH", branch, sha, flush=True)
        with tempfile.TemporaryDirectory(dir=home, prefix="build-") as path:
            temp = Path(path)
            files = source.compose(cfg, sha, temp)
            digest = source.fingerprint(files)
            if digest == state["fingerprint"]:
                print("No Android input changed; no version bump")
                state.update(seen=events, status="unchanged")
                save(statefile, state)
                return
            if state["source"] and not source.contains(cfg, state["source"], sha):
                raise ValueError("Merge the last published source before switching branches")
            source.confirm(cfg, branch, sha)
            guard_remote(cfg)
            if not current_jd(previous):
                raise ValueError("Local archive is not the JD release")
            old = build.read_signed(cfg, previous, full=True)
            code, version = build.next_version(old)
            if (archive/str(code)).exists():
                raise FileExistsError("Refusing to overwrite an existing Android archive")
            media, reason = route_update(cfg, state, old, files, temp)
            kind = "apk" if media is None else "media"
            if media is not None:
                version = old["version"]
            print("ROUTE", kind, "sequence", code, "version", version, reason, flush=True)
            try:
                with tempfile.TemporaryDirectory(dir=archive, prefix=".stage-") as stage:
                    output = Path(stage)/"signed"
                    if media is None:
                        unsigned = build.prepare(cfg, files, temp, old)
                        build.package(cfg, temp, unsigned, previous, output)
                        apk_source, apk_fingerprint, apk_build = sha, digest, code
                    else:
                        build.package_media(cfg, temp, media, previous, output)
                        apk_source = state["apk_source"] if "assets" in old else state["source"]
                        apk_fingerprint = state["apk_fingerprint"] if "assets" in old else state["fingerprint"]
                        apk_build = old["platforms"]["android"]["build"]
                    source.confirm(cfg, branch, sha)
                    pending = dict(code=code, version=version, sha=sha, branch=branch,
                                   seen=events, fingerprint=digest, kind=kind,
                                   apk_source=apk_source, apk_fingerprint=apk_fingerprint,
                                   apk_build=apk_build)
                    # Save the job in both places to recover either side of an interruption.
                    save(output/"autopush.json", pending)
                    state.update(pending=pending, status="staged")
                    save(statefile, state)
                    output.rename(archive/str(code))
            except Exception:
                for logfile in (temp/"import.log", temp/"export/unsigned.log"):
                    if logfile.exists():
                        shutil.copyfile(logfile, home/logfile.name)
                raise

    # Persist checkpoints. Losing the network must never consume another version number.
    folder = archive/str(pending["code"])
    if not folder.is_dir():
        state.pop("pending")
        save(statefile, state)
        raise RuntimeError("Build interrupted before archive was moved; will rebuild")
    if load(folder/"autopush.json") != pending:
        raise ValueError("Unexpected staged archive")
    guard_remote(cfg)
    new = folder/"release"
    build.verify_successor(cfg, build.read_signed(cfg, previous), new)
    upload(cfg, previous, new)
    state.update(status="jd_verified")
    save(statefile, state)
    print("JD OK", pending["version"], flush=True)
    repo = Path(cfg["backup"])
    try:
        head = backup.publish(repo, new, pending["sha"], cfg["git"], cfg.get("proxy", ""))
    except RuntimeError:
        if not cfg.get("proxy"):
            raise
        head = backup.publish(repo, new, pending["sha"], cfg["git"])
    state.update(status="published", source=pending["sha"], seen=pending["seen"],
                 fingerprint=pending["fingerprint"], live=pending["code"],
                 version=pending["version"], backup=head,
                 kind=pending.get("kind", "apk"),
                 apk_source=pending.get("apk_source", pending["sha"]),
                 apk_fingerprint=pending.get("apk_fingerprint", pending["fingerprint"]),
                 apk_build=pending.get("apk_build", pending["code"]))
    state.pop("pending")
    save(statefile, state)
    print("PUBLISHED", pending["version"], head)


def configure(cfg):
    # Codex updates can replace the WindowsApps runtime directory. Only consider
    # the same Microsoft Store package identity when the pinned files disappear.
    if os.name == "nt" and any(not Path(cfg[k]).is_file() for k in ("pwsh", "git")):
        ps = Path(os.environ["SystemRoot"])/"System32/WindowsPowerShell/v1.0/powershell.exe"
        command = ("Get-AppxPackage -Name OpenAI.CodexPrimaryRuntime* | "
                   "Where-Object { $_.PublisherId -eq '3k8sg7r9htsxt' } | "
                   "Sort-Object Version -Descending | Select-Object -ExpandProperty InstallLocation")
        for folder in sp.check_output([ps, "-NoProfile", "-Command", command], timeout=30,
                                      creationflags=getattr(sp, "CREATE_NO_WINDOW", 0)).decode().splitlines():
            native = Path(folder)/"dependencies/native"
            binaries = dict(pwsh=native/"powershell/pwsh.exe", git=native/"git/cmd/git.exe")
            if all(path.is_file() for path in binaries.values()):
                cfg.update({name:str(path) for name, path in binaries.items()})
                break
    os.environ["PATH"] = os.pathsep.join([str(Path(cfg[k]).parent) for k in ("pwsh", "git")]
                                         + [os.environ["PATH"]])
    os.environ.pop("ZJDD_SIGN_PASSWORD", None)
    os.environ["PYTHONUTF8"] = "1"
    for key in ("GIT_DIR", "GIT_WORK_TREE", "GIT_INDEX_FILE", "GIT_COMMON_DIR"):
        os.environ.pop(key, None)


def poll(home):
    import msvcrt
    with (home/"poll.lock").open("a+b") as lock:
        try:
            msvcrt.locking(lock.fileno(), msvcrt.LK_NBLCK, 1)
        except OSError:
            return
        cfg = load(home/"config.json")
        configure(cfg)
        statefile = home/"state.json"
        state = load(statefile)
        retry = state.get("retry", {})
        if retry.get("after", 0) > time.time() and retry.get("events") == source.tips(cfg):
            return
        try:
            process(home, cfg, state)
        except Exception:
            detail = traceback.format_exc()
            print(dt.datetime.now().isoformat(), detail)
            state = load(statefile)
            attempt = retry.get("count", 0) + 1
            state["retry"] = dict(count=attempt, events=source.tips(cfg),
                                  after=time.time()+min(1800, 60 * 2**min(attempt-1, 5)),
                                  reason=detail.strip().splitlines()[-1])
            save(statefile, state)
            raise
        if "retry" in state:
            state.pop("retry")
            save(statefile, state)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("home", type=Path)
    home = parser.parse_args().home.resolve(strict=True)
    if (home/"paused").exists():
        sys.exit()
    with (home/"publish.log").open("a", encoding="utf8", buffering=1) as log:
        with contextlib.redirect_stdout(log), contextlib.redirect_stderr(log):
            try:
                poll(home)
                (home/"last-check").touch()
            except Exception:
                traceback.print_exc()
                sys.exit(1)
