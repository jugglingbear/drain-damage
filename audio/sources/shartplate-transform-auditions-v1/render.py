#!/usr/bin/env python3
"""Render six distinct recorded-foley Shartplate transformation auditions."""

import hashlib
import importlib.util
import json
import math
import uuid
from pathlib import Path

ROOT = Path(__file__).resolve().parents[3]
HERE = Path(__file__).resolve().parent
MANIFEST = str((HERE / 'manifest.json').relative_to(ROOT))
SPEC = importlib.util.spec_from_file_location('helpers', ROOT / 'audio/sources/starter-specials-auditions-v1/generate.py')
H = importlib.util.module_from_spec(SPEC)
SPEC.loader.exec_module(H)
BRIEF = ('Six substantially different poop plus mechanical transforming armor sounds for Shartplate. '
         'Recorded bodily foley and physical metal, cinematic mechanical movement, no chiptune. '
         'Auditions only; selection and animation timing remain pending.')
H.SOURCES['organic'] = ('audio/sources/ride-fidget-fart-v1/original-gastric-distress.wav',
                        'audio/sources/ride-fidget-fart-v1/manifest.json', 'LFA', 'CC0-1.0')
for name in ['burble_01', 'burble_02', 'spit_02', 'eat_01', 'breath']:
    H.SOURCES[name] = (f'audio/sources/recorded-creatures-cc0-v1/rubberduck/{name}.ogg',
                       'audio/sources/recorded-creatures-cc0-v1/manifest.json', 'rubberduck', 'CC0-1.0')
for name, filename in [('rattle', 'bfh1_metal_falling_01'), ('clank', 'bfh1_metal_hit_03'),
                       ('scrap', 'bfh1_metal_falling_04')]:
    H.SOURCES[name] = (f'audio/sources/ride-human-fall-and-smash-v1/sfx_breaking_and_falling/{filename}.ogg',
                       'audio/sources/ride-human-fall-and-smash-v1/manifest.json', 'rubberduck', 'CC0-1.0')


