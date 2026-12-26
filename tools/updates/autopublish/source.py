"""Read only successful pushes and export their exact blobs, never the checkout."""
from __future__ import annotations
import hashlib
import os
import tempfile
from pathlib import Path
import re
import subprocess as sp

GAME = ("assets", "scripts", "scenes", "shaders", "resources", "project.godot",
        "default_bus_layout.tres", "export_presets.cfg", ".godot-version",
        "tools/xuanling_params_schema.json")
REMOTE = "https://github.com/hidenleaves/zj-vs-dd.git"
BASE = "f8b2971b64d88dae301dbee393d45b541dd8c46d"
DELTA = "fe94093321cd65237ec42dec880f7c509f8cd953"
BRANCHES = ("feature/android-delta", "feature/mobile", "feature/battle-v3", "main")


def git(cfg, *args, check=True, **kwargs):
    return sp.run([cfg["git"], "-C", cfg["repo"], *args], check=check,
                  stdout=sp.PIPE, timeout=90,
                  creationflags=getattr(sp, "CREATE_NO_WINDOW", 0), **kwargs)


def tips(cfg):
    """Record the latest reflog event, so installation cannot replay an earlier push."""
    rows = {}
    for name in BRANCHES:
        ref = "refs/remotes/origin/" + name
        if git(cfg, "show-ref", "--quiet", "--verify", ref, check=False).returncode:
            continue
        event = git(cfg, "reflog", "show", "-1", "--date=unix", "--format=%H%x09%gD%x09%gs", ref)
        fields = event.stdout.decode("utf8", "replace").strip().split("\t", 2)
        if len(fields) == 3 and fields[2] == "update by push":
            sha, description, _ = fields
            when = int(description.split("@{")[-1].strip("}"))
            if re.fullmatch("[0-9a-f]{40}", sha):
                rows[name] = [when, sha]
    return rows


def confirm(cfg, branch, sha):
    if branch not in BRANCHES or not re.fullmatch("[0-9a-f]{40}", sha):
        raise ValueError("Not a monitored push")
    ref = "refs/heads/" + branch
    tracking = git(cfg, "rev-parse", "refs/remotes/origin/"+branch).stdout.decode().strip()
    if tracking != sha:
        raise RuntimeError("New push detected during export")
    for opts in ((), ("--push",)):
        url = git(cfg, "remote", "get-url", *opts, "--all", "origin").stdout.decode().strip()
        if url != cfg["remote"]:
            raise ValueError("Unexpected origin")
    env = dict(os.environ, GIT_TERMINAL_PROMPT="0", GCM_INTERACTIVE="Never")
    options = [[]]
    if cfg.get("proxy"):
        options.insert(0, ["-c", "http.proxy=" + cfg["proxy"]])
    for flags in options:
        try:
            response = git(cfg, *flags, "ls-remote", "--exit-code", "origin", ref, env=env)
        except (sp.CalledProcessError, sp.TimeoutExpired):
            continue
        if response.stdout.decode().strip() != sha + "\t" + ref:
            raise ValueError("Remote head changed, release cancelled")
        return
    raise ConnectionError("Cannot verify pushed commit with origin")


def contains(cfg, base, sha):
    result = git(cfg, "merge-base", "--is-ancestor", base, sha, check=False)
    if result.returncode > 1:
        result.check_returncode()
    return result.returncode == 0


def tree(cfg, sha):
    rows = {}
    for row in git(cfg, "ls-tree", "-rz", sha, "--", *GAME).stdout.split(b"\0"):
        if not row:
            continue
        meta, raw = row.split(b"\t", 1)
        mode, kind, oid = meta.decode().split()
        path = raw.decode()
        if (mode not in ("100644", "100755") or kind != "blob" or
                re.search(r"[:\\\x00-\x1f]|(?:^|/)\.{1,2}(?:/|$)", path) or
                path.lower().endswith((".gdextension", ".dll", ".exe", ".key", ".jks", ".pem",
                                       ".dpapi", ".keystore", ".p12", ".pfx"))):
            raise ValueError("Unsafe release entry " + path)
        rows[path] = oid
    if not rows or len(set(map(str.casefold, rows))) != len(rows):
        raise ValueError("Empty or ambiguous source tree")
    return rows


def overlay(before, mobile, pushed, merge):
    """Port only the updater where both source histories still diverge."""
    result = pushed.copy()
    for name in sorted(before.keys() | mobile.keys()):
        old, new, local = before.get(name), mobile.get(name), pushed.get(name)
        if old == new or local == new:
            continue
        if local != old:
            if None in (old, local, new) or not name.endswith((".gd", ".godot", ".cfg")):
                raise ValueError("Conflicting update module: " + name)
            result[name] = merge(name, local, old, new)
        elif new is None:
            result.pop(name, None)
        else:
            result[name] = new
    return result


def compose(cfg, sha, temp):
    files = tree(cfg, sha)
    if contains(cfg, cfg["delta"], sha):
        return files
    if not contains(cfg, cfg["base"], sha):
        raise ValueError("Refusing an outdated branch without the Android game baseline")

    def merge(name, *oids):
        paths = []
        for oid in oids:
            path = temp / oid
            path.write_bytes(git(cfg, "cat-file", "blob", oid).stdout)
            paths.append(path)
        res = git(cfg, "merge-file", "-p", *paths, check=False)
        if res.returncode:
            raise ValueError("Manual merge required: " + name)
        return res.stdout

    return overlay(tree(cfg, cfg["base"]), tree(cfg, cfg["delta"]), files, merge)


def fingerprint(files):
    h = hashlib.sha256()
    for name, blob in sorted(files.items()):
        oid = hashlib.sha256(blob).hexdigest() if isinstance(blob, bytes) else blob
        h.update((name + "\0" + oid + "\n").encode())
    return h.hexdigest()


def export(cfg, files, root):
    root.mkdir()
    # A single batch process keeps large art outside Python's working set.
    with tempfile.TemporaryFile(dir=root.parent) as batch:
        batch.write(b"".join((b+"\n").encode() for b in files.values() if isinstance(b, str)))
        batch.seek(0)
        with sp.Popen([cfg["git"], "-C", cfg["repo"], "cat-file", "--batch", "--buffer"],
                      stdin=batch, stdout=sp.PIPE,
                      creationflags=getattr(sp, "CREATE_NO_WINDOW", 0)) as proc:
            for name, blob in files.items():
                path = root / name
                if not path.resolve().is_relative_to(root.resolve()):
                    raise ValueError("Invalid export path")
                path.parent.mkdir(parents=True, exist_ok=True)
                if isinstance(blob, bytes):
                    data = blob
                else:
                    oid, kind, size = proc.stdout.readline().split()
                    if oid.decode() != blob or kind != b"blob":
                        raise ValueError("Unexpected Git object")
                    data = proc.stdout.read(int(size))
                    if len(data) != int(size) or proc.stdout.read(1) != b"\n":
                        raise IOError("Truncated Git object")
                with path.open("xb") as out:
                    out.write(data)
    if proc.returncode:
        raise RuntimeError("Git export failed")
