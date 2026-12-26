"""Check exactly the Android feed and chunks that the JD mirror will accept."""
from pathlib import Path
import sys

from cryptography.hazmat.primitives import serialization
from cryptography.hazmat.primitives.asymmetric import rsa

from mirror.mirror import BLOCK, check_artifact, check_media, contents, directory, require, verify


def check(base, public_key):
    # A Windows workspace can sit under a redirected Documents folder. Resolve
    # the parent, still require a real release folder and a real chunks folder.
    base = base.absolute()
    base = directory(base.parent.resolve(strict=True) / base.name)
    cache = directory(base / "chunks")
    key = serialization.load_pem_public_key(contents(public_key, 16384))
    require(isinstance(key, rsa.RSAPublicKey) and 2048 <= key.key_size <= 8192, "invalid public key")
    plan = verify(key, contents(base / "release.json", BLOCK), contents(base / "release.json.sig", 1024))
    apk = plan["platforms"]["android"]
    deltas = apk.get("deltas", [])
    for artifact in (apk, *deltas):
        check_artifact(cache, artifact)
    if "assets" in plan:
        check_media(cache, plan["assets"])
    print(plan["sequence"], plan["version"], apk["build"], plan["mandatory"], len(apk["chunks"]),
          apk["size"], apk["sha256"], f"deltas={len(deltas)}")


if __name__ == "__main__":
    check(Path(sys.argv[1]), Path(sys.argv[2]))
