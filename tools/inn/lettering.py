"""Reduce the OFL brush face to the chapter's in-world handwriting and headings."""
import argparse, hashlib, re, shutil
from pathlib import Path
from fontTools import subset
from fontTools.ttLib import TTFont

ROOT = Path(__file__).resolve().parents[2]
HASH = "6d2546bb189c732a8ca29af9e22457b152387d158aa459e4ac2ce1e51788b7fb"
LABELS = "客栈惊梦石桥竹林灵狐与少年古寺无相血月庭院枕边红绳" \
    "浮生劫血月轮回卷一二三四五六七玄一其雨夜扇下序残梦巧御截招" \
    "雨中留扇画里有两人轮回回顾客栈惊梦白衣持扇人"

def main(folder):
    src = folder / "MaShanZheng-Regular.ttf"
    if hashlib.sha256(src.read_bytes()).hexdigest() != HASH:
        raise ValueError("Expected Google Fonts 406197b, ofl/mashanzheng")
    license_text = (folder / "OFL.txt").read_text(encoding="utf8")
    if "Ma Shan Zheng Project Authors" not in license_text or "1.1" not in license_text:
        raise ValueError("OFL missing")
    home = ROOT / "assets/inn/letters"
    home.mkdir(exist_ok=True)
    # Keep all copyright / license records and embed the complete license too.
    opt = subset.Options()
    opt.name_IDs = ["*"]
    opt.name_languages = ["*"]
    font = TTFont(src, recalcTimestamp=False)
    lines = (ROOT / "scripts/inn/pen.gd").read_text(encoding="utf8") + LABELS
    chapter = (ROOT / "scripts/inn/chapter.gd").read_text(encoding="utf8")
    lines += "".join(re.findall(r'=\["([^"]+)",', chapter.split("const ITEMS = {",1)[1].split("}",1)[0]))
    journal = (ROOT / "scripts/inn/logbook.gd").read_text(encoding="utf8")
    # Main paragraphs use the regular UI font. Only headings and margin notes are brushed.
    lines += "送信簿行囊行路拳谱山水志行记前尘沿途旧游别径未至"
    arts = (ROOT / "scripts/inn/arts.gd").read_text(encoding="utf8")
    lines += "".join(re.findall(r'name="([^"]+)"', arts)).replace("炁", "")
    for line in journal.splitlines():
        if 'pages.append([' in line or 'var pages=' in line:
            lines += re.findall(r'"([^"]+)"', line)[1]
        elif '],"' in line:
            lines += line.split('],"',1)[1]
    chars = set(re.findall(r'[？，、。　\u4e00-\u9fff]', lines))
    missing = chars - {chr(i) for i in font.getBestCmap()}
    if missing:
        raise ValueError(f"Unknown letters: {missing}")
    cutter = subset.Subsetter(options=opt)
    cutter.populate(text="".join(sorted(chars)) + " ")
    cutter.subset(font)
    for item in font["name"].names:
        if item.nameID in (1, 3, 4, 6, 16, 13):
            value = {1: "Fusheng Brush", 3: "FushengBrush-v1", 4: "Fusheng Brush",
                     6: "FushengBrush", 16: "Fusheng Brush", 13: license_text}[item.nameID]
            item.string = value.encode(item.getEncoding(), errors="replace")
    font["name"].setName(license_text, 13, 3, 1, 1033)
    font.save(home / "FushengBrush.ttf")
    shutil.copyfile(folder / "OFL.txt", home / "OFL-Brush.txt")
    print("Chapter lettering", len(chars), "glyphs,", (home / "FushengBrush.ttf").stat().st_size, "bytes")

if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("folder", type=Path)
    main(parser.parse_args().folder)
