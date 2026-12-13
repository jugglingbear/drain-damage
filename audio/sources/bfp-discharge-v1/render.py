#!/usr/bin/env python3
"""Render bounded BFP ray and recorded organic sustain with a short failed-charge fart."""

import hashlib
import importlib.util
import json
import math
import shutil
import uuid
from pathlib import Path

ROOT = Path(__file__).resolve().parents[3]
HERE = Path(__file__).resolve().parent
SPEC = importlib.util.spec_from_file_location('helpers', ROOT / 'audio/sources/starter-specials-auditions-v1/generate.py')
H = importlib.util.module_from_spec(SPEC)
SPEC.loader.exec_module(H)
MANIFEST = str((HERE / 'manifest.json').relative_to(ROOT))
BRIEF = ('BFP charged discharge layers a smooth raygun tone and sustained wet performed foley until host stop. '
         'Undercharged release gives a brief harmless fart. No damage or duration controlled by audio.')


def main() -> None:
    """Preserve original foley and register identical runtime and audition files."""
    if (HERE / 'manifest.json').exists():
        raise FileExistsError('Preserve originals')
    source = 'audio/sources/ride-fidget-fart-v1/original-gastric-distress.wav'
    H.SOURCES['organic'] = (source, 'audio/sources/ride-fidget-fart-v1/manifest.json', 'LFA', 'CC0-1.0')
    organic = H.load('organic', 1, 50, 7000)
    grain = H.cut(organic, .72, 2.08)
    length = round(1.2 * H.RATE)
    wet = [0.0] * length
    for onset in [0, .4, .8]:
        for i, value in enumerate(grain):
            # Circular overlap creates a continuous foley bed without a quiet padded tail.
            wet[(round(onset * H.RATE) + i) % length] += value
    ray = []
    for i in range(length):
        t = i / H.RATE
        ray.append((math.sin(2 * math.pi * 180 * t + 1.1 * math.sin(2 * math.pi * 30 * t))
                    + .22 * math.sin(2 * math.pi * 360 * t)) * (.85 + .15 * math.cos(2 * math.pi * 5 * t)))
    ray[-1] = ray[0]
    wet[-1] = wet[0]
    fart = H.cut(organic, .42, 2.10)
    registry_path = ROOT / 'audio/sound-registry.json'
    registry = json.loads(registry_path.read_text())
    number = max(int(r['id'][4:]) for r in registry['sounds']) + 1
    outputs = []
    for index, (key, values, loop, gain) in enumerate([
            ('ray', ray, True, -8), ('poop', wet, True, -5), ('fart', fart, False, -5)]):
        identity = f'DD-S{number + index:04d}'
        candidate = identity + '.1'
        runtime = ROOT / f'assets/audio/sfx/bfp-discharge-v1/{key}.wav'
        evidence = H.write(runtime, H.normalize(values, -10))
        audition = ROOT / f'audio/alternatives/{identity}/{candidate}.wav'
        audition.parent.mkdir(parents=True, exist_ok=True)
        if audition.exists():
            raise FileExistsError(audition)
        shutil.copyfile(runtime, audition)
        registry['sounds'].append({'id': identity, 'uuid': str(uuid.uuid4()), 'key': f'level-two-bfp/{key}',
                                  'section': 'Level 2', 'group': 'BFP discharge', 'name': f'BFP — {key}',
                                  'paths': [], 'source': MANIFEST, 'status': 'proposed',
                                  'alternatives': [{'id': candidate, 'path': str(audition.relative_to(ROOT)),
                                                    'name': f'BFP {key}', 'source_manifest': MANIFEST,
                                                    'generation_prompt': BRIEF,
                                                    'provenance': 'Original smooth FM ray; LFA CC0 mouth/hand foley.'}]})
        outputs.append({'id': candidate, 'key': key, 'loop': loop, 'gain_db': gain, **evidence})
    (HERE / 'manifest.json').write_text(json.dumps({
        'date': '2026-12-01', 'brief': BRIEF, 'status': 'Engineering-requested integration; subjective mix pending',
        'source': source, 'source_sha256': hashlib.sha256((ROOT / source).read_bytes()).hexdigest(),
        'license_evidence': 'audio/sources/ride-fidget-fart-v1/manifest.json', 'outputs': outputs,
        'recipe': str(Path(__file__).relative_to(ROOT)), 'processing': H.PROCESSING,
        'lifecycle': 'Two dedicated voices; charged loops until bfp_stop; undercharged fart one-shot; host owns timing.'
    }, indent=2) + '\n')
    registry_path.write_text(json.dumps(registry, indent=2) + '\n')
    print([(o['id'], o['key']) for o in outputs])


if __name__ == '__main__':
    main()
