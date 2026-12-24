"""Build and replay ZJDELTA1 streams for APKs. No ZIP extraction or re-signing.

Reuse compressed entries by content. Preserve ZIP headers, alignment, signing
blocks and the directory literally so the result is the original signed APK.
The signed release manifest binds the base, stream and target hashes and sizes.
"""

import hashlib
import struct
import zipfile
import zlib

MAGIC = b"ZJDELTA1"
FRAME = 1 << 20
PACKED = FRAME + 1024
LIMIT = 64 << 20
MAX_BASES = 5
PAIR = struct.Struct("<II")
LENGTH = struct.Struct("<I")


def _read(stream, length):
    data = stream.read(length)
    if len(data) != length:
        raise ValueError("Truncated APK or patch")
    return data


def _hash_range(stream, size, digest):
    while size:
        n = min(FRAME, size)
        digest.update(_read(stream, n))
        size -= n


def index(path):
    """Sorted list of compressed payload offsets, lengths and digests."""
    result = []
    with path.open("rb") as f, zipfile.ZipFile(f) as z:
        end = 0
        for entry in sorted(z.infolist(), key=lambda i: i.header_offset):
            if entry.header_offset < end:
                raise ValueError("Overlapping APK entries")
            f.seek(entry.header_offset)
            header = _read(f, 30)
            if not header.startswith(b"PK\x03\x04"):
                raise ValueError("Invalid ZIP local header")
            name, extra = struct.unpack_from("<HH", header, 26)
            offset = f.tell() + name + extra
            size = entry.compress_size
            end = offset + size
            if end > z.start_dir:
                raise ValueError("ZIP payload out of bounds")
            if size < 64:
                continue
            f.seek(offset)
            h = hashlib.sha256()
            _hash_range(f, size, h)
            result.append((offset, size, h.digest()))
    return result


def _frames(target, entries, bank):
    """Never split a command across frames, even when a literal is huge."""
    cursor = 0
    raw = bytearray()
    total = target.stat().st_size
    with target.open("rb") as f:
        for pos, length, digest in [*entries, (total, 0, None)]:
            source = bank.get((length, digest))
            if length and source is None:
                continue
            f.seek(cursor)
            while cursor < pos:
                if len(raw) + 5 >= FRAME:
                    yield raw
                    raw = bytearray()
                n = min(pos - cursor, FRAME - len(raw) - 5)
                raw.extend(b"L" + LENGTH.pack(n))
                raw.extend(_read(f, n))
                cursor += n
            if length:
                if len(raw) + 9 > FRAME:
                    yield raw
                    raw = bytearray()
                raw.extend(b"C" + PAIR.pack(source, length))
                cursor += length
        if raw:
            yield raw


def create(base_path, target_path, patch_stream, *, target_index=None):
    """Return False for an uneconomical patch. Keep only a frame in RAM."""
    limit = min(LIMIT, target_path.stat().st_size - 1)
    if target_index is None:
        target_index = index(target_path)
    bank = {(n, h): pos for pos, n, h in index(base_path)}
    patch_stream.seek(0)
    patch_stream.truncate()
    patch_stream.write(MAGIC)
    for raw in _frames(target_path, target_index, bank):
        packed = zlib.compress(raw, 9)
        if len(packed) > PACKED or patch_stream.tell() + 8 + len(packed) > limit:
            patch_stream.seek(0)
            patch_stream.truncate()
            return False
        patch_stream.write(PAIR.pack(len(raw), len(packed)))
        patch_stream.write(packed)
    patch_stream.seek(0)
    return True


def verify(base_path, patch_stream, target_size, target_sha256):
    """Replay the serialized commands directly into SHA-256 before publishing."""
    patch_stream.seek(0)
    if _read(patch_stream, len(MAGIC)) != MAGIC:
        raise ValueError("Invalid patch header")
    size = 0
    digest = hashlib.sha256()
    with base_path.open("rb") as base:
        while header := patch_stream.read(PAIR.size):
            if len(header) != PAIR.size:
                raise ValueError("Truncated frame")
            n, packed = PAIR.unpack(header)
            if not 0 < n <= FRAME or not 0 < packed <= PACKED:
                raise ValueError("Invalid frame size")
            decoder = zlib.decompressobj()
            raw = decoder.decompress(_read(patch_stream, packed), n + 1)
            if len(raw) != n or not decoder.eof or decoder.unused_data:
                raise ValueError("Invalid compressed frame")
            pos = 0
            while pos < n:
                op = raw[pos]
                pos += 1
                if op == ord("C") and pos + 8 <= n:
                    offset, length = PAIR.unpack_from(raw, pos)
                    pos += 8
                    if length == 0 or size + length > target_size:
                        raise ValueError("Invalid copy length")
                    base.seek(offset)
                    _hash_range(base, length, digest)
                elif op == ord("L") and pos + 4 <= n:
                    (length,) = LENGTH.unpack_from(raw, pos)
                    pos += 4
                    if length == 0 or pos + length > n or size + length > target_size:
                        raise ValueError("Invalid literal length")
                    digest.update(raw[pos : pos + length])
                    pos += length
                else:
                    raise ValueError("Invalid patch command")
                size += length
    if size != target_size or digest.hexdigest() != target_sha256:
        raise ValueError("Patch did not reproduce signed APK")
    patch_stream.seek(0)
