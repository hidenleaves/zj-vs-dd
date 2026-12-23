"""Assemble a new offline release directory. Never deploy or modify a previous release."""

from __future__ import annotations

import argparse
import hashlib
import json
import os
from pathlib import Path
import re
import shutil
import stat
import subprocess
import sys
import tempfile
import zipfile

import build_release as release

ROOT = release.ROOT


def run(argv, capture=False):
    env = os.environ.copy()
    env.pop("ZJDD_SIGN_PASSWORD", None)
    return subprocess.run(
        list(map(str, argv)),
        cwd=ROOT,
        env=env,
        check=True,
        stdout=subprocess.PIPE if capture else None,
        text=True,
        encoding="utf8",
        errors="replace",
    ).stdout


def check_web(path):
    with zipfile.ZipFile(path) as z:
        names = set()
        total = 0
        for entry in z.infolist():
            name = entry.filename
            parts = name.removesuffix("/").split("/")
            total += entry.file_size
            if (
                total > 2 * 1024**3
                or any(
                    part in ("", ".", "..")
                    or part.endswith((" ", "."))
                    or release.RESERVED.match(part)
                    for part in parts
                )
                or re.search(r'[\\:*?"<>|\x00-\x1f]', name)
                or name.casefold() in names
                or stat.S_ISLNK(entry.external_attr >> 16)
                or Path(name).suffix.lower()
                in (".pem", ".key", ".p12", ".jks", ".keystore", ".pfx", ".dpapi")
                or parts[-1].lower()
                in (
                    "export_credentials.cfg",
                    "key.properties",
                    "keystore.properties",
                    ".env",
                )
            ):
                raise ValueError(f"Unsafe Web ZIP entry: {name}")
            names.add(name.casefold())
        if "index.html" not in z.namelist() or z.testzip():
            raise ValueError("Expected a complete Web ZIP with index.html at its root")
        html = z.read("index.html").decode("utf-8-sig")
        if re.search(r"""src=["'](?:\./)?index\.js["']""", html):
            for name in ("index.js", "index.wasm", "index.pck"):
                if name not in z.namelist() or not z.getinfo(name).file_size:
                    raise ValueError(f"Missing Web file: {name}")
            return
        loader = re.search(r"""src=["'](?:\./)?(game-([0-9a-f]{20})\.js)["']""", html)
        if not loader:
            raise ValueError("Missing Godot Web loader")
        js = z.read(loader.group(1))
        if hashlib.sha256(js).hexdigest()[:20] != loader.group(2):
            raise ValueError("Changed Web loader")
        marker = b"const files = "
        if marker not in js:
            raise ValueError("Missing Web chunk index")
        manifest = json.loads(js.split(marker, 1)[1].split(b";", 1)[0])
        if not manifest.get("index.wasm") or not manifest.get("index.pck"):
            raise ValueError("Missing Web bootstrap data")
        for rows in manifest.values():
            for digest, size, _ in rows:
                chunk = z.read(digest + ".bin")
                if (
                    len(chunk) != size
                    or hashlib.sha256(chunk).hexdigest()[:32] != digest
                ):
                    raise ValueError(f"Damaged Web chunk {digest}")


def verify_apk(args, path):
    if not args.android_build:
        raise ValueError("Supply --android-build matching versionCode")
    if args.android_release:
        if not args.android_package or not args.android_cert:
            raise ValueError(
                "Supply --android-package and trusted --android-cert for release APK"
            )
        run(
            [
                "pwsh",
                "-NoProfile",
                "-File",
                ROOT / "tools/android/check-release.ps1",
                "-Toolchain",
                args.toolchain,
                "-Apk",
                path,
                "-Package",
                args.android_package,
                "-VersionCode",
                args.android_build,
                "-VersionName",
                args.version,
                "-CertificateSha256",
                args.android_cert,
            ]
        )
        return
    tools = args.toolchain / "sdk/build-tools/36.1.0"
    report = run(
        [
            args.toolchain / "jdk/bin/java.exe",
            "-jar",
            tools / "lib/apksigner.jar",
            "verify",
            "--verbose",
            "--print-certs",
            path,
        ],
        True,
    )
    metadata = run([tools / "aapt.exe", "dump", "badging", path], True)
    certs = re.findall(r"^Signer #\d+ certificate SHA-256 digest: (\w+)", report, re.M)
    if len(certs) != 1 or not re.search(
        r"^Verified using v[23] scheme .*: true$", report, re.M
    ):
        raise ValueError("Expected signed APK")
    if args.android_cert and certs[0].lower() != re.sub(
        r"[:\s]", "", args.android_cert.lower()
    ):
        raise ValueError("Unexpected debug certificate")
    expected = [
        rf"^package: name='org\.zjvsdd\.mobile\.debug' versionCode='{args.android_build}' ",
        r"^native-code:\s+'arm64-v8a'\s*$",
        r"^application-debuggable",
        r"^uses-permission: name='android\.permission\.INTERNET'",
        r"^uses-permission: name='android\.permission\.VIBRATE'",
    ]
    if not all(re.search(pattern, metadata, re.M) for pattern in expected):
        raise ValueError("Debug package, build, ABI or permissions do not match")
    print("DEBUG APK only; signer SHA-256:", certs[0])


