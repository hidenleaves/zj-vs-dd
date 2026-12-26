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
import unicodedata
import zipfile

from cryptography.exceptions import InvalidSignature
from cryptography.hazmat.primitives import hashes, serialization
from cryptography.hazmat.primitives.asymmetric import padding, rsa

ORIGIN = "https://raw.githubusercontent.com/hidenleaves/zj-vs-dd/android-updates/"
METADATA_API = "https://api.github.com/repos/hidenleaves/zj-vs-dd/contents/"
BLOCK = 2 * 1024 * 1024
APK_LIMIT = 1024 ** 3
DELTA_LIMIT = 64 * 1024 * 1024
MAX_DELTAS = 5
MEDIA_LIMIT = 64 * 1024 * 1024
PACK_LIMIT = MEDIA_LIMIT + 1024 * 1024  # Include ZIP headers and deflate overhead.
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
    headers = {
        "Cache-Control": "no-cache", "Accept-Encoding": "identity",
        "User-Agent": "zjdd-android-mirror/1",
    }
    metadata = name in ("release.json", "release.json.sig")
    direct = urllib.request.Request(ORIGIN + name, headers=headers)
    opener = urllib.request.build_opener(NoRedirect)
    for attempt in range(4):
        # Keep the API fallback for small signed metadata only. Using it for
        # every APK block would exhaust the anonymous API quota.
        request = direct
        if metadata and attempt % 2:
            request = urllib.request.Request(
                METADATA_API + name + "?ref=android-updates",
                headers={**headers, "Accept": "application/vnd.github.raw+json"})
        try:
            with opener.open(request, timeout=7 if metadata else 35) as response:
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


def validate_artifact(artifact, limit, sizes):
    require(SHA.fullmatch(artifact["sha256"]) and positive(artifact["size"], limit),
            "invalid artifact digest/size")
    chunks = artifact["chunks"]
    require(isinstance(chunks, list) and 0 < len(chunks) <= 4096, "invalid block count")
    for item in chunks:
        name, size = item["sha256"], item["size"]
        require(SHA.fullmatch(name) and positive(size, BLOCK), "invalid block descriptor")
        require(sizes.setdefault(name, size) == size, "conflicting block sizes")
    require(sum(item["size"] for item in chunks) == artifact["size"], "invalid total size")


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
    require(set(data["platforms"]) == {"android"}, "expected Android-only feed")
    apk = data["platforms"]["android"]
    require(apk["kind"] == "apk" and positive(apk["build"]), "invalid APK")
    sizes = {}
    validate_artifact(apk, APK_LIMIT, sizes)
    deltas = apk.get("deltas", [])
    require(isinstance(deltas, list) and len(deltas) <= MAX_DELTAS, "invalid delta list")
    builds, hashes_seen = set(), set()
    for delta in deltas:
        require(delta["kind"] == "apk_delta" and positive(delta["format"], 1)
                and positive(delta["build"]) and delta["build"] == apk["build"], "invalid delta target")
        build, digest = delta["base_build"], delta["base_sha256"]
        require(positive(build, apk["build"] - 1) and SHA.fullmatch(digest)
                and digest != apk["sha256"] and positive(delta["base_size"], APK_LIMIT), "invalid delta base")
        require(build not in builds and digest not in hashes_seen, "duplicate delta base")
        builds.add(build)
        hashes_seen.add(digest)
        validate_artifact(delta, min(DELTA_LIMIT, apk["size"] - 1), sizes)
    if "assets" in data:
        pack = data["assets"]
        require(isinstance(pack, dict) and pack.get("kind") == "pack"
                and positive(pack.get("base_build")) and pack["base_build"] == apk["build"]
                and positive(pack.get("build")) and pack["build"] == data["sequence"] > apk["build"],
                "invalid media target")
        validate_artifact(pack, PACK_LIMIT, sizes)
    return data


def artifacts(plan):
    apk = plan["platforms"]["android"]
    yield apk
    yield from apk.get("deltas", [])
    if "assets" in plan:
        yield plan["assets"]


def successor(old, new, old_raw, raw):
    require(new["sequence"] >= old["sequence"], "rollback blocked")
    if new["sequence"] == old["sequence"]:
        require(old_raw == raw, "sequence reused with different contents")
    prior = old["platforms"]["android"]
    target = new["platforms"]["android"]
    require(target["build"] >= prior["build"], "APK build downgrade")
    if target["build"] == prior["build"]:
        require(prior["sha256"] == target["sha256"], "changed APK without build bump")
        if "assets" in old or "assets" in new:
            require("assets" in new, "send an empty media zip to revert a hotfix")
            require(all(old[k] == new[k] for k in ("rules", "lobby", "direct")),
                    "hotfix changed APK compatibility")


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


def check_artifact(cache, artifact, output=None):
    """Hash the signed byte sequence in order, even if several chunks are identical."""
    digest = hashlib.sha256()
    for item in artifact["chunks"]:
        data = contents(cache / item["sha256"], item["size"])
        require(len(data) == item["size"] and hashlib.sha256(data).hexdigest() == item["sha256"],
                "bad block " + item["sha256"])
        digest.update(data)
        if output is not None:
            output.write(data)
    require(digest.hexdigest() == artifact["sha256"], artifact["kind"] + " hash mismatch")


