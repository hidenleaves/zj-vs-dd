"""Check game-sized graphics and original audio. Never infers licenses from file type.
Only rebuild the manifest after reviewing art and checking original source IDs in
the accompanying lossless kit. The original PNGs never enter the launch pack.
"""
import argparse
import hashlib
import json
from pathlib import Path
import wave
from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
TARGET = ROOT / "assets/duel_manifest.json"
SOURCE = ROOT / "docs/对战素材.md"
SPECS = {
    "mentor": ("ui", "玄铃入门卷", "mentor"),
    "summit": ("ui", "镇灵塔远景", "summit"),
    "trophy": ("ui", "登顶徽记", "trophy"),
    "duel_sky": ("ui", "霓虹天台背景", "duel_sky"),
    "knockout": ("ui", "回合决胜标志", "knockout"),
    "eaves_clear": ("arena", "街铺与檐下物件", "lantern pennant bell jars parasol orange_tree"),
    "neighbors": ("arena", "街铺行人和猫", "porter_a porter_b porter_c baker cat stretch"),
    "messengers": ("arena", "飞鹤与信使", "crane_a crane_b courier_a courier_b"),
    "pillars": ("arena", "镜头边界立柱", "post_tea post_jade post_stone post_rail"),
    "capacitor": ("arena", "ZJ 外甲与电弧", "gauntlet sabatons coil arc_flash"),
    "overdrive": ("arena", "蓄势与冲击", "magnet ion surge wake"),
}
PREVIEWS = ["rooftop", "liuhunjie_640x360", "zoulang_640x360", "louding_640x360", "pubu_640x360", "shuangji_640x360"]

def digest(file):
    return hashlib.sha256(file.read_bytes()).hexdigest()

def entry(f):
    return {"path": f.relative_to(ROOT).as_posix(), "bytes": f.stat().st_size, "sha256": digest(f)}

def image(f, alpha):
    with Image.open(f) as im:
        im.load()
        if alpha:
            assert im.mode == "RGBA", (f, im.mode)
            low, high = im.getchannel("A").getextrema()
            assert low == 0 and high >= 220, (f, low, high)
        else:
            assert im.mode == "RGB" or (im.mode=="RGBA" and im.getchannel("A").getextrema()[0] == 255), f
        return {**entry(f), "size": list(im.size), "transparent": alpha}

def verify_lab():
    source = ROOT / "assets/v2_battle_manifest.json"
    review = json.loads(source.read_text(encoding="utf8"))
    assert review["scope"] and review["terms"]
    masters, used, unique = review["masters"], set(), set()
    for record in review["files"]:
        f = ROOT / record["path"]
        assert f not in unique and f.is_relative_to(ROOT / "assets") and record["role"]
        unique.add(f)
        assert all(record[k] == v for k, v in entry(f).items()), f
        if f.suffix == ".ogg":
            data = f.read_bytes()
            start = data.index(b"\x01vorbis")
            tail = data.rindex(b"OggS")
            assert data[start + 11] == 2
            assert int.from_bytes(data[start+12:start+16], "little") == record["sample_rate"] == 44100
            assert int.from_bytes(data[tail+6:tail+14], "little") == record["samples"] == 132300
            assert (ROOT / record["source"]).is_file()
        else:
            with Image.open(f) as art:
                assert list(art.size) == record["size"] and art.mode == record["mode"]
                if "/vfx/" in record["path"] or "bake" in record:
                    assert art.getchannel("A").getextrema()[0] == 0
            if "bake" in record:
                assert (ROOT / record["bake"]).is_file()
            assert record["source"]
            for key in record["source"]:
                assert key.startswith("exec-") and len(masters[key]["png_sha256"]) == 64
                used.add(key)
    assert used == set(masters)
    print(f"LAB_ASSETS_OK masters={len(used)} files={len(unique)}")
    return entry(source)


