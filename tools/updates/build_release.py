"""Offline release packager. Sign the exact UTF-8 bytes consumed by the updater."""

from __future__ import annotations

import argparse
import hashlib
import io
import json
import os
import re
import stat
import tempfile
import unicodedata
import wave
import zipfile
from pathlib import Path

from cryptography.hazmat.primitives import hashes, serialization
from cryptography.hazmat.primitives.asymmetric import padding, rsa
from PIL import Image

if __package__:
    from . import apk_delta
else:
    import apk_delta

ROOT = Path(__file__).resolve().parents[2]
MIB = 1024 * 1024
BLOCK = 2 * MIB
MAX_FILE = 16 * MIB
MAX_TOTAL = 64 * MIB
MAX_COUNT = 256
RESERVED = re.compile(r"(?:CON|PRN|AUX|NUL|COM[1-9¹²³]|LPT[1-9¹²³])(?:\.|$)", re.I)


def protocols(path=ROOT / "scripts/net/protocol.gd"):
    text = path.read_text(encoding="utf-8-sig")
    values = []
    for name in ("VERSION", "DIRECT_VERSION"):
        found = re.findall(rf"^const\s+{name}\s*:?=\s*(\d+)\s*(?:#.*)?$", text, re.M)
        if len(found) != 1 or int(found[0]) < 1:
            raise ValueError(f"Cannot read {name} from {path}")
        values.append(int(found[0]))
    return tuple(values)


def link(path):
    return path.is_symlink() or bool(
        getattr(path.lstat(), "st_file_attributes", 0)
        & stat.FILE_ATTRIBUTE_REPARSE_POINT
    )


def media(name, data):
    ext = Path(name).suffix
    try:
        if ext in (".png", ".webp"):
            with Image.open(io.BytesIO(data), formats=[ext[1:].upper()]) as image:
                if ext == ".png" and not data.endswith(
                    b"\x00\x00\x00\x00IEND\xaeB`\x82"
                ):
                    raise ValueError(f"PNG trailing data: {name}")
                if ext == ".webp" and int.from_bytes(data[4:8], "little") + 8 != len(
                    data
                ):
                    raise ValueError(f"WebP trailing data: {name}")
                if (
                    max(image.width, image.height) > 4096
                    or getattr(image, "n_frames", 1) != 1
                ):
                    raise ValueError(f"Unsupported dimensions/animation: {name}")
                image.load()
            return
        if (
            ext == ".wav"
            and data[:4] == b"RIFF"
            and int.from_bytes(data[4:8], "little") + 8 == len(data)
        ):
            with wave.open(io.BytesIO(data), "rb") as audio:
                count = audio.getnframes()
                if (
                    count > 0
                    and len(audio.readframes(count))
                    == count * audio.getnchannels() * audio.getsampwidth()
                ):
                    return
        if (
            ext == ".ogg"
            and data[:5] == b"OggS\x00"
            and len(data) > 58
            and data[28:35] == b"\x01vorbis"
        ):
            # Check page framing and reject appended non-Ogg payloads.
            pos = 0
            while pos < len(data):
                if data[pos : pos + 5] != b"OggS\x00" or pos + 27 > len(data):
                    break
                end = pos + 27 + data[pos + 26]
                pos = end + sum(data[pos + 27 : end])
            if pos == len(data) and data.rfind(b"OggS") > 0:
                return
    except (OSError, EOFError, wave.Error, Image.DecompressionBombError) as exc:
        raise ValueError(f"Invalid media: {name}") from exc
    raise ValueError(f"Unsupported or invalid media: {name}")