def main() -> None:
    """Preserve sources and record every arrangement and transformation."""
    if (HERE / 'manifest.json').exists():
        raise FileExistsError('Preserve existing auditions')
    registry_path = ROOT / 'audio/sound-registry.json'
    registry = json.loads(registry_path.read_text())
    identity = f"DD-S{max(int(r['id'][4:]) for r in registry['sounds']) + 1:04d}"
    row = {'id': identity, 'uuid': str(uuid.uuid4()), 'key': 'proposed-shartplate/transformation',
           'section': 'Level 2', 'group': 'Shartplate', 'name': 'Shartplate transformation — six directions',
           'paths': [], 'source': MANIFEST, 'status': 'proposed', 'alternatives': []}
    # Layer fields: source, onset, length, source offset, gain, playback speed, reverse, amplitude modulation Hz.
    recipes = [
        ('Ratchet assembly', 2.4, [
            ('organic', 0, .62, 2.08, .85, 1, False, 0),
            *[('clank', .38 + i * .23, .23, 0, .55 + i * .05, 1.3 - i * .1, False, 0) for i in range(6)],
            ('rattle', .3, 1.65, 0, .35, 1.05, False, 0),
            ('heavy', 1.85, .5, 0, 1, .65, False, 0), ('spit_02', 1.82, .45, 0, .7, .85, False, 0)]),
        ('Hydraulic sludge press', 3.2, [
            ('burble_01', 0, 1.4, 0, .8, .65, False, 0),
            ('breath', .2, 2.5, 0, .5, .7, True, 0),
            ('scrap', .5, 1.8, 0, .55, .55, True, 0),
            ('heavy', 2.45, .65, 0, 1, .48, False, 0),
            ('organic', 2.35, .75, 16.09, .8, .75, False, 0)]),
        ('Wet snap-on plates', 1.8, [
            *[(name, at, .32, offset, gain, speed, False, 0)
              for name, at, offset, gain, speed in [
                  ('organic', 0, 16.09, .9, 1.2), ('metal', .14, 0, .9, 1.4),
                  ('spit_02', .38, 0, .8, 1.1), ('clank', .55, 0, .8, 1.15),
                  ('eat_01', .78, 0, .8, 1), ('metal', .94, 0, .9, .85)]],
            ('heavy', 1.21, .55, 0, 1, .85, False, 0),
            ('organic', 1.18, .48, 2.08, .9, 1.4, False, 0)]),
        ('Organic armor growth', 3.6, [
            ('burble_02', 0, 2.4, 0, 1, .55, False, 0),
            ('organic', .25, 2.5, 2.08, .7, .6, False, 0),
            ('scrap', .15, 2.5, 0, .38, .45, True, 0),
            ('eat_01', 1.3, 1, 0, .7, .55, False, 0),
            ('clank', 2.65, .75, 0, .9, .55, False, 0),
            ('spit_02', 2.9, .6, 0, .65, .7, False, 0)]),
        ('Rotor-powered deployment', 3.0, [
            ('rattle', 0, 2.45, 0, .75, .65, False, 24),
            ('scrap', .3, 2.15, 0, .55, 1.5, True, 45),
            *[('organic', .15 + i * .37, .34, 16.09, .65, .9 + i * .07, False, 0) for i in range(6)],
            ('heavy', 2.45, .5, 0, 1, .7, False, 0), ('spit_02', 2.4, .55, 0, .7, .8, False, 0)]),
        ('Three-stage industrial stomp', 3.3, [
            *[(name, at + shift, length, offset, gain, speed, reverse, 0)
              for at in [0, .95, 1.9]
              for name, shift, length, offset, gain, speed, reverse in [
                  ('scrap', 0, .42, 0, .7, .75, True),
                  ('heavy', .38, .55, 0, 1, .6, False),
                  ('organic', .35, .55, 2.08, .9, .8, False)]],
            ('rattle', 2.4, .8, 0, .5, .75, False, 0),
            ('burble_01', 2.65, .55, 0, .7, .8, False, 0)]),
    ]
    used: set[str] = set()
    cache: dict[tuple, list[float]] = {}
    outputs = []
    for index, (name, duration, recipe) in enumerate(recipes, 1):
        layers = []
        for source, at, length, offset, gain, speed, reverse, modulation in recipe:
            used.add(source)
            key = (source, speed)
            if key not in cache:
                cache[key] = H.load(source, speed, 45, 11000)
            values = H.cut(cache[key], length, offset, reverse)
            if modulation:
                values = [v * (.65 + .35 * math.sin(2 * math.pi * modulation * i / H.RATE))
                          for i, v in enumerate(values)]
            layers.append((at, values, gain))
        values = H.mix(duration, layers)
        for i in range(round(.08 * H.RATE)):
            values[-i - 1] *= i / (.08 * H.RATE)
        candidate = f'{identity}.{index}'
        evidence = H.write(ROOT / f'audio/alternatives/{identity}/{candidate}.wav', H.normalize(values, -6))
        row['alternatives'].append({'id': candidate, 'path': evidence['path'], 'name': name,
                                    'source_manifest': MANIFEST, 'generation_prompt': BRIEF,
                                    'review_status': 'Awaiting Sean selection; audition only',
                                    'provenance': 'CC0 LFA bodily foley, rubberduck mouth/metal and Kenney impacts.'})
        outputs.append({'id': candidate, 'name': name, 'layers': recipe, **evidence})
    sources = {}
    for name in sorted(used):
        path, manifest, author, license_name = H.SOURCES[name]
        sources[name] = {'path': path, 'source_manifest': manifest, 'author': author, 'license': license_name,
                         'sha256': hashlib.sha256((ROOT / path).read_bytes()).hexdigest()}
    (HERE / 'manifest.json').write_text(json.dumps({
        'date': '2026-12-04', 'brief': BRIEF, 'status': 'Six auditions; no runtime integration',
        'sources': sources, 'outputs': outputs, 'processing': H.PROCESSING,
        'layer_fields': ['source', 'onset', 'length', 'offset_after_pitch_and_onset_trim', 'gain',
                         'playback_speed', 'reverse', 'amplitude_modulation_hz'],
        'recipe': str(Path(__file__).relative_to(ROOT)),
    }, indent=2) + '\n')
    registry['sounds'].append(row)
    registry_path.write_text(json.dumps(registry, indent=2) + '\n')
    print([(o['id'], o['name'], o['duration_seconds']) for o in outputs])


if __name__ == '__main__':
    main()
