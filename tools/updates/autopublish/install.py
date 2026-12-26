"""Initialize the trusted local runner outside all game worktrees. Never publish here."""
import argparse
import json
from pathlib import Path
import os
import shutil
import sys
from cryptography.hazmat.primitives import hashes, serialization
from cryptography.hazmat.primitives.serialization import pkcs12
import build
import source
import worker


def credentials(sign):
    # Called by install.ps1. Only check the protected credentials, never write a password.
    password = os.environ.pop("ZJDD_SIGN_PASSWORD").encode()
    key = serialization.load_pem_private_key((sign/"update.pem").read_bytes(), password)
    public = serialization.load_pem_public_key((sign/"public.pem").read_bytes())
    if key.public_key().public_numbers() != public.public_numbers():
        raise ValueError("Manifest key mismatch")
    _, cert, _ = pkcs12.load_key_and_certificates((sign/"android.p12").read_bytes(), password)
    if cert.fingerprint(hashes.SHA256()).hex() != build.CERT:
        raise ValueError("Unexpected certificate")
    print("LOCAL_SIGNING_KEYS_MATCH")


def install(args):
    home = args.home.resolve()
    cfg = json.loads(args.config.read_text(encoding="utf-8-sig"))
    cfg.update(cert=build.CERT, pub=build.PUB, delta=source.DELTA, base=source.BASE,
               remote=source.REMOTE, python=sys.executable)
    worker.configure(cfg)
    if home.exists():
        raise FileExistsError("Use a new installation directory; do not reset publication state")
    for field in ["repo", "git", "pwsh", "toolchain", "godot", "sign", "backup",
                  "channel", "identity", "python"]:
        path = Path(cfg[field])
        if not path.is_absolute() or not path.exists() or home.is_relative_to(path.resolve()):
            raise ValueError("Check local path: " + field)
    if source.git(cfg, "remote", "get-url", "--all", "origin").stdout.decode().strip() != source.REMOTE:
        raise ValueError("Unexpected source repository")
    worker.guard_remote(cfg)
    previous = Path(cfg["channel"])/str(args.sequence)/"release"
    state = worker.init(cfg, previous)
    if not worker.current_jd(previous):
        raise RuntimeError("Local channel baseline is not live")
    # Copy only these reviewed files. Never run a release script supplied by a new push.
    files = ["updates/" + f for f in (
        "apk_delta.py", "build_release.py", "package_release.py", "configure_channel.py",
        "jd/publish-jd.ps1", "jd/verify-release.py", "jd/mirror/mirror.py",
        "autopublish/backup.py", "autopublish/build.py", "autopublish/sign.ps1",
        "autopublish/source.py", "autopublish/worker.py",
        "autopublish/hot_media.py", "autopublish/media_release.py")]
    files += ["android/build-unsigned.ps1", "android/check-release.ps1"]
    home.mkdir(parents=True)
    for file in files:
        dest = home/"tools"/file
        dest.parent.mkdir(parents=True, exist_ok=True)
        shutil.copyfile(build.UPDATES.parent/file, dest)
    worker.save(home/"config.json", cfg)
    worker.save(home/"state.json", state)
    print("Initial live release", state["version"], "no push replayed")


if __name__ == "__main__":
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument("config", type=Path)
    p.add_argument("home", type=Path)
    p.add_argument("sequence", type=int)
    p.add_argument("--check-credentials", action="store_true")
    args = p.parse_args()
    if args.check_credentials:
        credentials(Path(json.loads(args.config.read_text(encoding="utf-8-sig"))["sign"]))
    else:
        install(args)