def asset_zip(source: Path, dest):
    """Source corresponds to res://assets; emit files only, no metadata or links."""
    if not source.is_dir() or link(source):
        raise ValueError("Expected a local asset directory")
    files = {}
    total = 0

    def visit(directory):
        nonlocal total
        for entry in directory.iterdir():
            n = entry.name
            if (
                link(entry)
                or n.startswith(".")
                or n.endswith((" ", "."))
                or RESERVED.match(n)
                or re.search(r'[\\:*?"<>|\x00-\x1f]', n)
            ):
                raise ValueError(f"Unsafe asset path: {entry}")
            name = "assets/" + entry.relative_to(source).as_posix()
            if len(name.encode("utf-8")) > 240:
                raise ValueError("Asset path too long")
            if entry.is_dir():
                visit(entry)
                continue
            if not entry.is_file() or entry.suffix not in (
                ".png",
                ".webp",
                ".ogg",
                ".wav",
            ):
                raise ValueError(f"Only PNG/WebP/Ogg/WAV allowed: {name}")
            key = unicodedata.normalize("NFC", name).casefold()
            if key in files:
                raise ValueError(f"Duplicate asset: {name}")
            size = entry.stat().st_size
            total += size
            if (
                size < 1
                or size > MAX_FILE
                or total > MAX_TOTAL
                or len(files) >= MAX_COUNT
            ):
                raise ValueError("Asset size/count out of range")
            files[key] = (name, entry, size)

    visit(source)
    if not files:
        raise ValueError("Empty asset directory")
    with zipfile.ZipFile(dest, "w", allowZip64=False) as archive:
        for name, entry, size in sorted(files.values()):
            with entry.open("rb") as f:
                data = f.read(size + 1)
            if len(data) != size:
                raise ValueError(f"Asset changed: {name}")
            media(name, data)
            info = zipfile.ZipInfo(name)  # fixed timestamp, no platform metadata
            info.create_system = 3
            info.external_attr = (stat.S_IFREG | 0o644) << 16
            archive.writestr(
                info, data, compress_type=zipfile.ZIP_DEFLATED, compresslevel=6
            )


def replace(path: Path, data: bytes):
    with tempfile.NamedTemporaryFile(dir=path.parent, delete=False) as f:
        tmp = Path(f.name)
        try:
            f.write(data)
        except BaseException:
            f.close()
            tmp.unlink(missing_ok=True)
            raise
    try:
        os.replace(tmp, path)
    finally:
        tmp.unlink(missing_ok=True)


def package(stream, kind, build, folder, stats, previous=None):
    digest = hashlib.sha256()
    total = 0
    parts = []
    while data := stream.read(BLOCK):
        total += len(data)
        digest.update(data)
        h = hashlib.sha256(data).hexdigest()
        target = folder / h
        if target.is_symlink() or (target.exists() and link(target)):
            raise ValueError("Unsafe chunk path")
        if previous and not target.exists():
            prior = previous / "chunks" / h
            if (
                prior.is_file()
                and not link(prior)
                and prior.stat().st_size == len(data)
                and prior.read_bytes() == data
            ):
                replace(target, data)
        if (
            target.is_file()
            and target.stat().st_size == len(data)
            and target.read_bytes() == data
        ):
            stats["reused"] += 1
        else:
            replace(target, data)
            stats["new"] += 1
            stats["new_bytes"] += len(data)
        parts.append({"sha256": h, "size": len(data)})
    if not total:
        raise ValueError(f"Empty {kind}")
    return {
        "kind": kind,
        "build": build,
        "sha256": digest.hexdigest(),
        "size": total,
        "chunks": parts,
    }


def positive(value):
    n = int(value)
    if not 0 < n <= 2147483647:
        raise argparse.ArgumentTypeError("Expected positive integer")
    return n


def history_options(parser):
    parser.add_argument(
        "--previous",
        type=Path,
        help="Previous signed release for chunk reuse and APK deltas",
    )
    parser.add_argument(
        "--android-history",
        action="append",
        type=Path,
        default=[],
        metavar="DIR",
        help="Additional signed release directory to consider as a base (repeatable)",
    )


def parse(argv=None):
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument("--out", type=Path, required=True)
    p.add_argument(
        "--key",
        type=Path,
        required=True,
        help="External RSA private PEM, at least 2048 bits",
    )
    p.add_argument("--sequence", type=positive, required=True)
    p.add_argument("--version", required=True)
    p.add_argument("--rules", required=True)
    p.add_argument("--announcement", default="")
    p.add_argument("--mandatory", action="store_true")
    history_options(p)
    for platform in ("windows", "android", "assets"):
        p.add_argument("--" + platform, type=Path)
        p.add_argument("--" + platform + "-build", type=positive)
    p.add_argument("--web-build", type=positive)
    args = p.parse_args(argv)
    if not re.fullmatch(r"(?:0|[1-9][0-9]*)(?:\.(?:0|[1-9][0-9]*)){2}", args.version):
        p.error("--version requires a numeric version such as 1.2.3")
    if (
        not args.rules.strip()
        or max(len(args.rules), len(args.version)) > 96
        or len(args.announcement) > 1024
    ):
        p.error(
            "Expected nonempty rules, 96 chars maximum for rules/version and 1024 for announcement"
        )
    if not any((args.windows, args.android, args.assets, args.web_build)):
        p.error("No payload supplied")
    if args.android_history and not args.android:
        p.error("--android-history requires an Android APK")
    for name in ("windows", "android", "assets"):
        path = getattr(args, name)
        number = getattr(args, name + "_build")
        if path is None and number:
            p.error(f"--{name}-build requires --{name}")
        if path and not number:
            setattr(args, name + "_build", args.sequence)
    return args


