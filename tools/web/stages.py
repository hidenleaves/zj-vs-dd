"""Web-only packaging. Keep Godot import metadata and UIDs in the startup pack."""
from pathlib import Path
import re
import hashlib
import shutil
import struct
import subprocess

HERE = Path(__file__).parent.resolve()
ROOT = HERE.parents[1]
MUSIC = ["street", "corridor", "rooftop", "altar", "terminal"]


def edit(path, old, new):
    text = path.read_text(encoding="utf8")
    if old not in text:
        raise ValueError(f"{path}: missing {old}")
    path.write_text(text.replace(old, new), encoding="utf8", newline="\n")


def prepare_web(stage, godot):
    scripts = stage / "scripts"
    (stage / "tools").mkdir()
    shutil.copy2(ROOT / "tools/xuanling_params_schema.json", stage / "tools")
    edit(scripts / "autoload/game_input.gd", 'DisplayServer.get_name() == "headless"',
         'DisplayServer.get_name() in ["headless", "Web"] or OS.has_feature("web")')
    target = stage / "assets/ui/web_lobby.png"
    subprocess.run([godot, "--path", str(ROOT), "--audio-driver", "Dummy", "--disable-vsync",
                    "--minimized", "--quit-after", "200", "--script", str(HERE / "capture.gd"),
                    "--", str(target)], check=True)
    if not target.exists():
        raise RuntimeError("Lobby capture failed")
    shutil.copy2(HERE / "lobby.gd", scripts / "menu/lobby_fighter.gd")
    shutil.copy2(HERE / "packs.gd", scripts / "web_packs.gd")
    edit(stage / "project.godot", "[autoload]", '[autoload]\nWebPacks="*res://scripts/web_packs.gd"')
    server = scripts / "net/room_server.gd"
    edit(server, 'const Duel = preload("res://scripts/combat/duel.gd")', '')
    edit(server, 'room.duel = Duel.new()', 'room.duel = load("res://scripts/combat/duel.gd").new()')
    menu = scripts / "menu/main_menu.gd"
    edit(menu, 'const MENU_BACKGROUND_VIDEO := preload("res://assets/ui/main_menu_background.ogv")', '')
    edit(menu, '_background_video.stream = MENU_BACKGROUND_VIDEO', 'WebPacks.play_background(_background_video)')
    edit(menu, '_background_video.autoplay = true', '_background_video.autoplay = false')
    edit(menu, 'get_tree().change_scene_to_file(', 'WebPacks.open_scene(')
    edit(menu, 'get_tree().call_deferred("change_scene_to_file",', 'WebPacks.call_deferred("open_scene",')
    backdrop = scripts / "presentation/adventure_backdrop.gd"
    for file in [backdrop]:
        for path in re.findall(r'preload\("(res://assets/(?:ui/map_thumbs|arena/adventure/backgrounds)/[^"]+)"\)', file.read_text(encoding="utf8")):
            edit(file, f'preload("{path}")', f'"{path}"')
    edit(backdrop, "TEXTURES[clampi(stage_index, 0, TEXTURES.size() - 1)]",
         "load(TEXTURES[clampi(stage_index, 0, TEXTURES.size() - 1)])")
    edit(scripts / "adventure.gd", "if AdventureRun.begin_battle():", """if not await WebPacks.prepare_adventure():
		return
	if AdventureRun.begin_battle():""")
    arena = scripts / "arena.gd"
    edit(arena, '\tNetRoom.arena_loaded()', '\tNetRoom.arena_loaded()\n\tprint("WEB_ARENA_READY")')
    # A mounted arena can still be waiting for a peer or an entrance. Observe
    # committed shots and the actual input barrier only in the local preview.
    if 'config/local_playtest=true' in (stage / "project.godot").read_text(encoding="utf8"):
        edit(arena, '\tbattle_intro.unlocked.connect(_announce_start)',
             '\tbattle_intro.unlocked.connect(_announce_start)\n'
             '\tbattle_intro.accented.connect(func(i):print("WEB_ENTRY_PEAK ",i," ",battle_intro.frame))\n'
             '\tbattle_intro.unlocked.connect(func():print("WEB_PLAYABLE ",battle_intro.duration))')
    # Only the selected stage's music is required in an ordinary duel.
    for name in MUSIC:
        path = '"res://assets/audio/adventure/music/' + name + '.wav"'
        edit(arena, 'preload(' + path + ')', path)
    for index in ("AdventureRun.stage_index", "GameInput.map_id - 1"):
        ref = f'ADVENTURE_BGM[clampi({index}, 0, ADVENTURE_BGM.size() - 1)]'
        edit(arena, ref, 'load(' + ref + ')')
    # Replace only explicitly listed eager texture constants with cached getters.
    for file, key in [("characters/shared/duelist_art.gd", "BODY"),
                      ("characters/shared/duelist_art.gd", "WRIST"),
                      ("characters/shared/character_atlas_motion.gd", "FX_ATLAS"),
                      ("characters/shared/character_atlas_motion.gd", "ATLAS"),
                      ("presentation/fx/ink.gd", "INK_ART"),
                      ("combat/contact_pixels.gd", "BREATH"),
                      ("presentation/fx/xuanling_actions.gd", "RUNE")]:
        path = scripts / file
        line = next(s for s in path.read_text(encoding="utf8").splitlines() if s.startswith("const " + key + " ") or s.startswith("const " + key + ":"))
        expr = line.split('preload(')[1]
        edit(path, line, f'''static var {key}: Texture2D:
	get:
		if {key} == null:
			{key} = load({expr}
		return {key}''')
    for file, key, kind in [
            ("characters/yanchi/motion.gd", "ATLAS", "Texture2D"),
            ("characters/yanchi/motion.gd", "FX", "Texture2D"),
            ("characters/yanchi/motion.gd", "ROLL", "Texture2D"),
            ("characters/yanchi/motion.gd", "RECOVERY", "Texture2D"),
            ("characters/boxer/motion.gd", "BOX", "SpriteFrames"),
            ("characters/yanqiu/motion.gd", "INK", "SpriteFrames"),
            ("characters/xuanling/motion.gd", "FRAMES", "SpriteFrames"),
            ("presentation/fx/ink.gd", "INK_FRAMES", "SpriteFrames"),
            ("presentation/duel_hud.gd", "BOX", "SpriteFrames"),
            ("characters/naruto/motion.gd", "MOTION", "Array"),
            ("characters/naruto/motion.gd", "COMBO", "Array")]:
        path = scripts / file
        src = path.read_text(encoding="utf8")
        line = re.search(r"^const " + key + r"[^=]*=\s*(?:\[[^\]]+\]|preload\([^)]+\))", src, re.M)[0]
        expr = line.split("=", 1)[1].strip().replace("preload(", "load(")
        test = f"{key}.is_empty()" if kind == "Array" else f"{key} == null"
        edit(path, line, f"static var {key}: {kind}:\n\tget:\n\t\tif {test}:\n\t\t\t{key} = {expr}\n\t\treturn {key}")
    for imp in (stage / "assets/ui/headshots").glob("*.png.import"):
        edit(imp, "process/size_limit=0", "process/size_limit=640")
    edit(stage / "assets/ui/main_menu_landscape.png.import", "process/size_limit=0", "process/size_limit=1280")