def parse(argv=None):
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument(
        "--out", type=Path, required=True, help="New directory outside project"
    )
    parser.add_argument("--key", type=Path, required=True)
    parser.add_argument("--sequence", type=release.positive, required=True)
    parser.add_argument("--version", required=True)
    parser.add_argument("--rules")
    parser.add_argument("--announcement", default="")
    parser.add_argument("--mandatory", action="store_true")
    parser.add_argument("--godot", default=os.environ.get("GODOT_BIN", "godot"))
    parser.add_argument("--toolchain", type=Path, default=ROOT.parent / "toolchain")
    parser.add_argument(
        "--previous", type=Path, help="Prior output for verified incremental reuse"
    )
    for name in ["windows", "web"]:
        group = parser.add_mutually_exclusive_group()
        group.add_argument("--" + name, action="store_true")
        group.add_argument(
            "--" + name + ("-pck" if name == "windows" else "-zip"), type=Path
        )
    group = parser.add_mutually_exclusive_group()
    group.add_argument("--android-debug", type=Path)
    group.add_argument("--android-release", type=Path)
    parser.add_argument("--android-cert")
    parser.add_argument("--android-package")
    parser.add_argument("--assets", type=Path)
    for name in ["windows", "android", "web", "assets"]:
        parser.add_argument("--" + name + "-build", type=release.positive)
    return parser.parse_args(argv)


def channel_rules():
    channel = (ROOT / "scripts/update/channel.gd").read_text(encoding="utf-8-sig")
    return json.loads(
        re.search(r'^const RULES\s*:?=\s*(".*")$', channel, re.M).group(1)
    )


def assemble(args):
    out = args.out.resolve()
    key = args.key.resolve(strict=True)
    if out.exists() or args.out.is_symlink():
        raise FileExistsError(f"Use a fresh --out directory: {out}")
    if key.is_relative_to(out):
        raise ValueError("Keep key outside output")
    if (args.windows or args.web) and (
        out.is_relative_to(ROOT) or key.is_relative_to(ROOT)
    ):
        raise ValueError(
            "Keep build output and signing key outside project during export"
        )
    if args.assets and out.is_relative_to(args.assets.resolve()):
        raise ValueError("Output inside assets")
    if args.web_build and not (args.web or args.web_zip):
        raise ValueError("No Web input")
    args.toolchain = args.toolchain.resolve()
    out.parent.mkdir(parents=True, exist_ok=True)
    with tempfile.TemporaryDirectory(prefix=".pack-", dir=out.parent) as tmp:
        root = Path(tmp)
        stage = root / "release"
        stage.mkdir()
        if args.previous:
            prev = args.previous.resolve(strict=True)
            raw = (prev / "release.json").read_bytes()
            signer = release.signing_key(key)
            signer.public_key().verify(
                (prev / "release.json.sig").read_bytes(),
                raw,
                release.padding.PKCS1v15(),
                release.hashes.SHA256(),
            )
            if json.loads(raw)["sequence"] >= args.sequence:
                raise ValueError("Increase sequence")
        cmd = [
            "--out",
            stage,
            "--key",
            key,
            "--sequence",
            args.sequence,
            "--version",
            args.version,
            "--rules",
            args.rules or channel_rules(),
            "--announcement",
            args.announcement,
        ]
        if args.mandatory:
            cmd.append("--mandatory")
        if args.assets:
            cmd.extend(["--assets", args.assets.resolve()])
        for name in ["windows", "android", "assets"]:
            build = getattr(args, name + "_build")
            if build:
                cmd.extend(["--" + name + "-build", build])
        if args.windows or args.windows_pck:
            pck = args.windows_pck or root / "versus.pck"
            if args.windows:
                run(
                    [
                        args.godot,
                        "--headless",
                        "--path",
                        ROOT,
                        "--export-pack",
                        "Windows Desktop",
                        pck,
                    ]
                )
            with pck.open("rb") as f:
                if f.read(4) != b"GDPC" or pck.stat().st_size < 64:
                    raise ValueError("Missing PCK header")
            cmd.extend(["--windows", pck])
        apk = args.android_debug or args.android_release
        if apk:
            copy = root / "candidate.apk"
            shutil.copyfile(apk, copy)
            verify_apk(args, copy)
            cmd.extend(["--android", copy])
        if args.web or args.web_zip:
            web = stage / "web.zip"
            if args.web:
                run(
                    [
                        sys.executable,
                        "-B",
                        ROOT / "tools/web/build.py",
                        "--godot",
                        args.godot,
                        "--output",
                        web,
                    ]
                )
            else:
                shutil.copyfile(args.web_zip, web)
            check_web(web)
            with web.open("rb") as f:
                digest = hashlib.file_digest(f, "sha256").hexdigest()
            (stage / "web.zip.sha256").write_text(
                f"{digest}  web.zip\n", encoding="ascii"
            )
            cmd.extend(["--web-build", args.web_build or args.sequence])
        plan = release.parse(list(map(str, cmd)))
        stats = release.build(plan, previous=args.previous)
        stage.rename(out)
        return stats


if __name__ == "__main__":
    print(json.dumps(assemble(parse())))