def signing_key(path):
    password = os.environ.get("ZJDD_SIGN_PASSWORD")
    key = serialization.load_pem_private_key(
        path.read_bytes(), password.encode() if password else None
    )
    if not isinstance(key, rsa.RSAPrivateKey) or not 2048 <= key.key_size <= 8192:
        raise ValueError("Expected RSA key between 2048 and 8192 bits")
    return key


def _history_dirs(anchor):
    """Look only in this channel's numbered layout. The folder number need
    not match versionCode (e.g. 13/release contains the official build 14).
    """
    nested = anchor.name == "release"
    folder = anchor.parent if nested else anchor
    if folder.name.isdecimal() and folder.parent.is_dir():
        for entry in folder.parent.iterdir():
            if not entry.name.isdecimal() or link(entry) or not entry.is_dir():
                continue
            candidate = entry / "release" if nested else entry
            if candidate != anchor and (candidate / "release.json").is_file():
                yield candidate


def _signed_history(path, key):
    manifest = path / "release.json"
    sig = path / "release.json.sig"
    if (
        any(link(p) for p in (path, manifest, sig))
        or manifest.stat().st_size > BLOCK
        or sig.stat().st_size > 1024
    ):
        raise ValueError(f"Unsafe historical release: {path}")
    raw = manifest.read_bytes()
    key.verify(sig.read_bytes(), raw, padding.PKCS1v15(), hashes.SHA256())
    data = json.loads(raw)
    if data["schema"] != 1 or type(data["sequence"]) is not int or data["sequence"] < 1:
        raise ValueError(f"Invalid historical release: {path}")
    return data


def _bases(args, key, previous, anchor):
    paths = [previous] if previous else []
    if args.android:
        paths.extend(args.android_history)
        paths.extend(_history_dirs(anchor))
        if previous:
            paths.extend(p for p in _history_dirs(previous) if p != anchor)
    bases = {}
    for path in dict.fromkeys(paths):
        if path == anchor:
            raise ValueError("Do not use the output as historical input")
        data = _signed_history(path, key)
        if data["sequence"] >= args.sequence:
            raise ValueError(f"Increase sequence beyond {path}")
        apk = data["platforms"].get("android")
        if not args.android or not apk:
            continue
        build = apk["build"]
        if (
            apk["kind"] != "apk"
            or type(build) is not int
            or build < 1
            or type(apk["size"]) is not int
            or not 0 < apk["size"] <= 1024 * MIB
            or not re.fullmatch("[0-9a-f]{64}", apk["sha256"])
        ):
            raise ValueError(f"Invalid historical APK metadata: {path}")
        if build == args.android_build:
            # A new announcement can republish the same signed binary.
            with args.android.open("rb") as f:
                if hashlib.file_digest(f, "sha256").hexdigest() == apk["sha256"]:
                    continue
        if build >= args.android_build:
            raise ValueError(f"Increase Android build beyond {path}")
        if build in bases and bases[build][1]["sha256"] != apk["sha256"]:
            raise ValueError(f"Conflicting APKs for Android build {build}")
        bases.setdefault(build, (path, apk, data["version"]))
    return [bases[n] for n in sorted(bases, reverse=True)[: apk_delta.MAX_BASES]]


def _base_apk(folder, apk, version, scratch):
    """Use local archive only when byte-identical to the signed release."""
    if re.fullmatch(r"[0-9]+\.[0-9]+\.[0-9]+", version):
        for local in (
            folder / "ZJ-VS-DD.apk",
            folder.parent / f"ZJ-VS-DD-{version}.apk",
        ):
            if (
                local.is_file()
                and not link(local)
                and local.stat().st_size == apk["size"]
            ):
                with local.open("rb") as f:
                    if hashlib.file_digest(f, "sha256").hexdigest() == apk["sha256"]:
                        return local
    chunks = folder / "chunks"
    if link(chunks) or not 0 < len(apk["chunks"]) <= 4096:
        raise ValueError("Invalid base chunk directory or count")
    digest = hashlib.sha256()
    with scratch.open("wb") as dest:
        for block in apk["chunks"]:
            n, sha = block["size"], block["sha256"]
            if (
                not re.fullmatch("[0-9a-f]{64}", sha)
                or type(n) is not int
                or not 0 < n <= BLOCK
                or dest.tell() + n > apk["size"]
            ):
                raise ValueError("Invalid base chunk description")
            source = chunks / sha
            if link(source) or not source.is_file() or source.stat().st_size != n:
                raise ValueError(f"Invalid base chunk: {sha}")
            with source.open("rb") as f:
                data = f.read(n + 1)
            if len(data) != n or hashlib.sha256(data).hexdigest() != sha:
                raise ValueError(f"Corrupt base chunk: {sha}")
            digest.update(data)
            dest.write(data)
        if dest.tell() != apk["size"] or digest.hexdigest() != apk["sha256"]:
            raise ValueError("Historical APK differs from signed manifest")
    return scratch


