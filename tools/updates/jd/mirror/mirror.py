#!/usr/bin/env python3
"""Pull a signed Android update channel. Run as the dedicated mirror user on Linux."""
import argparse
import concurrent.futures
import contextlib
import hashlib
import json
import os
from pathlib import Path
import re
import shutil
import stat
import sys
import tempfile
import time
import urllib.error
import urllib.request
import uuid

from cryptography.exceptions import InvalidSignature
from cryptography.hazmat.primitives import hashes, serialization
from cryptography.hazmat.primitives.asymmetric import padding, rsa

ORIGIN = "https://raw.githubusercontent.com/hidenleaves/zj-vs-dd/android-updates/"
BLOCK = 2 * 1024 * 1024
APK_LIMIT = 1024 ** 3
SHA = re.compile(r"[0-9a-f]{64}")


def require(condition, message):
    if not condition:
        raise ValueError(message)


def regular(path, limit):
    info = path.lstat()
    require(stat.S_ISREG(info.st_mode) and info.st_size <= limit, f"unsafe file {path}")
    return info.st_size


def contents(path, limit):
    regular(path, limit)
    with path.open("rb") as stream:
        data = stream.read(limit + 1)
    require(len(data) <= limit, f"oversized file {path}")
    return data


def directory(path, create=False):
    # The mirror root, including its ancestors, may only be writable by trusted users.
    path = Path(os.path.abspath(path))
    if create:
        path.mkdir(exist_ok=True)
    require(path.resolve(strict=True) == path and path.is_dir(), f"unsafe directory {path}")
    return path


class NoRedirect(urllib.request.HTTPRedirectHandler):
    def redirect_request(self, *args):
        return None


def read_origin(source, name, limit):
    # The only paths used here are literals and previously validated lowercase SHA256s.
    if source is not None:
        return contents(source / name, limit)
    request = urllib.request.Request(ORIGIN + name, headers={
        "Cache-Control": "no-cache", "Accept-Encoding": "identity",
        "User-Agent": "zjdd-android-mirror/1",
    })
    opener = urllib.request.build_opener(NoRedirect)
    for attempt in range(4):
        try:
            with opener.open(request, timeout=35) as response:
                require(response.status == 200, "invalid HTTP status")
                data = response.read(limit + 1)
            require(0 < len(data) <= limit, f"unexpected response size for {name}")
            return data
        except (OSError, urllib.error.URLError) as exc:
            if isinstance(exc, urllib.error.HTTPError):
                exc.close()
            if attempt == 3:
                raise
            time.sleep(2 ** attempt)


def positive(value, maximum=2147483647):
    return type(value) is int and 0 < value <= maximum


def verify(key, raw, sig):
    key.verify(sig, raw, padding.PKCS1v15(), hashes.SHA256())
    data = json.loads(raw.decode("utf-8"))
    require(data["schema"] == 1 and type(data["mandatory"]) is bool, "invalid schema")
    for field in ("sequence", "lobby", "direct"):
        require(positive(data[field]), "invalid " + field)
    for field in ("version", "rules"):
        require(isinstance(data[field], str) and 0 < len(data[field]) <= 96, "invalid " + field)
    note = data.get("announcement", "")
    require(isinstance(note, str) and len(note) <= 1024, "invalid announcement")
    require(set(data["platforms"]) == {"android"} and "assets" not in data, "expected Android-only feed")
    apk = data["platforms"]["android"]
    require(apk["kind"] == "apk" and positive(apk["build"]), "invalid APK")
    require(SHA.fullmatch(apk["sha256"]) and positive(apk["size"], APK_LIMIT), "invalid APK digest/size")
    chunks = apk["chunks"]
    require(isinstance(chunks, list) and 0 < len(chunks) <= 4096, "invalid block count")
    sizes = {}
    for item in chunks:
        name, size = item["sha256"], item["size"]
        require(SHA.fullmatch(name) and positive(size, BLOCK), "invalid block descriptor")
        require(sizes.setdefault(name, size) == size, "conflicting block sizes")
    require(sum(item["size"] for item in chunks) == apk["size"], "invalid total size")
    return data


def successor(old, new, old_raw, raw):
    require(new["sequence"] >= old["sequence"], "rollback blocked")
    if new["sequence"] == old["sequence"]:
        require(old_raw == raw, "sequence reused with different contents")
    prior = old["platforms"]["android"]
    target = new["platforms"]["android"]
    require(target["build"] >= prior["build"], "APK build downgrade")
    if target["build"] == prior["build"]:
        require(prior["sha256"] == target["sha256"], "changed APK without build bump")


@contextlib.contextmanager
def lock(root):
    import fcntl
    fd = os.open(root, os.O_RDONLY | os.O_DIRECTORY | os.O_NOFOLLOW)
    try:
        fcntl.flock(fd, fcntl.LOCK_EX | fcntl.LOCK_NB)
        yield
    finally:
        os.close(fd)


def sync_dir(path):
    fd = os.open(path, os.O_RDONLY | os.O_DIRECTORY | os.O_NOFOLLOW)
    try:
        os.fsync(fd)
    finally:
        os.close(fd)


