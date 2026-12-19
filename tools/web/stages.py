"""Web-only packaging. Keep Godot import metadata and UIDs in the startup pack."""
from pathlib import Path
import re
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
    edit(scripts / "select.gd", '\t_starting_fight = true', '''	_starting_fight = true
	if not await WebPacks.fight(selected(0), selected(1)):
		_starting_fight = false
		return''')
    select = scripts / "select.gd"
    # The hidden legacy animation is never displayed by the card-based selector.
    edit(select, 'const SPIRIT: SpriteFrames = preload("res://assets/characters/xuanling/Xuanling.tres")', '')
    edit(select, 'spirit.sprite_frames = SPIRIT', 'spirit.sprite_frames = SpriteFrames.new()')
    edit(select, 'spirit.animation = &"idle_left" if i == 1 else &"idle"', '')
    edit(select, "const MAP_THUMBNAILS: Array[Texture2D]", "const MAP_THUMBNAILS: Array[String]")
    backdrop = scripts / "presentation/adventure_backdrop.gd"
    for file in [select, backdrop]:
        for path in re.findall(r'preload\("(res://assets/(?:ui/map_thumbs|arena/adventure/backgrounds)/[^"]+)"\)', file.read_text(encoding="utf8")):
            edit(file, f'preload("{path}")', f'"{path}"')
    edit(backdrop, "TEXTURES[clampi(stage_index, 0, TEXTURES.size() - 1)]",
         "load(TEXTURES[clampi(stage_index, 0, TEXTURES.size() - 1)])")
    edit(select, "MAP_THUMBNAILS[map_id]", "load(MAP_THUMBNAILS[map_id])")
    edit(select, "GameInput.map_id = (GameInput.map_id + 1) % GameInput.MAP_NAMES.size()",
         """var next := (GameInput.map_id + 1) % GameInput.MAP_NAMES.size()
	_starting_fight = true
	var loaded := await WebPacks.prepare(["map" + str(next)] if next > 0 else [])
	_starting_fight = false
	if not loaded:
		return
	GameInput.map_id = next""")
    edit(scripts / "adventure.gd", "if AdventureRun.begin_battle():", """if not await WebPacks.prepare_adventure():
		return
	if AdventureRun.begin_battle():""")
    arena = scripts / "arena.gd"
    edit(arena, 'func _ready() -> void:', 'func _ready() -> void:\n\tprint("WEB_ARENA_READY")')
    # Only the selected stage's music is required in an ordinary duel.
    for name in MUSIC:
        path = '"res://assets/audio/adventure/music/' + name + '.wav"'
        edit(arena, 'preload(' + path + ')', path)
    for index in ("AdventureRun.stage_index", "GameInput.map_id - 1"):
        ref = f'ADVENTURE_BGM[clampi({index}, 0, ADVENTURE_BGM.size() - 1)]'
        edit(arena, ref, 'load(' + ref + ')')
    # Replace only explicitly listed eager texture constants with cached getters.
    for file, key in [("characters/shared/duelist_art.gd", "BODY"),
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


def group(path):
    if path.startswith(("assets/audio/menu/", "assets/fonts/", "assets/ui/main_menu_landscape.", "assets/ui/web_lobby.")):
        return "index"
    if path.startswith("assets/ui/main_menu_background.ogv"):
        return "video"
    if path.startswith("assets/arena/adventure/backgrounds/"):
        names = ["liuhunjie", "zoulang", "louding", "pubu", "shuangji"]
        return "map" + str(1 + names.index(Path(path).stem.split("_")[0]))
    if path.startswith(("assets/audio/select/", "assets/ui/headshots/", "assets/ui/map_thumbs/")):
        return "select"
    if "/xuanling/" in path and "/hd/" in path and not path.endswith("/idle.png"):
        return "legacy"
    if path.startswith("assets/characters/combat_green_"):
        return "duelists"
    if path == "assets/vfx/xuanyi_blood_night.png":
        return "night"
    if path.startswith("assets/characters/boxer/"):
        return "boxer"
    if path.startswith(("assets/characters/naruto/motion", "assets/characters/naruto/combo")):
        return "naruto"
    if path.startswith(("assets/characters/xuanling/native/", "assets/characters/xuanling/left/native/")):
        return "fox"
    if path == "assets/arena/ink.png" or path.startswith("assets/characters/yanqiu/"):
        return "ink"
    if path in ("assets/vfx/pixelfx/breath.png", "assets/vfx/pixelfx/rune.png"):
        return "fox"
    if path.startswith("assets/audio/adventure/voice/"):
        return "legacy"
    if path.startswith("assets/inn/world/") and Path(path).stem not in {
        "dream", "dream_sky", "child", "guest", "host", "monk", "trader", "halo"
    }:
        return "legacy"
    if path.startswith("assets/inn/"):
        return "story"
    if path.startswith("assets/audio/ambience/") and Path(path).stem in MUSIC:
        return "map" + str(1 + MUSIC.index(Path(path).stem))
    if path.startswith("assets/audio/adventure/music/"):
        return "map" + str(1 + MUSIC.index(Path(path).stem))
    return "battle"


def split(raw, stage):
    imported = {}
    for imp in (stage / "assets").rglob("*.import"):
        source = imp.relative_to(stage).as_posix()[:-7]
        for dest in re.findall(r'"res://(\.godot/imported/[^"]+)"', imp.read_text(encoding="utf8")):
            imported[dest] = group(source)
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
        if path.endswith(".ogv"):
            key = "video"
        groups.setdefault(key, []).append((data[start:pos], data[pos+8:pos+36], offset, length))
        pos += 36
    for name, entries in groups.items():
        if name == "legacy":  # hidden preview removed from the Web selector
            continue
        pack = bytearray(data[:base])
        table = bytearray(struct.pack("<I", len(entries)))
        for prefix, suffix, offset, length in entries:
            table.extend(prefix + struct.pack("<Q", len(pack)-base) + suffix)
            pack.extend(data[base+offset:base+offset+length])
            pack.extend(bytes(-len(pack) % 16))
        struct.pack_into("<Q", pack, 32, len(pack))
        pack.extend(table)
        (raw / (name + ".pck")).write_bytes(pack)
    html = raw / "index.html"
    edit(html, '"index.pck":' + str(len(data)), '"index.pck":' + str((raw / "index.pck").stat().st_size))
    edit(html, "const engine = new Engine(GODOT_CONFIG);", "const engine = new Engine(GODOT_CONFIG); window.webEngine = engine;")