def verify_entrances():
    path = ROOT / "assets/entry_manifest.json"
    index = json.loads(path.read_text(encoding="utf8"))
    assert index["terms"] and (ROOT / index["bake"]).is_file()
    sources, visited, cels = set(), set(), 0
    for item in index["files"]:
        file = ROOT / item["path"]
        assert file not in visited and file.is_relative_to(ROOT / "assets")
        visited.add(file)
        assert item["role"] and all(item[k] == value for k, value in entry(file).items()), file
        if file.suffix == ".png":
            sources.add(item["source"])
            master = index["masters"][item["source"]]
            assert all(len(master[k]) == 64 for k in ("png_sha256", "prompt_sha256"))
            cols, rows = item["grid"]
            if item["path"] == "assets/characters/qingya/entry/arrival.png":
                assert (cols, rows) == (5, 7)
            else:
                assert cols == 4 and 4 <= rows <= 13
            for key in item.get("new_art", []):
                extra = index["v3"]["additional_masters"][key]
                assert extra["role"] and all(len(extra[k]) == 64 for k in ("png_sha256", "prompt_sha256"))
            with Image.open(file) as sheet:
                assert sheet.mode == item["mode"] == "RGBA" and list(sheet.size) == item["size"]
                w, h = {"arrival": (176, 144), "ashuang": (64, 48), "vow": (80, 80)}[file.stem]
                assert sheet.size == (cols*w, rows*h), file
                if file.stem == "arrival":
                    assert 24 <= cols*rows
                distinct = set()
                for i in range(cols*rows):
                    x, y = i % cols * w, i // cols * h
                    cell = sheet.crop((x, y, x+w, y+h))
                    bounds = cell.getchannel("A").getbbox()
                    assert bounds and bounds[0] > 0 and bounds[1] > 0 and bounds[2] < w and bounds[3] < h, (file, i)
                    distinct.add(cell.tobytes())
                assert len(distinct) == cols*rows, file
                cels += len(distinct)
        else:
            assert file.suffix == ".ogg"
            src = ROOT/item["source"]
            fingerprint = hashlib.sha256(src.read_text(encoding="utf8").encode()).hexdigest() if src.suffix == ".py" else digest(src)
            assert fingerprint == item["source_sha256"]
            data = file.read_bytes()
            head, tail = data.index(b"\x01vorbis"), data.rindex(b"OggS")
            assert data[head+11] == item["channels"] in (1, 2)
            assert int.from_bytes(data[head+12:head+16], "little") == item["sample_rate"]
            assert int.from_bytes(data[tail+6:tail+14], "little") == item["samples"] > 0
            if file.name == "sleeve.ogg":
                sleeve = item
    assert sources == set(index["masters"])
    assert set((ROOT/"assets/characters").glob("*/entry/*.png")).issubset(visited)
    voices = json.loads((ROOT / "assets/battle_voice_manifest.json").read_text(encoding="utf8"))["clips"]
    installed = set()
    for clip in voices:
        file = ROOT / clip["path"]
        assert file not in installed and digest(file) == clip["sha256"], file
        installed.add(file)
        if "source_trim_seconds" in clip:
            assert (ROOT / clip["source"]).is_file()
            assert clip["seconds"] <= (48 if file.stem == "meet_open" else 75)/60
    assert not set((ROOT/"assets/characters").glob("*/entry/meet_*.ogg")) - installed
    print("BATTLE_VOICES_OK files=%d" % len(installed))
    print("ENTRANCE_ASSETS_OK masters=%d cels=%d files=%d" % (len(sources), cels, len(visited)))
    return entry(path), sleeve


def verify_motions():
    path = ROOT / "assets/motion_manifest.json"
    record = json.loads(path.read_text(encoding="utf8"))
    paths = set()
    for asset in record["files"]:
        file = ROOT / asset["path"]
        assert file not in paths and file.is_relative_to(ROOT / "assets/characters")
        paths.add(file)
        assert asset["role"] and all(asset[k] == value for k, value in entry(file).items()), file
        with Image.open(file) as art:
            assert art.mode == asset["mode"] == "RGBA" and list(art.size) == asset["size"]
    print("MOTION_ASSETS_OK files=%d" % len(paths))
    return entry(path)


