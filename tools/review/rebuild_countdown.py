"""Render the dry, lowered Kenney countdown from Voiceover Pack (Fighter).
Pass the pack's Audio directory and optionally --ffmpeg PATH. No other input.
"""
import argparse
import hashlib
import json
from pathlib import Path
import subprocess
import wave

DEST = Path(__file__).resolve().parents[2] / "assets/audio/combat"
SOURCES = [
    (3, .076, "44ea4ef78e6cc9c871f9eb7c13398142109dcc657d33216f57b8883b767044a1"),
    (2, .079, "95155ea07826b3c4f5fb034441f460e02e1d9e8646ee82260959f98045c86990"),
    (1, .056, "232c59c88113298e4d7de15a0ad4e00efb4d040d3efec683dd5f9b1394ce0eac"),
]
FILTER = (
    "atrim=start={start},asetpts=PTS-STARTPTS,asetrate=39800,aresample=48000,"
    "atempo=1.115,highpass=f=75,equalizer=f=155:t=q:w=1:g=2,equalizer=f=3000:t=q:w=1:g=2,"
    "acompressor=threshold=0.16:ratio=2.3:attack=8:release=95:makeup=1.5,"
    "apad,atrim=end=0.96,afade=t=out:st=0.76:d=0.20,alimiter=limit=0.86:level=false:latency=1"
)


def sha(file):
    return hashlib.sha256(file.read_bytes()).hexdigest()


def main():
    ap = argparse.ArgumentParser(description=__doc__)
    ap.add_argument("audio", type=Path)
    ap.add_argument("--ffmpeg", default="ffmpeg")
    args = ap.parse_args()
    for digit, _, expected in SOURCES:
        file = args.audio / f"{digit}.ogg"
        if sha(file) != expected:
            raise ValueError(f"Unexpected original recording: {file}")
    manifest = {
        "schema_version": 2,
        "purpose": "English countdown. Voice alone, one source per number.",
        "source": {
            "author": "Kenney",
            "pack": "https://kenney.nl/assets/voiceover-pack-fighter",
            "license": "CC0-1.0",
            "mirror": "https://cc0-sounds.exi.software/download/kenney_voiceoverfighter/",
        },
        "render": "tools/review/rebuild_countdown.py",
        "processing": {"filter": FILTER, "bus": "SFX", "gain_db": -4.0,
                       "sample_rate": 48000, "channels": 1, "bits_per_sample": 16,
                       "loop": False, "added_sounds": []},
        "files": [],
    }
    for digit, start, expected in SOURCES:
        target = DEST / f"count_{digit}.wav"
        subprocess.run([args.ffmpeg, "-nostdin", "-y", "-v", "error", "-i", args.audio / f"{digit}.ogg",
                        "-map", "0:a:0", "-af", FILTER.format(start=f"{start:.3f}"),
                        "-c:a", "pcm_s16le", "-ar", "48000", "-ac", "1", "-fflags", "+bitexact", target],
                       check=True)
        with wave.open(str(target)) as wav:
            assert wav.getnframes() == 46080 and wav.getframerate() == 48000
            assert wav.getnchannels() == 1 and wav.getsampwidth() == 2
        manifest["files"].append({
            "path": f"assets/audio/combat/{target.name}", "sha256": sha(target),
            "source_file": f"Audio/{digit}.ogg", "source_sha256": expected,
            "trim_start_seconds": start, "duration_seconds": .96, "intro_frame": 25 + (3-digit)*60,
        })
    (DEST/"count_voices_sources.json").write_text(json.dumps(manifest, indent=2)+"\n", encoding="utf8")


if __name__ == "__main__":
    main()
