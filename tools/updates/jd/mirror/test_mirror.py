"""Offline validation against a signed production release. No network or private key needed."""
import contextlib
import copy
import hashlib
import os
from pathlib import Path
import sys
import tempfile
from unittest.mock import patch

from cryptography.exceptions import InvalidSignature
from cryptography.hazmat.primitives import serialization

import mirror


def rejects(f, *args):
    try:
        f(*args)
    except (ValueError, InvalidSignature, FileNotFoundError):
        return
    raise AssertionError(f"expected rejection by {f.__name__}")


def check(source, pubkey):
    key = serialization.load_pem_public_key(pubkey.read_bytes())
    raw = (source / "release.json").read_bytes()
    sig = (source / "release.json.sig").read_bytes()
    data = mirror.verify(key, raw, sig)
    rejects(mirror.verify, key, raw + b" ", sig)
    rejects(mirror.verify, key, raw, bytes(len(sig)))
    rejects(mirror.successor, data, data, raw, raw + b" ")
    earlier = copy.deepcopy(data)
    earlier["sequence"] -= 1
    rejects(mirror.successor, data, earlier, raw, b"new")
    bad = copy.deepcopy(data)
    bad["sequence"] += 1
    bad["platforms"]["android"]["sha256"] = "0" * 64
    rejects(mirror.successor, data, bad, raw, b"new")
    bad["platforms"]["android"]["build"] -= 1
    rejects(mirror.successor, data, bad, raw, b"new")
    # On Windows the computer account may not have CreateSymbolicLink permission.
    with tempfile.TemporaryDirectory(dir=Path(__file__).parent) as tmp, contextlib.ExitStack() as stack:
        root = Path(tmp).resolve()
        current = root / "current"
        if os.name == "nt":
            def fake_switch(base, sequence):
                (base / "current").write_text(f"versions/{sequence}")
            original = os.readlink
            stack.enter_context(patch.object(mirror, "sync_dir", lambda _: None))
            stack.enter_context(patch.object(mirror, "switch", fake_switch))
            stack.enter_context(patch.object(os, "readlink", lambda p: current.read_text()
                                               if p == current else original(p)))
        else:
            stack.enter_context(mirror.lock(root))
        apk = data["platforms"]["android"]
        first = apk["chunks"][0]
        # Invalid source must never be promoted.
        read_origin = mirror.read_origin
        def broken(folder, name, limit):
            if name == "chunks/" + first["sha256"]:
                return bytes(first["size"])
            return read_origin(folder, name, limit)
        with patch.object(mirror, "read_origin", broken):
            rejects(mirror.mirror, root, key, source)
            assert not current.exists()
        mirror.mirror(root, key, source)
        directory = root / os.readlink(current)
        assert mirror.valid_apk(directory / "app.apk", apk)
        assert (directory / "release.json").read_bytes() == raw
        assert (directory / "release.json.sig").read_bytes() == sig
        with patch.object(mirror, "read_origin", wraps=read_origin) as get:
            mirror.mirror(root, key, source)
            assert get.call_count == 2  # only the index and signature
        path = root / "chunks" / first["sha256"]
        path.write_bytes(b"corrupt cache")
        with patch.object(mirror, "read_origin", wraps=read_origin) as get:
            mirror.mirror(root, key, source)
            assert get.call_count == 3
            assert hashlib.sha256(path.read_bytes()).hexdigest() == first["sha256"]
        # The active release survives a bad local signature and unsafe pointer.
        with patch.object(mirror, "read_origin", side_effect=[raw, b"!"]):
            rejects(mirror.mirror, root, key, source)
        assert (directory / "release.json").read_bytes() == raw
        with patch.object(os, "readlink", return_value="../other"):
            rejects(mirror.active_version, root, root / "versions", key)
        if os.name != "nt":
            path.unlink()
            path.symlink_to(directory / "release.json")
            rejects(mirror.mirror, root, key, source)
    print("PASS offline mirror", "native Linux switch" if os.name != "nt" else "Windows simulated switch")


if __name__ == "__main__":
    check(Path(sys.argv[1]), Path(sys.argv[2]))
