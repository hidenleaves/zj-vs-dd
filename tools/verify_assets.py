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
verify()
print('All assets in the reviewed collections passed technical and provenance checks.')
