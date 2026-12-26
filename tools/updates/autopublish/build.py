"""Isolated Godot ARM64 export. Build and signing tools are pinned at installation."""
from __future__ import annotations
import hashlib
import os
from pathlib import Path
import shutil
import subprocess as sp
import sys
import zipfile

import source
HERE = Path(__file__).resolve().parent
UPDATES = HERE.parent
sys.path.insert(0, str(UPDATES))
import configure_channel
from jd.mirror.mirror import verify, check_artifact, check_media
from cryptography.hazmat.primitives import serialization

JD = "https://117.72.147.114:18443/android"
ORIGINS = [JD, "https://raw.githubusercontent.com/hidenleaves/zj-vs-dd/android-updates"]
CERT = "50e43601f815fe5ed1b41c573d36c144ede8d5ad8d044530fdd03a582b9198df"
PUB = "233d04a2024028b7bfd7a2292b26c010320377cb764a8a9ced9757df2fd6ac18"


def read_signed(cfg, folder, full=False):
    public = (Path(cfg["sign"]) / "public.pem").read_bytes()
    if hashlib.sha256(public).hexdigest() != cfg["pub"]:
        raise ValueError("Unexpected signing public key")
    raw = (folder / "release.json").read_bytes()
    plan = verify(serialization.load_pem_public_key(public), raw, (folder/"release.json.sig").read_bytes())
    if full:
        apk = plan["platforms"]["android"]
        for entry in [apk, *apk.get("deltas", [])]:
            check_artifact(folder / "chunks", entry)
        if "assets" in plan:
            check_media(folder/"chunks", plan["assets"])
    return plan


def next_version(plan):
    x, y, z = map(int, plan["version"].split("."))
    code = 1 + max(plan["sequence"], plan["platforms"]["android"]["build"])
    return code, f"{x}.{y}.{z+1}"


def verify_successor(cfg, previous, folder):
    plan = read_signed(cfg, folder, full=True)
    code, version = next_version(previous)
    apk = plan["platforms"]["android"]
    old = previous["platforms"]["android"]
    if "assets" in plan:
        pack = plan["assets"]
        if (plan["sequence"] != code or pack["build"] != code or pack["base_build"] != old["build"]
                or apk != old or not plan["mandatory"]
                or any(plan[k] != previous[k] for k in ("version", "lobby", "direct", "rules"))):
            raise ValueError("Media update does not match the active APK")
        print("Verified media", code, "base APK", old["build"], pack["size"], "bytes", flush=True)
        return plan
    if ((code, code, version, True) != (plan["sequence"], apk["build"], plan["version"], plan["mandatory"])
            or any(plan[k] != previous[k] for k in ("lobby", "direct", "rules"))):
        raise ValueError("Version, protocol or update policy mismatch")
    for delta in apk.get("deltas", []):
        if (delta["base_build"], delta["base_sha256"]) == (old["build"], old["sha256"]):
            print("Verified delta", old["build"], "->", code, delta["size"], "bytes", flush=True)
            return plan
    raise ValueError("Missing direct delta from live build; refusing full-only release")


def package_media(cfg, temp, media, previous, output):
    plan = read_signed(cfg, previous)
    code, _ = next_version(plan)
    directory = temp/"overlay"
    directory.mkdir()
    for path, data in media.items():
        target = directory/path.removeprefix("assets/")
        if not path.startswith("assets/") or not target.resolve().is_relative_to(directory.resolve()):
            raise ValueError("Invalid overlay path")
        target.parent.mkdir(parents=True, exist_ok=True)
        with target.open("xb") as stream:
            stream.write(data)
    run(cfg["pwsh"], "-NoProfile", "-NonInteractive", "-File", HERE/"sign.ps1",
        "-SignDir", cfg["sign"], "-Destination", output, "-Previous", previous,
        "-Python", cfg["python"], "-Code", code, "-MediaDirectory", directory)
    return verify_successor(cfg, plan, output/"release")