def check_media(cache, artifact):
    """Check the exact signed ZIP in bounded memory, never extract into the public root."""
    with tempfile.TemporaryFile() as f:
        check_artifact(cache, artifact, f)
        f.seek(0)
        require(f.read(4) in (b"PK\x03\x04", b"PK\x05\x06"), "invalid media archive")
        try:
            with zipfile.ZipFile(f) as z:
                files = z.infolist()
                require(len(files) <= 256 and sum(i.file_size for i in files) <= MEDIA_LIMIT,
                        "oversized media pack")
                seen = set()
                for item in files:
                    path = item.filename
                    parts = path.split("/")
                    name = unicodedata.normalize("NFC", path).casefold()
                    require(path == item.orig_filename and len(path.encode("utf-8")) <= 240 and
                            parts[0] == "assets" and len(parts) > 1 and name not in seen and
                            all(p and not p.startswith(".") and not p.endswith((" ", ".")) for p in parts) and
                            not re.search(r'[\\:*?"<>|\x00-\x1f]', path) and
                            stat.S_IFMT(item.external_attr >> 16) in (0, stat.S_IFREG) and
                            item.compress_type in (zipfile.ZIP_STORED, zipfile.ZIP_DEFLATED) and
                            not item.flag_bits & 1 and 0 < item.file_size <= 16 * 1024 * 1024,
                            "invalid media path or entry")
                    seen.add(name)
                    with z.open(item) as stream:
                        head = stream.read(36)
                        ext = Path(path).suffix
                        require((ext == ".png" and head.startswith(b"\x89PNG\r\n\x1a\n")) or
                                (ext == ".webp" and head[:4] == b"RIFF" and head[8:12] == b"WEBP") or
                                (ext == ".wav" and head[:4] == b"RIFF" and head[8:12] == b"WAVE") or
                                (ext == ".ogg" and head[:5] == b"OggS\x00" and head[28:35] == b"\x01vorbis"),
                                "unsupported media payload")
                        # Force ZIP CRC verification without allocating every resource.
                        while stream.read(65536):
                            pass
        except zipfile.BadZipFile as exc:
            raise ValueError("invalid media archive") from exc


def stage_apk(path, cache, apk, prior):
    # Hotfixes retain the APK. Reuse its inode only after verifying both
    # the source bytes and the new manifest's ordered list of chunks.
    if prior is not None and valid_apk(prior, apk):
        check_artifact(cache, apk)
        try:
            os.link(prior, path)
            return
        except OSError:
            pass  # e.g. a filesystem without hard links
    assemble(path, cache, apk)


def assemble(path, cache, apk):
    with atomic(path) as stream:
        check_artifact(cache, apk, stream)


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
    active = active_version(root, versions, key)
    raw = read_origin(source, "release.json", BLOCK)
    # Only an unchanged remote feed can reuse our verified signature. A direct
    # upload must always supply its own matching pair, even for a recheck.
    if source is None and active and active[1] == raw:
        sig = contents(versions / str(active[0]["sequence"]) / "release.json.sig", 1024)
    else:
        sig = read_origin(source, "release.json.sig", 1024)
    data = verify(key, raw, sig)
    sequence = data["sequence"]
    apk = data["platforms"]["android"]
    if active:
        successor(active[0], data, active[1], raw)
    dest = versions / str(sequence)
    exists = os.path.lexists(dest)
    if exists:
        directory(dest)
        require(contents(dest / "release.json", BLOCK) == raw and
                contents(dest / "release.json.sig", 1024) == sig, "version collision")
    deltas = apk.get("deltas", [])
    blocks = {item["sha256"]: item["size"] for artifact in artifacts(data) for item in artifact["chunks"]}
    with concurrent.futures.ThreadPoolExecutor(max_workers=3) as pool:
        jobs = [pool.submit(fetch_block, cache, source, name, size) for name, size in blocks.items()]
        try:
            sizes = [job.result() for job in concurrent.futures.as_completed(jobs)]
        finally:
            for job in jobs:
                job.cancel()
    sync_dir(cache)
    # Keep patches in the shared, content-addressed cache. Never mark a release
    # current if even one of its signed upgrade paths is incomplete.
    for delta in deltas:
        check_artifact(cache, delta)
    if "assets" in data:
        check_media(cache, data["assets"])
    if not exists:
        staging = Path(tempfile.mkdtemp(prefix=".stage-", dir=versions))
        try:
            prior = None
            if active and active[0]["platforms"]["android"]["build"] == apk["build"]:
                prior = versions / str(active[0]["sequence"]) / "app.apk"
            stage_apk(staging / "app.apk", cache, apk, prior)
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
    print(f"OK sequence={sequence} build={apk['build']} deltas={len(deltas)} blocks={len(blocks)} "
          f"new={sum(bool(x) for x in sizes)} bytes={sum(sizes)} sha256={apk['sha256']}")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--delta-format", action="store_true", help="Report supported APK patch format and exit")
    parser.add_argument("--assets-format", action="store_true", help="Report signed media pack support")
    parser.add_argument("--source-dir", type=Path, help="Offline release folder instead of GitHub")
    parser.add_argument("--root", type=Path, default=Path("/var/lib/zjdd-android"))
    parser.add_argument("--public-key", type=Path, default=Path("/etc/zjdd-android/public.pem"))
    args = parser.parse_args()
    if args.delta_format or args.assets_format:
        print(1)
        return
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