def manifest(art=None, stored=None):
    masters, results = {}, []
    for stem, (folder, role, members) in SPECS.items():
        if art:
            original = art / (stem + ".png")
            prompt = art / (stem + ".txt")
            task = (art / (stem + ".id")).read_text(encoding="utf-8-sig").strip().removesuffix(".png")
            assert task.startswith("exec-") and prompt.stat().st_size > 100
            masters[stem] = {"task": task, "png_sha256": digest(original), "prompt_sha256": digest(prompt)}
        else:
            src = stored["masters"][stem]
            assert src["task"].startswith("exec-")
            assert all(len(src[k]) == 64 for k in ("png_sha256", "prompt_sha256"))
            masters[stem] = src
        for name in members.split():
            f = ROOT / "assets" / folder / "duel" / (name + (".webp" if folder == "ui" else ".png"))
            results.append({**image(f, stem not in ("duel_sky", "summit")), "role":role, "source":stem})
    results.append({**image(ROOT / "assets/arena/duel/brush_count.png", True),
                    "role":"战斗 V3 倒计时字形", "source":"exec-e274e20e-4bee-4077-9922-6b3dd8933e73.png"})
    for i, name in enumerate(PREVIEWS):
        f = ROOT / "assets/ui/map_thumbs/duel" / (name + ".png")
        thumb = image(f, False)
        assert thumb["size"] == [640,360]
        results.append({**thumb, "role":"场地缩略图", "map_id":i, "source":"tools/review/venue_art.gd"})
    for filename, role in [("ascent.ogg","六境连战选人与补给"),("seal.wav","胜出"),("retreat.wav","落败"),
                            ("summit.wav","登顶"),("stance.wav","更换陪练")]:
        f=ROOT / "assets/audio/duel" / filename
        if filename.endswith(".wav"):
            with wave.open(str(f),"rb") as track:
                assert track.getframerate()==44100 and track.getnchannels()==2
                length=track.getnframes()
        else:
            content=f.read_bytes()
            assert content.startswith(b"OggS") and b"vorbis" in content[:64]
            last=content.rindex(b"OggS")
            length=int.from_bytes(content[last+6:last+14], "little")
            assert length==44100*40
        results.append({**entry(f), "role":role, "source":"tools/review/six_music.py", "samples":length,"sample_rate":44100})
    entrances, sleeve = verify_entrances()
    results.append(sleeve)
    files = {f.relative_to(ROOT).as_posix() for folder in ("arena/duel","ui/duel","ui/map_thumbs/duel","audio/duel")
             for f in (ROOT/"assets"/folder).iterdir() if f.suffix in (".png",".webp",".ogg",".wav")}
    assert len(results)==len(files) and {r["path"] for r in results}==files
    assert len({src["task"] for src in masters.values()})==len(SPECS)
    return {"version":1, "notes":"docs/对战素材.md", "scope":"Private project preview. Original generated art, project-derived arena captures and synthesized cues. Third-party rights unchanged.",
            "generator":"OpenAI ImageGen", "bake":"tools/review/bake_duel.gd", "masters":masters, "files":results,
            "v2_battle":verify_lab(), "entrances":entrances, "motions":verify_motions(),
            "battle_voices":entry(ROOT / "assets/battle_voice_manifest.json")}

def verify(art=None):
    stored = json.loads(TARGET.read_text(encoding="utf8"))
    actual = manifest(art, stored)
    assert actual == stored, "Review any asset change before updating duel_manifest.json"
    assert SOURCE.is_file() and all((ROOT / x).is_file() for x in ["tools/review/bake_duel.gd","tools/review/six_music.py","tools/review/venue_art.gd"])
    files=actual["files"]
    print("DUEL_ASSETS_OK masters=%d files=%d transparent=%d audio=%d bytes=%d" % (
        len(actual["masters"]),len(files),sum(bool(r.get("transparent")) for r in files),
        sum("sample_rate" in r for r in files),sum(r["bytes"] for r in files)))

if __name__=="__main__":
    parser=argparse.ArgumentParser()
    parser.add_argument("--art",type=Path,help="unpacked original PNG and prompt directory")
    parser.add_argument("--update",action="store_true")
    args=parser.parse_args()
    if args.update:
        if args.art is None: parser.error("--update requires the original art kit")
        TARGET.write_text(json.dumps(manifest(args.art),ensure_ascii=False,indent=2)+"\n",encoding="utf8")
    verify(args.art)
