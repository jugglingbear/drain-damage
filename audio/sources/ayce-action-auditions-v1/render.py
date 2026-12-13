#!/usr/bin/env python3
"""Create recorded-material AYCE action auditions without changing runtime mappings."""

import hashlib
import importlib.util
import json
import uuid
from pathlib import Path

ROOT = Path(__file__).resolve().parents[3]
HERE = Path(__file__).resolve().parent
MANIFEST = str((HERE / 'manifest.json').relative_to(ROOT))
SPEC = importlib.util.spec_from_file_location('helpers', ROOT / 'audio/sources/starter-specials-auditions-v1/generate.py')
H = importlib.util.module_from_spec(SPEC)
SPEC.loader.exec_module(H)
BRIEF = ('AYCE Sushi Buffet: deep yelling/puking in the approved DD-S0103.19 huge grumbling voice. '
         'Fill other action gaps with brief recorded wet foley, substantial track bite, tongue lash/retraction, '
         'suction and emergence. All new sounds audition-only for Sean approval. No harsh distortion or beep synthesis.')
for key, suffix in [('growlA', '19'), ('growlC', '21')]:
    H.SOURCES[key] = (f'audio/alternatives/DD-S0103/DD-S0103.{suffix}.wav',
                       'audio/sources/hungry-head-low-growls-v2/manifest.json', 'StarNinjas', 'CC0-1.0')
for key in ['burble_01', 'burble_02', 'spit_01', 'spit_02', 'eat_01', 'breath']:
    H.SOURCES[key] = (f'audio/sources/recorded-creatures-cc0-v1/rubberduck/{key}.ogg',
                       'audio/sources/recorded-creatures-cc0-v1/manifest.json', 'rubberduck', 'CC0-1.0')
H.SOURCES['stone'] = ('audio/sources/flushfiend-shatter-v1/bfh1_rock_breaking_01.ogg',
                       'audio/sources/flushfiend-shatter-v1/manifest.json', 'rubberduck', 'CC0-1.0')