def run(*args, **kwargs):
    if sys.stdout and "stdout" not in kwargs:
        kwargs.update(stdout=sys.stdout, stderr=sp.STDOUT)
    kwargs.setdefault("creationflags", getattr(sp, "CREATE_NO_WINDOW", 0))
    sp.run(list(map(str, args)), check=True, timeout=1200, **kwargs)


def prepare(cfg, files, temp, previous):
    root, output = temp/"game", temp/"export"
    source.export(cfg, files, root)
    tool = Path(cfg["toolchain"])
    sdk = tool / "sdk/build-tools/36.1.0"
    for path in ("android/check-release.ps1", "android/build-unsigned.ps1", "updates/apk_delta.py",
                 "updates/package_release.py", "updates/build_release.py"):
        dest = root/"tools"/path
        dest.parent.mkdir(parents=True, exist_ok=True)
        shutil.copyfile(UPDATES.parent/path, dest)
    code, version = next_version(previous)
    configure_channel.configure(root, ORIGINS, Path(cfg["sign"])/"public.pem",
                                previous["rules"], code, version)
    # Keep any inherited editor paths outside the project, as in the manual export.
    env = dict(os.environ, APPDATA=str(tool/"profile/roaming"), LOCALAPPDATA=str(tool/"profile/local"),
               JAVA_HOME=str(tool/"jdk"), ANDROID_HOME=str(tool/"sdk"), ANDROID_SDK_ROOT=str(tool/"sdk"))
    for attempt in range(2):
        log = temp/"import.log"
        with log.open("wb") as f:
            run(cfg["godot"], "--headless", "--path", root, "--editor", "--import",
                env=env, stdout=f, stderr=sp.STDOUT)
        errors = [line for line in log.read_text(encoding="utf8", errors="replace").splitlines()
                  if line.startswith(("SCRIPT ERROR:", "ERROR:"))]
        if not errors:
            break
        # Godot loads the configured UI font before populating a new import cache.
        if attempt or not all(line.startswith("ERROR:") and "NotoSansSC-VF.ttf" in line for line in errors):
            raise RuntimeError("Godot import errors")
        log.rename(temp/"cold-font.log")
    run(cfg["pwsh"], "-NoProfile", "-NonInteractive", "-File", root/"tools/android/build-unsigned.ps1",
        "-GodotBin", cfg["godot"], "-Toolchain", tool, "-OutDir", output)
    apk = output/"zj-vs-dd-unsigned.apk"
    perms = sp.check_output([sdk/"aapt.exe", "dump", "permissions", apk], timeout=20,
                            creationflags=getattr(sp, "CREATE_NO_WINDOW", 0))
    if b"android.permission.REQUEST_INSTALL_PACKAGES" not in perms:
        raise RuntimeError("Missing Android install permission")
    with zipfile.ZipFile(apk) as z:
        channel = z.read("assets/scripts/update/channel.gdc")
        for name in ["update/apk_delta", "update/policy", "update/android", "autoload/version_client"]:
            z.getinfo("assets/scripts/" + name + ".gdc")
        for value in ORIGINS + [previous["rules"]]:
            if value.encode() not in channel:
                raise RuntimeError("Exported app missing update channel")
    return apk


def package(cfg, temp, apk, previous, output):
    plan = read_signed(cfg, previous)
    code, version = next_version(plan)
    output.mkdir()
    # The scheduler runs pythonw.exe. PowerShell can return before that GUI
    # process finishes, letting the worker dispose of the signed staging tree.
    run(cfg["pwsh"], "-NoProfile", "-NonInteractive", "-File", HERE/"sign.ps1",
        "-SignDir", cfg["sign"], "-Unsigned", apk, "-Destination", output, "-Previous", previous,
        "-Python", cfg["python"], "-Toolchain", cfg["toolchain"], "-Certificate", cfg["cert"],
        "-Version", version, "-Code", code, "-Rules", plan["rules"],
        "-Packager", temp/"game/tools/updates/package_release.py")
    return verify_successor(cfg, plan, output/"release")
