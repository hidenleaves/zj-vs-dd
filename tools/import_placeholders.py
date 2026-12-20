"""Normalize reviewed, pinned placeholder assets. Never execute upstream code.

Requires Pillow. Source staging folders are outside the repository. Refuses to
replace existing project assets, so reruns cannot overwrite manual edits.
"""
import argparse
import hashlib
import json
import shutil
from pathlib import Path
from PIL import Image


def sprite_frames(texture_path, width, height, count, columns, fps, name, loop, target):
    lines = [f'[gd_resource type="SpriteFrames" load_steps={count + 2} format=3]', '',
             f'[ext_resource type="Texture2D" path="res://{texture_path}" id="1"]', '']
    for index in range(count):
        x, y = (index % columns) * width, (index // columns) * height
        lines.extend([f'[sub_resource type="AtlasTexture" id="frame_{index}"]',
                      'atlas = ExtResource("1")', f'region = Rect2({x}, {y}, {width}, {height})', ''])
    lines.extend(['[resource]', f'resource_name = {json.dumps(name, ensure_ascii=False)}',
                  'animations = [{', '"frames": ['])
    lines.append(',\n'.join(f'{{"duration": 1.0, "texture": SubResource("frame_{i}")}}' for i in range(count)))
    animation_name = 'idle' if loop else 'preview'
    lines.extend(['],', f'"loop": {str(loop).lower()},', f'"name": &"{animation_name}",',
                  f'"speed": {fps}.0', '}]', ''])
    target.write_text('\n'.join(lines), encoding='utf-8')


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument('--staging-root', type=Path, required=True)
    parser.add_argument('--project', type=Path, required=True)
    args = parser.parse_args()
    root, project = args.staging_root, args.project
    if (project / 'assets').exists():
        raise SystemExit('Refusing to overwrite assets directory')
    vfx_commit = '6ad3f58496fb6773433fb064c257a8c3a9756dbf'
    character_commit = '64e8cd6dd1495acf1dfa1461d632b9b18abeab0e'
    manifest = []
    sources = [
        ('dimensional_slash', 35, 7, '次元斩 / MIT'),
        ('black_hole', 46, 8, '黑洞 / MIT'),
    ]
    vfx_target = project / 'assets/vfx'
    character_target = project / 'assets/characters'
    vfx_target.mkdir(parents=True)
    character_target.mkdir(parents=True)
    license_target = project / 'third_party/anormal'
    license_target.mkdir(parents=True)
    license_source = root / 'vfx-placeholder-anormal-dimensional-slash-6ad3f584'
    for filename in ('LICENSE', 'NOTICE.md'):
        shutil.copyfile(license_source / filename, license_target / filename)
    for slug, count, columns, label in sources:
        staging_slug = slug.replace('_', '-')
        source_dir = root / f'vfx-placeholder-anormal-{staging_slug}-6ad3f584'
        target = vfx_target / f'{slug}_sheet.png'
        shutil.copyfile(source_dir / f'{slug}_sheet.png', target)
        sprite_frames(f'assets/vfx/{target.name}', 128, 128, count, columns, 25,
                      label, False, vfx_target / f'{slug}.tres')
        manifest.append({
            'id': slug, 'path': target.relative_to(project).as_posix(), 'role': 'prototype-combat-and-preview-vfx',
            'source': {'kind': 'open-source', 'url': f'https://github.com/AlanUncommon/anormal-vfx-pix/blob/{vfx_commit}/docs/assets/{slug}.gif', 'commit': vfx_commit},
            'license': 'MIT', 'license_files': ['third_party/anormal/LICENSE', 'third_party/anormal/NOTICE.md'],
            'modifications': 'Transparent GIF expanded into PNG sheet; exact 4x pixel enlargement removed using nearest sampling; original 40 ms timing retained.',
            'frame_size': [128, 128], 'frame_count': count, 'columns': columns, 'fps': 25,
            'expected_size': list(Image.open(target).size), 'anchor': 'frame-centre',
            'sha256': hashlib.sha256(target.read_bytes()).hexdigest(), 'technical_checks_passed': False,
        })
    source_dir = root / 'vfx-placeholder-godot-cc0-player-64e8cd6d'
    target = character_target / 'placeholder.png'
    with Image.open(source_dir / 'playerGrey_walk1.png') as image:
        image.convert('RGBA').resize((24, 30), Image.Resampling.NEAREST).save(target)
    sprite_frames('assets/characters/placeholder.png', 24, 30, 1, 1, 1,
                  'Kenney static placeholder / CC0', True, character_target / 'placeholder_idle.tres')
    cc0_target = project / 'third_party/kenney'
    cc0_target.mkdir(parents=True)
    shutil.copyfile(source_dir / 'README.md', cc0_target / 'SOURCE-README.md')
    shutil.copyfile(source_dir / 'LICENSE', cc0_target / 'DEMO-CODE-LICENSE')
    manifest.append({
        'id': 'placeholder-character', 'path': target.relative_to(project).as_posix(),
        'role': 'static-placeholder-only',
        'source': {'kind': 'licensed-asset', 'url': f'https://github.com/godotengine/godot-demo-projects/blob/{character_commit}/2d/dodge_the_creeps/art/playerGrey_walk1.png', 'commit': character_commit},
        'author': 'Kenney, Abstract Platformer (2016)', 'license': 'CC0-1.0',
        'license_files': ['third_party/kenney/SOURCE-README.md'],
        'license_url': 'https://creativecommons.org/publicdomain/zero/1.0/',
        'modifications': 'Nearest-neighbour resize from 108x135 to 24x30. Runtime tint and mirror are visual-only.',
        'frame_size': [24, 30], 'frame_count': 1, 'columns': 1, 'fps': 1,
        'expected_size': [24, 30], 'anchor': 'bottom-centre',
        'sha256': hashlib.sha256(target.read_bytes()).hexdigest(), 'technical_checks_passed': False,
    })
    index = project / 'assets/manifest.json'
    data = json.loads(index.read_text(encoding='utf-8')) if index.exists() else {'schema_version': 1}
    replaced = {item['id'] for item in manifest}
    data['assets'] = manifest + [e for e in data.get('assets', []) if e['id'] not in replaced]
    index.write_text(json.dumps(data, ensure_ascii=False, indent=2) + '\n', encoding='utf-8')
    print(f'Imported {len(manifest)} reviewed placeholder assets; no upstream scripts executed.')


if __name__ == '__main__':
    main()