HD_ROOT = "assets/hd/"
HD_PACKS = {
    "MoHD": "workshop", "YanchiHD": "spear", "BoxerHD": "boxer",
    "ZJHD": "alloy", "InkHD": "ink", "FoxHD": "fox", "FanHD": "night",
}


def hd_group(path):
    # Roster.PACKS loads duelists for both swordsman and fan wielder, night
    # only for the latter. Preserve the literal export paths on Linux.
    folder, sep, rest = path[len(HD_ROOT):].partition("/")
    if not sep:
        return "night" if folder == "fan.hdb" or folder.startswith("x") else "duelists"
    if folder == "QDashHD":
        return "umbrella" if rest.startswith("bailu/") else "duelists"
    if folder not in HD_PACKS:
        raise ValueError(f"Unknown HD character folder: {path}")
    return HD_PACKS[folder]


def group(path):
    if path.startswith(HD_ROOT):
        return hd_group(path)
    # Optional greetings ship with their speaker. Do not put them in the
    # boot or universal battle pack just because they are audio files.
    if path.startswith("assets/characters/") and "/entry/" in path:
        return {"zj": "alloy", "boxer": "boxer", "xuanling": "fox",
                "yanqiu": "ink", "xuanyi": "night", "qingya": "duelists",
                "yanchi": "spear", "shenbaiye": "umbrella",
                "moqianji": "workshop"}.get(path.split("/")[2], "battle")
    if path == "assets/ui/duel/duel_sky.webp":
        return "index"
    if path.startswith(("assets/audio/menu/", "assets/fonts/", "assets/ui/main_menu_landscape.", "assets/ui/web_lobby.")):
        return "index"
    if path == "assets/inn/scroll/courier.webp":
        return "index"
    if path.startswith("assets/characters/qingya/finish/"):
        return "solitude"
    if path.startswith("assets/characters/zj/finish/"):
        return "arc"
    if path.startswith("assets/characters/zj/"):
        return "alloy"
    if path == "assets/vfx/painted/zj_helm.png":
        return "legacy"
    if path.startswith("assets/characters/yanchi/"):
        return "pass" if "/finish/" in path else "spear"
    if path.startswith("assets/characters/moqianji/"):
        return "workshop"
    if path.startswith("assets/characters/shenbaiye/"):
        return "select" if Path(path).name in ("face.png", "portrait.webp") else "umbrella"
    if path.startswith("assets/ui/main_menu_background.ogv"):
        return "video"
    if path.startswith("assets/arena/adventure/backgrounds/"):
        names = ["liuhunjie", "zoulang", "louding", "pubu", "shuangji"]
        return "map" + str(1 + names.index(Path(path).stem.split("_")[0]))
    if path.startswith(("assets/audio/select/", "assets/ui/headshots/", "assets/ui/map_thumbs/", "assets/ui/select_fx/")):
        return "select"
    if path == "assets/characters/xuanling/Xuanling.tres" or (
        "/xuanling/" in path and "/hd/" in path and not path.endswith("/idle.png")
    ):
        return "fox"
    if path in ("assets/characters/qingya/ground_art.png", "assets/characters/qingya/wrist_study.png",
                "assets/characters/fall_study.png"):
        return "duelists"
    if path == "assets/characters/xuanyi/ground_art.png":
        return "night"
    if path.startswith("assets/characters/combat_green_"):
        return "duelists"
    if path == "assets/vfx/xuanyi_blood_night.png" or path.startswith("assets/characters/xuanyi/finish/"):
        return "night"
    if path.startswith("assets/characters/boxer/"):
        return "boxer"
    if path.startswith(("assets/characters/naruto/motion", "assets/characters/naruto/combo", "assets/characters/naruto/finish/")):
        return "naruto"
    if path.startswith(("assets/characters/xuanling/native/", "assets/characters/xuanling/left/native/", "assets/characters/xuanling/finish/")):
        return "fox"
    if path == "assets/arena/ink.png" or path.startswith("assets/characters/yanqiu/"):
        return "ink"
    if path in ("assets/vfx/pixelfx/breath.png", "assets/vfx/pixelfx/rune.png"):
        return "fox"
    if path.startswith("assets/audio/adventure/voice/"):
        return "legacy"
    if path.startswith("assets/inn/world/") and Path(path).stem not in {
        "dream", "dream_sky", "halo"
    }:
        return "legacy"
    if path.startswith("assets/inn/"):
        # Keep title, folios, earned memories and their menu sounds usable without
        # fetching exploration backgrounds, animation sheets or full stage scores.
        stem = Path(path).stem
        if path.startswith(("assets/inn/stages/", "assets/inn/npc/")):
            return "story_walk"
        if path.startswith("assets/inn/scroll/") and stem not in {
            "hero", "repose", "silk0", "silk1", "silk2", "silk3", "arts",
            "memory_rain", "memory_ash", "memory_sleeve", "halfmoon"
        }:
            return "story_walk"
        if path.startswith("assets/inn/audio/") and stem.startswith(("song_", "air_")):
            return "story" if stem in {"song_dream", "air_wind"} else "story_walk"
        return "story"
    if path.startswith("assets/audio/ambience/") and Path(path).stem in MUSIC:
        return "map" + str(1 + MUSIC.index(Path(path).stem))
    if path.startswith("assets/audio/adventure/music/"):
        return "map" + str(1 + MUSIC.index(Path(path).stem))
    return "battle"


