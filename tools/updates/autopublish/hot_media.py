"""Decide whether the *entire* diff from the installed APK can be a media overlay.

Only inspect blobs from source.compose, never the current checkout. Any uncertainty
about resource loading, import transforms or paths sends the whole change to APK.
"""
from __future__ import annotations

from io import BytesIO
import json
from pathlib import Path
import re
import sys
import unicodedata
import wave

from PIL import Image

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
import build_release as pack

_EXT = {".png": "texture", ".webp": "texture", ".wav": "wav", ".ogg": "oggvorbisstr"}
_REFERENCES = (".gd", ".gdshader", ".gdshaderinc", ".tscn", ".tres", ".godot", ".cfg")
_QUOTED = re.compile(r"""["']([^'"\r\n]+)["']""")
_CALL = re.compile(r"\b(preload|load|load_threaded_request)\s*\(([^)]*)\)")
_STRING_CONST = re.compile(r"""(?m)^\s*const\s+(\w+)[\s:\w]*?=\s*["']([^'"\r\n]+)["']""")
# Settings that cannot be reproduced by Media.decode on a PNG/WebP/PCM/Vorbis file.
_DEFAULTS = {
    "texture": {
        "process/size_limit": "0", "mipmaps/generate": "false",
        "process/premult_alpha": "false", "process/normal_map_invert_y": "false",
        "compress/normal_map": "0", "compress/channel_pack": "0",
        **{"process/channel_remap/" + channel: str(i)
           for i, channel in enumerate(("red", "green", "blue", "alpha"))},
    },
    "wav": {
        "force/8_bit": "false", "force/mono": "false", "force/max_rate": "false",
        "edit/trim": "false", "edit/normalize": "false", "edit/loop_mode": "0",
        "edit/loop_begin": "0", "edit/loop_end": "-1",
    },
    "oggvorbisstr": {"loop": "false", "loop_offset": "0", "bpm": "0", "beat_count": "0"},
}


def _media_path(name):
    return (name.startswith("assets/") and Path(name).suffix in _EXT
            and len(name.encode()) <= 240 and not re.search(r'[\\:*?"<>|\x00-\x1f]', name)
            and all(part and not part.startswith(".") and not part.endswith((" ", "."))
                    and not pack.RESERVED.match(part) for part in name.split("/")))


def _import_uid(name, text):
    settings = dict(re.findall(r'(?m)^([\w/]+)\s*=\s*(.*?)\s*$', text))
    importer = _EXT[Path(name).suffix]
    if (settings.get("source_file") != '"res://' + name + '"'
            or settings.get("importer") != '"' + importer + '"'
            or any(settings.get(k, v) != v for k, v in _DEFAULTS[importer].items())):
        return None
    return settings.get("uid", "").strip('"')


def _script_refs(text, lazy, fixed):
    """Resolve literal and simple constant paths, not arbitrary GDScript."""
    # Inactive examples in comments are not evidence of a runtime dependency.
    text = re.sub(r"(?m)#.*$", "", text)
    constants = dict(_STRING_CONST.findall(text))
    for op, args in _CALL.findall(text):
        arg = args.split(",", 1)[0].strip()
        parts = []
        for term in arg.split("+"):
            term = term.strip()
            literal = _QUOTED.fullmatch(term)
            value = literal[1] if literal else constants.get(term)
            if not value:
                break
            parts.append(value)
        else:
            path = "".join(parts)
            if op == "preload" or "CACHE_MODE_" in args or "Image.load" in text:
                fixed.add(path)
            else:
                lazy.add(path)
    if re.search(r"FileAccess\.|Image\.load|load_from_file\(|CACHE_MODE_(IGNORE|REPLACE)", text):
        fixed.update(_QUOTED.findall(text))


def _constant(text, name):
    # Roster and stage tables use plain literal arrays/dictionaries. Unknown
    # expressions do not count as proof that a resource is loaded at runtime.
    match = re.search(r"(?s)\bconst\s+" + name + r"\s*:?=\s*(\[.*?\]|\{.*?\})", text)
    if match:
        try:
            return json.loads(re.sub(r",\s*([\]}])", r"\1", match[1]))
        except ValueError:
            pass
    return []


