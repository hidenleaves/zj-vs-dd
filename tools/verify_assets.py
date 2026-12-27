"""Check bundled images against the provenance manifest; never modifies assets."""
import xml.etree.ElementTree as ET
import hashlib
import json
from pathlib import Path
from PIL import Image

project = Path(__file__).resolve().parents[1]
manifest = json.loads((project / 'assets/manifest.json').read_text(encoding='utf-8'))
for entry in manifest['assets']:
    path = project / entry['path']
    assert hashlib.sha256(path.read_bytes()).hexdigest() == entry['sha256'], f'Hash mismatch: {path}'
    if path.suffix == '.svg':
        box = ET.parse(path).getroot().attrib['viewBox']
        assert list(map(int, box.split()[2:])) == entry['expected_size']
    else:
        with Image.open(path) as image:
            assert list(image.size) == entry['expected_size'], f'Size mismatch: {path}'
            if entry.get('role') != 'background':
                assert image.mode == 'RGBA', f'Missing RGBA: {path}'
                assert image.getchannel('A').getextrema()[0] == 0, f'No transparent pixels: {path}'
            width, height = entry['frame_size']
            rows = image.height // height
            assert image.width == entry['columns'] * width
            assert image.height % height == 0
            assert rows * entry['columns'] >= entry['frame_count']
    assert entry['source']['url'].startswith('https://github.com/')
    assert len(entry['source']['commit']) == 40
    assert entry['license'] in ('CC0-1.0', 'MIT')
    for notice in entry['license_files']:
        assert (project / notice).is_file(), f'Missing license: {notice}'
    print('ASSET_OK', entry['id'], entry['expected_size'], entry['frame_count'], entry['license'])
from review.duel_manifest import verify
assert manifest['collections']['duel'] == 'assets/duel_manifest.json'
assert manifest['collections']['v2_battle'] == 'assets/v2_battle_manifest.json'
verify()

painted = json.loads((project / manifest['collections']['painted_fx']).read_text(encoding='utf-8'))
for item in painted['assets']:
    path = project / item['path']
    assert hashlib.sha256(path.read_bytes()).hexdigest() == item['sha256'], path
    assert item['source']['id'] and item['license'] and len(item['source']['master_sha256']) == 64
    w, h = item['frame_size']
    columns, rows = item['grid']
    with Image.open(path) as sheet:
        assert sheet.mode == 'RGBA' and sheet.size == (w * columns, h * rows), path
        for i in range(columns * rows):
            x, y = i % columns * w, i // columns * h
            low, high = sheet.crop((x, y, x + w, y + h)).getchannel('A').getextrema()
            assert low < 5 and high > 40, (path, i, low, high)
    print('PAINTED_OK', item['id'], columns * rows)
film = json.loads((project / manifest['collections']['qingya_solitude']).read_text(encoding='utf-8'))
assert film['frames'] * 60 == film['duration_ticks'] * film['fps'] == 4860
assert 0 <= film['subtitle_ticks'][0] < film['subtitle_ticks'][1] < film['duration_ticks']
assert {Path(item['path']).suffix for item in film['assets']} == {'.ogv', '.webp', '.ogg', '.ttf'}
for item in film['assets'] + film['audio_source']['clips']:
    path = project / item['path']
    assert hashlib.sha256(path.read_bytes()).hexdigest() == item['sha256'], path
    if path.suffix == '.webp':
        with Image.open(path) as poster:
            assert list(poster.size) == film['size']
    if path.suffix in {'.ogv', '.ogg'}:
        with path.open('rb') as source:
            header = source.read(512)
        codec = b'theora' if path.suffix == '.ogv' else b'vorbis'
        assert header.startswith(b'OggS') and codec in header, path
assert (project / film['typeface']['notice']).is_file()
face = json.loads((project / film['typeface']['source']).read_text(encoding='utf-8'))
assert face['sha256'] == next(it['sha256'] for it in film['assets'] if it['path'].endswith('.ttf'))
print('FINISHER_OK', film['id'], len(film['visual_source']['plates']), 'plates', film['frames'], 'frames')
print('All assets in the reviewed collections passed technical and provenance checks.')