@contextlib.contextmanager
def atomic(path):
    with tempfile.NamedTemporaryFile(dir=path.parent, delete=False) as stream:
        tmp = Path(stream.name)
        try:
            yield stream
            stream.flush()
            os.fsync(stream.fileno())
            stream.close()
            tmp.chmod(0o644)
            tmp.replace(path)
        finally:
            tmp.unlink(missing_ok=True)


def fetch_block(cache, source, name, size):
    target = cache / name
    try:
        info = target.lstat()
    except FileNotFoundError:
        pass
    else:
        require(stat.S_ISREG(info.st_mode), "non-file in chunk cache")
        if info.st_size == size and hashlib.sha256(contents(target, size)).hexdigest() == name:
            return 0
    data = read_origin(source, "chunks/" + name, size)
    require(len(data) == size and hashlib.sha256(data).hexdigest() == name, "bad block " + name)
    with atomic(target) as stream:
        stream.write(data)
    return size


def valid_apk(path, apk):
    try:
        size = regular(path, APK_LIMIT)
    except FileNotFoundError:
        return False
    if size != apk["size"]:
        return False
    digest = hashlib.sha256()
    with path.open("rb") as stream:
        for data in iter(lambda: stream.read(BLOCK), b""):
            digest.update(data)
    return digest.hexdigest() == apk["sha256"]


def assemble(path, cache, apk):
    digest = hashlib.sha256()
    with atomic(path) as stream:
        for item in apk["chunks"]:
            data = contents(cache / item["sha256"], item["size"])
            digest.update(data)
            stream.write(data)
        require(stream.tell() == apk["size"] and digest.hexdigest() == apk["sha256"], "APK hash mismatch")


def switch(root, sequence):
    tmp = root / (".next-" + uuid.uuid4().hex)
    tmp.symlink_to(f"versions/{sequence}", target_is_directory=True)
    try:
        tmp.replace(root / "current")
        sync_dir(root)
    finally:
        tmp.unlink(missing_ok=True)


def active_version(root, versions, key):
    current = root / "current"
    try:
        link = os.readlink(current)
    except FileNotFoundError:
        return None
    require(re.fullmatch(r"versions/[1-9][0-9]{0,9}", link), "unsafe current link")
    old = directory(root / link)
    raw = contents(old / "release.json", BLOCK)
    data = verify(key, raw, contents(old / "release.json.sig", 1024))
    require(old == versions / str(data["sequence"]), "current link disagrees with signed sequence")
    return data, raw


def mirror(root, key, source):
    versions = directory(root / "versions", True)
    cache = directory(root / "chunks", True)
    if source is not None:
        source = directory(source)
        directory(source / "chunks")
    raw = read_origin(source, "release.json", BLOCK)
    sig = read_origin(source, "release.json.sig", 1024)
    data = verify(key, raw, sig)
    sequence = data["sequence"]
    apk = data["platforms"]["android"]
    active = active_version(root, versions, key)
    if active:
        successor(active[0], data, active[1], raw)
    dest = versions / str(sequence)
    exists = os.path.lexists(dest)
    if exists:
        directory(dest)
        require(contents(dest / "release.json", BLOCK) == raw and
                contents(dest / "release.json.sig", 1024) == sig, "version collision")
    blocks = {item["sha256"]: item["size"] for item in apk["chunks"]}
    with concurrent.futures.ThreadPoolExecutor(max_workers=3) as pool:
        jobs = [pool.submit(fetch_block, cache, source, name, size) for name, size in blocks.items()]
        try:
            sizes = [job.result() for job in concurrent.futures.as_completed(jobs)]
        finally:
            for job in jobs:
                job.cancel()
    sync_dir(cache)
    if not exists:
        staging = Path(tempfile.mkdtemp(prefix=".stage-", dir=versions))
        try:
            assemble(staging / "app.apk", cache, apk)
            for name, body in (("release.json", raw), ("release.json.sig", sig)):
                with atomic(staging / name) as stream:
                    stream.write(body)
            staging.chmod(0o755)
            sync_dir(staging)
            staging.rename(dest)
            sync_dir(versions)
        finally:
            if staging.exists():
                shutil.rmtree(staging)
    elif not valid_apk(dest / "app.apk", apk):
        assemble(dest / "app.apk", cache, apk)
        sync_dir(dest)
    if not active or active[0]["sequence"] != sequence:
        switch(root, sequence)
    print(f"OK sequence={sequence} build={apk['build']} blocks={len(blocks)} "
          f"new={sum(bool(x) for x in sizes)} bytes={sum(sizes)} sha256={apk['sha256']}")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--source-dir", type=Path, help="Offline release folder instead of GitHub")
    parser.add_argument("--root", type=Path, default=Path("/var/lib/zjdd-android"))
    parser.add_argument("--public-key", type=Path, default=Path("/etc/zjdd-android/public.pem"))
    args = parser.parse_args()
    os.umask(0o022)
    root = directory(args.root, True)
    key = serialization.load_pem_public_key(contents(args.public_key, 16384))
    require(isinstance(key, rsa.RSAPublicKey) and 2048 <= key.key_size <= 8192, "invalid public key")
    with lock(root):
        mirror(root, key, args.source_dir)


if __name__ == "__main__":
    try:
        main()
    except InvalidSignature:
        sys.exit("Update signature rejected")
    except (OSError, ValueError, TypeError, KeyError) as exc:
        sys.exit(f"Mirror failed: {exc}")