def _deltas(target, apk, bases, chunks, stats, previous):
    target_index = apk_delta.index(target)
    stats["android_deltas"] = {}
    seen = {apk["sha256"]}
    with tempfile.TemporaryDirectory(dir=chunks.parent) as temp:
        for folder, base, version in bases:
            if base["sha256"] in seen:
                raise ValueError("Identical APK digest for different Android builds")
            seen.add(base["sha256"])
            path = _base_apk(folder, base, version, Path(temp) / "base.apk")
            with tempfile.TemporaryFile(dir=temp) as stream:
                if not apk_delta.create(
                    path, target, stream, target_index=target_index
                ):
                    stats["android_deltas"][base["build"]] = "full"
                    continue
                apk_delta.verify(path, stream, apk["size"], apk["sha256"])
                delta = package(
                    stream, "apk_delta", apk["build"], chunks, stats, previous
                )
                delta.update(
                    format=1,
                    base_build=base["build"],
                    base_sha256=base["sha256"],
                    base_size=base["size"],
                )
                apk.setdefault("deltas", []).append(delta)
                stats["android_deltas"][base["build"]] = delta["size"]


def build(args, previous=None, *, history_anchor=None):
    out = args.out.resolve()
    if args.key.resolve().is_relative_to(out):
        raise ValueError("Private key must be outside output")
    if args.assets and out.is_relative_to(args.assets.resolve()):
        raise ValueError("Output inside assets")
    key = signing_key(args.key)
    previous = previous or args.previous
    if previous:
        previous = previous.absolute()
    bases = _bases(args, key.public_key(), previous, history_anchor or out)
    lobby, direct = protocols()
    manifest = {
        "schema": 1,
        "sequence": args.sequence,
        "version": args.version,
        "lobby": lobby,
        "direct": direct,
        "rules": args.rules,
        "announcement": args.announcement,
        "mandatory": args.mandatory,
        "platforms": {},
    }
    stats = {"new": 0, "new_bytes": 0, "reused": 0}
    out.mkdir(parents=True, exist_ok=True)
    chunks = out / "chunks"
    chunks.mkdir(exist_ok=True)
    if link(chunks):
        raise ValueError("Unsafe chunk directory")
    for name, kind in (("windows", "pck"), ("android", "apk")):
        path = getattr(args, name)
        if path:
            if (
                not path.is_file()
                or path.suffix.lower() != "." + kind
                or path.stat().st_size > 1024 * MIB
            ):
                raise ValueError(f"Expected .{kind} file of at most 1 GiB")
            with path.open("rb") as f:
                manifest["platforms"][name] = package(
                    f, kind, getattr(args, name + "_build"), chunks, stats, previous
                )
            if name == "android" and bases:
                _deltas(
                    path, manifest["platforms"][name], bases, chunks, stats, previous
                )
    if args.web_build:
        manifest["platforms"]["web"] = {"kind": "reload", "build": args.web_build}
    if args.assets:
        with tempfile.TemporaryFile(dir=out) as f:
            asset_zip(args.assets, f)
            f.seek(0)
            manifest["assets"] = package(
                f, "pack", args.assets_build, chunks, stats, previous
            )
    body = (
        json.dumps(manifest, ensure_ascii=False, separators=(",", ":"), sort_keys=True)
        + "\n"
    ).encode()
    if len(body) > BLOCK:
        raise ValueError("Signed release would exceed the client manifest size limit")
    sig = key.sign(body, padding.PKCS1v15(), hashes.SHA256())
    key.public_key().verify(sig, body, padding.PKCS1v15(), hashes.SHA256())
    release = out / "release.json"
    if release.is_symlink() or (release.exists() and link(release)):
        raise ValueError("Unsafe manifest path")
    if release.exists():
        previous = release.read_bytes()
        if body != previous and json.loads(previous)["sequence"] >= args.sequence:
            raise ValueError("Increase sequence for changed release")
    replace(out / "release.json.sig", sig)
    replace(release, body)
    return stats


if __name__ == "__main__":
    try:
        print(json.dumps(build(parse())))
    except (OSError, ValueError, TypeError, KeyError) as exc:
        raise SystemExit(f"Release failed: {exc}")
