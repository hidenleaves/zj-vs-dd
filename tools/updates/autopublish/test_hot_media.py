"""No deployment, signing or network. Run with unittest from autopublish/."""
from io import BytesIO
from pathlib import Path
import unittest
from unittest.mock import patch
import wave

from PIL import Image

import hot_media as hot

NAME = "assets/test.png"


def image(size=(8, 6), color="blue", fmt="PNG"):
    out = BytesIO()
    Image.new("RGB", size, color).save(out, fmt)
    return out.getvalue()


def wav(samples=32, rate=22050):
    out = BytesIO()
    with wave.open(out, "wb") as f:
        f.setparams((1, 2, rate, samples, "NONE", ""))
        f.writeframes(b"\0\0" * samples)
    return out.getvalue()


def fixture(name=NAME, source=None, data=None, settings=""):
    importer = hot._EXT[Path(name).suffix]
    return {
        name: image() if data is None else data,
        name + ".import": (f'[remap]\nimporter="{importer}"\nuid="uid://testr"\n'
                           f'[deps]\nsource_file="res://{name}"\n[params]\n{settings}\n').encode(),
        "scripts/a.gd": (source if source is not None else f'var t=load("res://{name}")').encode(),
    }


def decide(before, overrides):
    return hot.classify(before, {**before, **overrides}, lambda blob: blob)


class HotMedia(unittest.TestCase):
    def test_archive_baseline_not_last_overlay(self):
        other = "assets/b.webp"
        old = image(fmt="WEBP")
        a = fixture()
        a.update(fixture(other, data=old, source='var s=load("res://assets/b.webp")'))
        a["scripts/b.gd"] = fixture()["scripts/a.gd"]
        art, second = image(color="red"), image(color="green", fmt="WEBP")
        self.assertEqual(decide(a, {NAME: art, other: second})[0], {NAME: art, other: second})
        self.assertEqual(decide(a, {other: second})[0], {other: second})
        self.assertEqual(decide(a, {})[0], {})

    def test_apk_before_any_blob_access(self):
        for path in ("scripts/rules.gd", "assets/a.json", NAME + ".import", "assets/x.ogv",
                     "assets/../script.png", "assets/a//b.png", "assets\\bad.png", "data/a.png"):
            with self.subTest(path=path):
                old = {NAME: "one", path: "one"}
                target = {NAME: "two", path: "two"}
                self.assertIsNone(hot.classify(old, target, self.fail, self.fail)[0])
        self.assertIsNone(hot.classify({}, fixture(), self.fail)[0])
        self.assertIsNone(hot.classify(fixture(), {}, self.fail)[0])

    def test_direct_loader_and_import_paths(self):
        for source in ("load('res://assets/test.png')",
                       'var t=ResourceLoader.load("res://assets/test.png")',
                       'const BASE = "res://assets/"\nvar t=load(BASE+"test.png")'):
            art = image(color="red")
            self.assertEqual(decide(fixture(source=source), {NAME: art})[0], {NAME: art})
        for source in ('# load("res://assets/test.png")', 'preload("res://assets/test.png")',
                       'ResourceLoader.load("res://assets/test.png","",ResourceLoader.CACHE_MODE_IGNORE)',
                       'Image.load("res://assets/test.png")'):
            self.assertIsNone(decide(fixture(source=source), {NAME: image(color="green")})[0])
        a = fixture()
        del a[NAME + ".import"]
        self.assertIsNone(decide(a, {NAME: image(color="green")})[0])

    def test_shadowed_or_preloaded_resource(self):
        for other, script in {
            "project.godot": 'config/icon="res://assets/test.png"',
            "export_presets.cfg": 'launcher_icons/main_192x192="res://assets/test.png"',
            "scenes/a.tscn": '[ext_resource type="Texture2D" uid="uid://testr"]',
            "assets/b.tres": '[ext_resource path="res://assets/test.png"]',
            "scripts/pre.gd": 'const ROOT := "res://assets/"\nvar b=preload(ROOT+"test.png")',
            "scripts/alias.gd": 'const P: String = "res://assets/test.png"\nvar b=preload(P)',
            "scripts/cache.gd": 'var b=FileAccess.open("res://assets/test.png", FileAccess.READ)',
        }.items():
            with self.subTest(other=other):
                a = fixture()
                a[other] = script.encode()
                self.assertIsNone(decide(a, {NAME: image(color="red")})[0])

    def test_payload_and_memory_limits(self):
        for bad in (b"", b"fake", image((6, 8)), image(fmt="WEBP"), image() + b"trailer"):
            self.assertIsNone(decide(fixture(), {NAME: bad})[0])
        art = image(color="red")
        for setting in ("process/size_limit=512", "mipmaps/generate=true", "process/premult_alpha=true"):
            self.assertIsNone(decide(fixture(settings=setting), {NAME: art})[0])
        for limit in ("MAX_COUNT", "MAX_FILE", "MAX_TOTAL"):
            with patch.object(hot.pack, limit, 0):
                self.assertIsNone(decide(fixture(), {NAME: art})[0])
        with patch.object(hot, "_payload", return_value=(4096, 4097)):
            self.assertIsNone(decide(fixture(), {NAME: art})[0])

    def test_audio_clip_not_import_loop_or_edited_sound(self):
        name = "assets/sfx.wav"
        data = wav(64)
        a = fixture(name, data=wav())
        self.assertEqual(decide(a, {name: data})[0], {name: data})
        for bad in (b"RIFF", data[:-2], wav(rate=100)):
            self.assertIsNone(decide(a, {name: bad})[0])
        for settings in ("edit/loop_mode=1", "force/mono=true", "edit/normalize=true"):
            a = fixture(name, data=wav(), settings=settings)
            self.assertIsNone(decide(a, {name: data})[0])
        name = "assets/sfx.ogg"
        self.assertIsNone(decide(fixture(name, data=b"x"), {name: b"OggS\0" + b"x" * 150})[0])

    def test_project_lazy_roster(self):
        name = "assets/characters/hero/finish/card.png"
        a = fixture(name, source="")
        a["scripts/characters/roster.gd"] = (
            b'const IDS := ["hero"]\nconst CARD_FILES := {"hero":["card.png"],}\n'
            b'paths.append("res://assets/characters/"+id+"/finish/"+file)')
        a["scripts/select/match_loader.gd"] = (
            b'for path in Roster.resources(slot,versus):\n'
            b'    var item=ResourceLoader.load(path)')
        self.assertEqual(decide(a, {name: image(color="yellow")})[0],
                         {name: image(color="yellow")})
        a["scripts/select/match_loader.gd"] += b"\nvar cache=ResourceLoader.CACHE_MODE_IGNORE"
        self.assertIsNone(decide(a, {name: image(color="yellow")})[0])

    def test_read_commit_blobs_in_one_source_batch(self):
        raw = fixture()
        before = {k: f"oid-{i}" for i, k in enumerate(raw)}
        table = {before[k]: data for k, data in raw.items()}
        table["new"] = image(color="yellow")
        requests = []

        def batch(entries):
            requests.append(entries)
            return {k: table[oid] for k, oid in entries.items()}

        media, reason = hot.classify(before, {**before, NAME: "new"}, table.__getitem__, batch)
        self.assertEqual(media, {NAME: table["new"]}, reason)
        self.assertEqual(len(requests), 1)
        self.assertNotIn(NAME, requests[0])


if __name__ == "__main__":
    unittest.main()