def inline_art(texture, source):
    """Reuse the artist's WebP bitstream inside a single-level Godot 4 texture.

    A lossless re-encode of a previously textured WebP can be several times as
    large. Do not change import settings, sprite sheets, scaled or mip textures.
    Keep the engine's output if the layout changes.
    """
    if len(texture) < 76 or texture[:8] != b"GST2\x01\0\0\0" or texture[56:60] != b"RIFF":
        return texture
    codec, w, h, mipmaps, fmt, size = struct.unpack_from("<IHHIII", texture, 36)
    if codec != 2 or mipmaps or size + 56 != len(texture) or fmt not in (4, 5):
        return texture
    if struct.unpack_from("<II", texture, 8) != (w, h):
        return texture
    options = source.with_name(source.name + ".import").read_text(encoding="utf8")
    if not all(k in options.splitlines() for k in (
        "process/size_limit=0", "process/premult_alpha=false", "compress/mode=0",
        "mipmaps/generate=false", "compress/normal_map=0", "process/hdr_as_srgb=false",
        "process/channel_remap/red=0", "process/channel_remap/green=1",
        "process/channel_remap/blue=2", "process/channel_remap/alpha=3"
    )):
        return texture
    raw = source.read_bytes()
    if (len(raw) >= size or len(raw) < 30 or raw[:4] != b"RIFF" or raw[8:12] != b"WEBP"
            or int.from_bytes(raw[4:8], "little") + 8 != len(raw)):
        return texture
    if raw[12:16] == b"VP8 " and fmt == 4:
        dims = struct.unpack_from("<HH", raw, 26)
    elif raw[12:16] == b"VP8X" and fmt == 5 and raw[20] == 16:
        dims = tuple(int.from_bytes(raw[i:i+3], "little") + 1 for i in (24, 27))
    else:
        return texture
    if dims != (w, h):
        return texture
    return texture[:52] + struct.pack("<I", len(raw)) + raw