def _dynamic_refs(sources, lazy):
    """Only expand known dynamic lookups that use ResourceLoader's default cache."""
    roster = sources.get("scripts/characters/roster.gd", "")
    loader = sources.get("scripts/select/match_loader.gd", "")
    ids = _constant(roster, "IDS")
    if 'load("res://assets/ui/select_fx/cards/"+Roster.IDS[id]+".webp")' in sources.get(
            "scripts/select/relay_stage.gd", ""):
        lazy.update("res://assets/ui/select_fx/cards/" + id + ".webp" for id in ids)
    if ("ResourceLoader.load(path)" not in loader or "Roster.resources(" not in loader
            or "CACHE_MODE_" in loader):
        return
    if '"res://assets/"+asset' in roster:
        lazy.update("res://assets/" + item for item in _QUOTED.findall(roster)
                    if item.startswith(("characters/", "arena/", "audio/", "vfx/")))
    if '"res://assets/characters/"+id+"/finish/"+file' in roster:
        for id, files in dict(_constant(roster, "CARD_FILES")).items():
            if id in ids:
                lazy.update("res://assets/characters/" + id + "/finish/" + file for file in files)
    if "FINALE_ROOT+file" in roster:
        lazy.update("res://assets/characters/qingya/finish/" + file
                    for file in _constant(roster, "FINALE_FILES"))
    if 'RIVER_ROOT+file' in roster:
        lazy.update("res://assets/characters/yanqiu/finish/" + file
                    for file in ("opening.webp", "foley.ogg"))
    if '"res://assets/characters/yanqiu/audio/"+cue+".wav"' in roster:
        lazy.update("res://assets/characters/yanqiu/audio/" + cue + ".wav"
                    for cue in _constant(roster, "INK_CUES"))
    if '"res://assets/audio/combat/voices/"+id+".wav"' in roster:
        lazy.update("res://assets/audio/combat/voices/" + id + ".wav" for id in ids)
    if 'ROOT+"arena/painted/"' in loader:
        stages = sources.get("scripts/combat/stage_platforms.gd", "")
        for i, scene in enumerate(_constant(stages, "SCENERY")):
            lazy.add("res://assets/arena/painted/" + scene + ".webp")
            lazy.add(f"res://assets/arena/painted/ledge_{i}.webp")
        for post in _constant(stages, "POSTS"):
            if post >= 0:
                lazy.add(f"res://assets/arena/painted/post_{post}.webp")


def _payload(name, data):
    if not 0 < len(data) <= pack.MAX_FILE:
        raise ValueError("file size")
    pack.media(name, data)
    if name.endswith((".png", ".webp")):
        with Image.open(BytesIO(data)) as image:
            return image.size
    if name.endswith(".wav"):
        with wave.open(BytesIO(data), "rb") as stream:
            channels, rate = stream.getnchannels(), stream.getframerate()
            if stream.getsampwidth() not in (1, 2) or stream.getcomptype() != "NONE":
                raise ValueError("PCM format")
    else:
        channels, rate = data[39], int.from_bytes(data[40:44], "little")
        if (data[5] != 2 or data[26:28] != b"\x01\x1e" or data[35:39] != bytes(4) or data[57] != 1
                or b"\x03vorbis" not in data or b"\x05vorbis" not in data
                or not (data[data.rfind(b"OggS") + 5] & 4)):
            raise ValueError("Vorbis stream")
    if channels not in (1, 2) or not 8000 <= rate <= 96000:
        raise ValueError("channel count or sample rate")
    return 0, 0


def classify(before, after, read, read_many=None):
    """Return (cumulative {path: bytes} or None for APK, one-line reason).

    before must be the *APK's* source, not the previous media revision. A
    completely reverted overlay is an empty dictionary, distinct from None.
    read(blob) and optional read_many({path: blob}) must use exact Git blobs.
    """
    different = before.keys() ^ after.keys()
    if different:
        return None, "added/removed file: " + min(different)
    changed = sorted(name for name in after if before[name] != after[name])
    if not changed:
        return {}, "same as APK baseline"
    if len(changed) > pack.MAX_COUNT:
        return None, "too many files: " + changed[pack.MAX_COUNT]
    imports, unique = set(), set()
    for name in changed:
        if not _media_path(name):
            return None, "non-media or unsafe path: " + name
        key = unicodedata.normalize("NFC", name).casefold()
        if key in unique or name + ".import" not in after:
            return None, "ambiguous or unimported: " + name
        unique.add(key)
        imports.add(name + ".import")

    refs = {k: v for k, v in after.items() if k.endswith(_REFERENCES) or k in imports}
    raw = read_many(refs) if read_many else {k: read(v) for k, v in refs.items()}
    lazy, fixed, sources = set(), set(), {}
    for name in refs:
        try:
            text = raw[name].decode("utf-8-sig")
        except UnicodeDecodeError:
            return None, "unreadable dependencies: " + name
        sources[name] = text
        if name.endswith(".gd"):
            _script_refs(text, lazy, fixed)
        elif name not in imports:
            fixed.update(_QUOTED.findall(text))
    try:
        _dynamic_refs(sources, lazy)
    except (TypeError, ValueError):
        return None, "unsupported runtime asset table: " + changed[0]

    media = {}
    total = pixels = 0
    for name in changed:
        uid = _import_uid(name, sources[name + ".import"])
        if uid is None:
            return None, "incompatible import settings: " + name
        path = "res://" + name
        if path in fixed or name in fixed or (uid and uid in fixed):
            return None, "preloaded or fixed resource: " + name
        if path not in lazy:
            return None, "unknown runtime loader: " + name
        data = read(after[name])
        total += len(data)
        if total > pack.MAX_TOTAL:
            return None, "media budget exceeded: " + name
        original = read(before[name])
        try:
            size = _payload(name, data)
            if size != _payload(name, original):
                return None, "changed image dimensions: " + name
        except (ValueError, OSError, IndexError, SyntaxError, EOFError, wave.Error):
            return None, "unsupported media: " + name
        pixels += size[0] * size[1]
        if pixels > 16_777_216:
            return None, "decoded texture budget exceeded: " + name
        media[name] = data
    return media, f"{len(media)} media files ({total} bytes) from {changed[0]}"
