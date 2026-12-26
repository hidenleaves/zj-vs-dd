"""Back up an already verified Android release without checking out the channel."""
import hashlib
import json
import os
from pathlib import Path
import re
import subprocess
import tempfile


BRANCH = "refs/heads/android-updates"
TRACKING = "refs/remotes/origin/android-updates"
BATCH = 16 * 1024 * 1024


def _check_successor(old_raw, raw, manifest):
    old = json.loads(old_raw)
    prior, target = (plan["platforms"]["android"] for plan in (old, manifest))
    if manifest["sequence"] < old["sequence"] or target["build"] < prior["build"]:
        raise ValueError("Android backup would roll back the release")
    if manifest["sequence"] == old["sequence"] and raw != old_raw:
        raise ValueError("Android backup sequence collision")
    if target["build"] == prior["build"] and target["sha256"] != prior["sha256"]:
        raise ValueError("Android backup build collision")


def _push(run, parent, commit):
    for attempt in range(2):
        try:
            run("push", "--no-follow-tags", "--recurse-submodules=no", "origin", f"{commit}:{BRANCH}")
            return
        except RuntimeError:
            # The server may have accepted the commit before the connection broke.
            tip = run("ls-remote", "--exit-code", "--refs", "origin", BRANCH).split()[0].decode()
            if tip == commit:
                return
            if tip != parent:
                raise RuntimeError("Android backup changed concurrently, retry from latest tip") from None
            if attempt:
                raise


def publish(repo: Path, release: Path, source: str, git: str = "git", proxy: str = "") -> str:
    """Append content-addressed chunks first, then switch both signed files together."""
    raw = (release / "release.json").read_bytes()
    signature = (release / "release.json.sig").read_bytes()
    manifest = json.loads(raw)
    apk = manifest["platforms"]["android"]
    label = f"Android build {apk['build']} sequence {manifest['sequence']}"
    if re.fullmatch(r"[0-9a-f]{7,64}", source):
        label += f" from {source[:12]}"

    with tempfile.TemporaryDirectory(prefix="android-backup-") as tmp:
        env = dict(os.environ, GIT_INDEX_FILE=str(Path(tmp) / "index"),
                   GIT_TERMINAL_PROMPT="0", GCM_INTERACTIVE="Never", GIT_ASKPASS="", SSH_ASKPASS="")
        for key in ("ZJDD_SIGN_PASSWORD", "GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD",
                    "GIT_DIR", "GIT_WORK_TREE", "GIT_COMMON_DIR"):
            env.pop(key, None)
        if proxy and not any(env.get(k) for k in ("HTTPS_PROXY", "https_proxy", "ALL_PROXY", "all_proxy")):
            env["HTTPS_PROXY"] = proxy
        for role in ("AUTHOR", "COMMITTER"):
            env[f"GIT_{role}_NAME"] = "ZJDD Release"
            env[f"GIT_{role}_EMAIL"] = "noreply@users.noreply.github.com"

        def run(*args, data=b""):
            try:
                return subprocess.run(
                    [git, "-c", "credential.interactive=false", "-c", "core.askPass=", *args],
                    cwd=repo, env=env, input=data, capture_output=True, check=True, timeout=300,
                    creationflags=getattr(subprocess, "CREATE_NO_WINDOW", 0),
                ).stdout
            except subprocess.SubprocessError:
                # Never forward Git's diagnostics, which can contain credential or proxy URLs.
                raise RuntimeError(f"Android backup: git {args[0]} failed") from None

        run("fetch", "--no-tags", "--recurse-submodules=no", "--no-write-fetch-head",
            "--refmap=", "origin", f"{BRANCH}:{TRACKING}")
        parent = run("rev-parse", TRACKING).strip().decode()
        run("read-tree", parent)
        index = {}
        for entry in run("ls-files", "--stage", "-z").split(b"\0"):
            if entry:
                fields, path = entry.split(b"\t", 1)
                index[path] = fields.split()[:2]
        if b"release.json" in index:
            _check_successor(run("cat-file", "blob", f"{parent}:release.json"), raw, manifest)

        def stage(path, body):
            # Hash exactly the checked bytes, bypassing autocrlf and clean filters.
            oid = run("hash-object", "-w", "--stdin", data=body).strip()
            if index.get(path) == [b"100644", oid]:
                return b""
            return b"100644 " + oid + b"\t" + path + b"\0"

        def append(entries, message):
            nonlocal parent
            if not entries:
                return
            run("update-index", "-z", "--index-info", data=b"".join(entries))
            tree = run("write-tree").strip().decode()
            commit = run("commit-tree", tree, "-p", parent, "-m", f"{label} {message}").strip().decode()
            _push(run, parent, commit)
            parent = commit

        chunks = {}
        artifacts = [apk, *apk.get("deltas", [])]
        if "assets" in manifest:
            artifacts.append(manifest["assets"])
        for artifact in artifacts:
            for item in artifact["chunks"]:
                name, size = item["sha256"], item["size"]
                if not re.fullmatch(r"[0-9a-f]{64}", name) or not 0 < size <= 2 * 1024 * 1024:
                    raise ValueError("Invalid Android chunk descriptor")
                if chunks.setdefault(name, size) != size:
                    raise ValueError("Conflicting Android chunk sizes")

        # Verify all inputs before the first push. Only keep Git index entries in memory.
        pending = []
        for name, size in chunks.items():
            with (release / "chunks" / name).open("rb") as stream:
                body = stream.read(size + 1)
            if len(body) != size or hashlib.sha256(body).hexdigest() != name:
                raise ValueError(f"Invalid Android chunk {name}")
            entry = stage(f"chunks/{name}".encode(), body)
            if entry:
                pending.append((size, entry))
        batch, used = [], 0
        for size, entry in pending:
            if used + size > BATCH:
                append(batch, "APK and patch blocks")
                batch, used = [], 0
            batch.append(entry)
            used += size
        append(batch, "APK and patch blocks")
        metadata = [stage(b"release.json", raw), stage(b"release.json.sig", signature)]
        append([entry for entry in metadata if entry], "signed update channel")
        return parent