def split(raw, stage, approved_art=()):
    imported = {}
    authored = {}
    # Raw WebP payloads and sword sockets are read via FileAccess. They have
    # no .import indirection, so verify the actual export before replacing it.
    unexported = {f.relative_to(stage).as_posix() for f in (stage / HD_ROOT).rglob("*")
                  if f.is_file() and (f.suffix == ".hdb" or f.name == "anchors.json")}
    for imp in (stage / "assets").rglob("*.import"):
        source = imp.relative_to(stage).as_posix()[:-7]
        for dest in re.findall(r'"res://(\.godot/imported/[^"]+)"', imp.read_text(encoding="utf8")):
            imported[dest] = group(source)
            if source in approved_art:
                authored[dest] = stage / source
    data = (raw / "index.pck").read_bytes()
    version, flags, base, directory = struct.unpack_from("<I12xIQQ", data, 4)
    if data[:4] != b"GDPC" or (version, flags, base) != (4, 2, 112):
        raise ValueError("Unexpected Godot PCK format")
    count, = struct.unpack_from("<I", data, directory)
    pos = directory + 4
    groups = {}
    for _ in range(count):
        start = pos
        size, = struct.unpack_from("<I", data, pos)
        pos += 4 + size
        path = data[start+4:pos].rstrip(b"\0").decode()
        offset, length = struct.unpack_from("<QQ", data, pos)
        key = imported.get(path, "index")
        if path.startswith(HD_ROOT):
            key = group(path)
            unexported.discard(path)
        elif path.endswith(".ogv"):
            key = group(path)
        groups.setdefault(key, []).append((data[start:pos], data[pos+8:pos+36], offset, length, authored.get(path)))
        pos += 36
    if unexported:
        raise ValueError(f"Web export omitted {len(unexported)} HD files: {sorted(unexported)[:5]}")
    for name, entries in groups.items():
        if name == "legacy":  # hidden preview removed from the Web selector
            continue
        pack = bytearray(data[:base])
        table = bytearray(struct.pack("<I", len(entries)))
        for prefix, suffix, offset, length, artwork in entries:
            payload = data[base+offset:base+offset+length]
            if artwork:
                payload = inline_art(payload, artwork)
                if len(payload) != length:
                    # PCK file entries store length, MD5, then the export flags.
                    suffix = struct.pack("<Q", len(payload)) + hashlib.md5(payload).digest() + suffix[24:]
            table.extend(prefix + struct.pack("<Q", len(pack)-base) + suffix)
            pack.extend(payload)
            pack.extend(bytes(-len(pack) % 16))
        struct.pack_into("<Q", pack, 32, len(pack))
        pack.extend(table)
        (raw / (name + ".pck")).write_bytes(pack)
    html = raw / "index.html"
    edit(html, '"index.pck":' + str(len(data)), '"index.pck":' + str((raw / "index.pck").stat().st_size))
    edit(html, "const engine = new Engine(GODOT_CONFIG);", "const engine = new Engine(GODOT_CONFIG); window.webEngine = engine;")