def main() -> None:
    """Write distinct action-bound designs with exact layer recipes and source hashes."""
    if (HERE / 'manifest.json').exists():
        raise FileExistsError('Preserve delivery')
    recipes = [
        ('ayce/attack/sushi-buffet', 'Sushi A — Low yelling heave', 1.08,
         'One vocal heave per sushi volley (1.15s spacing), not per individual projectile.', [
             ('growlA', 0, .94, .50, .95, 1), ('burble_02', .22, .68, .05, .45, .65),
             ('spit_02', .67, .37, .05, .5, .7)]),
        ('ayce/attack/sushi-buffet', 'Sushi B — Deeper churning retch', 1.08,
         'Alternative to A for each volley; one choice, no stacked heaves.', [
             ('growlC', 0, .95, .40, 1, 1), ('burble_01', .12, .78, .04, .65, .6),
             ('spit_01', .71, .33, 0, .4, .65)]),
        ('proposed-ayce/track-bite', 'Track bite — Jaw crunch and wet debris', .72,
         'Head-on Hunger bite at4.8s; Rear-end Buffet first bite; Taste Your Fear each committed strike.', [
             ('stone', 0, .65, .04, .8, .85), ('eat_01', .01, .37, 0, .7, .7),
             ('splash2', .10, .52, .1, .3, .9)]),
        ('proposed-ayce/tongue-lash', 'Tongue lash — Thick wet whip', .43,
         'Tongue Tripwire launch at2.4s, once for both tongue hazards.', [
             ('spit_02', 0, .39, .08, .8, .85), ('splash', .05, .33, .1, .4, 1.1)]),
        ('proposed-ayce/tongue-retract', 'Tongue retract — Sticky gulp', .52,
         'Only if/when visible tongue retracts; not on a timer while projectile remains onscreen.', [
             ('burble_01', 0, .48, .15, .7, .72), ('eat_01', .18, .30, .03, .5, .8)]),
        ('proposed-ayce/shark-emerge', 'Shark Attack — Heavy wet emergence', .82,
         'Once at nose emergence; no repeated sound when nose changes direction.', [
             ('splash2', 0, .75, .05, .9, .75), ('growlC', .05, .65, .65, .4, 1)]),
    ]
    registry_path = ROOT / 'audio/sound-registry.json'
    registry = json.loads(registry_path.read_text())
    used = set()
    outputs = []

    def deliver(key: str, label: str, values: list[float], trigger: str, layers: list) -> None:
        """Append a permanent audition, preserving existing slot identities."""
        row = next((r for r in registry['sounds'] if r['key'] == key), None)
        if row is None:
            number = max(int(r['id'][4:]) for r in registry['sounds']) + 1
            row = {'id': f'DD-S{number:04d}', 'uuid': str(uuid.uuid4()), 'key': key, 'section': 'Level 2',
                   'group': 'AYCE new action auditions', 'name': label, 'status': 'proposed', 'paths': [],
                   'source': MANIFEST, 'alternatives': []}
            registry['sounds'].append(row)
        suffix = max([int(a['id'].split('.')[-1]) for a in row.get('alternatives', [])] + [0]) + 1
        candidate = f"{row['id']}.{suffix}"
        fade = min(round(.055 * H.RATE), len(values))
        for i in range(fade):
            values[-i - 1] *= i / fade
        evidence = H.write(ROOT / f"audio/alternatives/{row['id']}/{candidate}.wav", H.normalize(values, -9))
        row.setdefault('alternatives', []).append({'id': candidate, 'path': evidence['path'], 'name': label,
                                                   'source_manifest': MANIFEST, 'generation_prompt': BRIEF,
                                                   'provenance': 'Approved StarNinjas low vocals and retained rubberduck CC0 foley.',
                                                   'review_status': 'New audition; awaiting Sean approval.'})
        outputs.append({'id': candidate, 'name': label, 'proposed_trigger': trigger, 'layers': layers, **evidence})

    for key, label, duration, trigger, layers in recipes:
        rendered = []
        for name, at, length, offset, gain, speed in layers:
            used.add(name)
            values = H.load(name, speed, 45 if name.startswith('growl') else 90, 8000)
            rendered.append((at, H.cut(values, length, offset), gain))
        deliver(key, label, H.mix(duration, rendered), trigger, layers)
    # Continuous water intake and inward breath: no endlessly repeated monster roar.
    used.update(['water', 'breath'])
    water = H.load('water', .85, 130, 5500)
    breath = H.load('breath', .8, 90, 4500)
    duration = 5.4
    layers = [(0, H.cut(water, duration, .35), .75)]
    for at in [0, .65, 1.30, 1.95, 2.60, 3.25, 3.90, 4.55]:
        layers.append((at, H.cut(breath, .80), .14))
    values = H.mix(duration, layers)
    for i in range(len(values)):
        t = i / H.RATE
        values[i] *= min(1, t / .18, (duration - t) / .35)
    deliver('proposed-ayce/suction', 'Industrial Inhalation — Continuous hungry intake', values,
            'Active phase only, maximum5.4s; cancel immediately on interruption/phase exit.',
            [{'water_speed': .85, 'water_offset': .35, 'breath_speed': .8, 'breath_interval': .65}])
    sources = {}
    for name in sorted(used):
        path, manifest, author, license_name = H.SOURCES[name]
        sources[name] = {'path': path, 'source_manifest': manifest, 'author': author, 'license': license_name,
                         'sha256': hashlib.sha256((ROOT / path).read_bytes()).hexdigest()}
    (HERE / 'manifest.json').write_text(json.dumps({
        'date': '2026-12-02', 'brief': BRIEF, 'status': 'Auditions only; no runtime or approved mappings changed',
        'outputs': outputs, 'sources': sources, 'processing': H.PROCESSING,
        'recipe': str(Path(__file__).relative_to(ROOT)),
        'mix_plan': 'Choose one sushi voice. Suppress onset growl when new action voice plays. One action voice; hit/death priority.',
        'limits': 'Designed fictional composites; subjective action fit awaits Sean. Retraction needs a visible runtime event.'
    }, indent=2) + '\n')
    registry_path.write_text(json.dumps(registry, indent=2) + '\n')
    print([(o['id'], o['name'], o['duration_seconds']) for o in outputs])


if __name__ == '__main__':
    main()
