"""Sign one complete Android media overlay without re-signing the APK."""
from __future__ import annotations
import json
import os
from pathlib import Path
import shutil
import sys
import tempfile
import zipfile

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
import build_release as release
from jd.mirror import mirror


def inherited_chunks(old, previous, chunks):
    """Retain exactly the immutable APK/deltas, never a superseded overlay."""
    apk = old["platforms"]["android"]
    for item in [apk, *apk.get("deltas", [])]:
        for part in item["chunks"]:
            name = part["sha256"]
            target = chunks/name
            if target.exists():
                continue
            prior = previous/"chunks"/name
            if release.link(prior) or not prior.is_file():
                raise ValueError("Missing archived APK block")
            try:
                os.link(prior, target)
            except OSError:
                shutil.copyfile(prior, target)
        mirror.check_artifact(chunks, item)


def sign_overlay(key_path, previous, destination, media_dir, sequence):
    key = release.signing_key(key_path)
    public = key.public_key()
    manifest = mirror.verify(public, (previous/"release.json").read_bytes(),
                             (previous/"release.json.sig").read_bytes())
    apk = manifest["platforms"]["android"]
    if sequence != max(manifest["sequence"], apk["build"]) + 1 or not manifest["mandatory"]:
        raise ValueError("Incorrect base for media update")
    if not media_dir.is_dir() or release.link(media_dir):
        raise ValueError("Expected a local overlay")
    output = destination/"release"
    chunks = output/"chunks"
    chunks.mkdir(parents=True)
    inherited_chunks(manifest, previous, chunks)
    stats = dict(new=0, new_bytes=0, reused=0)
    with tempfile.TemporaryFile(dir=destination) as stream:
        if any(media_dir.iterdir()):
            release.asset_zip(media_dir, stream)
        elif "assets" in manifest:
            # Empty overlay explicitly restores this APK's own media.
            with zipfile.ZipFile(stream, "w", allowZip64=False):
                pass
        else:
            raise ValueError("No change to APK media")
        stream.seek(0)
        pack = release.package(stream, "pack", sequence, chunks, stats)
    pack["base_build"] = apk["build"]
    mirror.check_media(chunks, pack)
    updated = dict(manifest, sequence=sequence, assets=pack,
                   announcement="本次仅更新游戏素材，无需安装应用。")
    body = (json.dumps(updated, ensure_ascii=False, sort_keys=True, separators=(",", ":")) + "\n").encode()
    if len(body) > release.BLOCK:
        raise ValueError("Manifest too large")
    signature = key.sign(body, release.padding.PKCS1v15(), release.hashes.SHA256())
    mirror.verify(public, body, signature)
    release.replace(output/"release.json.sig", signature)
    release.replace(output/"release.json", body)
    print("SIGNED_MEDIA", sequence, "base", apk["build"], "bytes", pack["size"],
          "new_bytes", stats["new_bytes"], flush=True)


if __name__ == "__main__":
    sign_overlay(*(Path(p) for p in sys.argv[1:5]), int(sys.argv[5]))
