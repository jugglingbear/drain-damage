#!/usr/bin/env python3
"""Render three smooth low-to-high BFP generator charge auditions."""

import importlib.util
import json
import math
import uuid
from pathlib import Path

ROOT = Path(__file__).resolve().parents[3]
HERE = Path(__file__).resolve().parent
SPEC = importlib.util.spec_from_file_location('helpers', ROOT / 'audio/sources/starter-specials-auditions-v1/generate.py')
H = importlib.util.module_from_spec(SPEC)
SPEC.loader.exec_module(H)
MANIFEST = str((HERE / 'manifest.json').relative_to(ROOT))
BRIEF = ('BFP charging feedback while fire held: starts low and grows in pitch and intensity over two seconds, '
         'like a generator warming quickly. Three smooth distinct choices. Audition only before Sean selects.')


def main() -> None:
    """Create versioned candidates with native smooth oscillators and documented envelopes."""
    if (HERE / 'manifest.json').exists():
        raise FileExistsError('Preserve delivery')
    registry_path = ROOT / 'audio/sound-registry.json'
    registry = json.loads(registry_path.read_text())
    number = max(int(row['id'][4:]) for row in registry['sounds']) + 1
    identity = f'DD-S{number:04d}'
    record = {'id': identity, 'uuid': str(uuid.uuid4()), 'key': 'proposed-bfp/charge', 'section': 'Level 2',
              'group': 'BFP charge auditions', 'name': 'Generator charging', 'status': 'proposed', 'paths': [],
              'source': MANIFEST, 'alternatives': []}
    outputs = []
    for index, (label, start, end, curve) in enumerate([
            ('A — Heavy generator spin-up', 65, 650, 1.35),
            ('B — Smooth rising energy whine', 110, 1200, 1.0),
            ('C — Accelerating turbine pulse', 80, 880, .85)]):
        values = []
        phase = 0.0
        rotor_phase = 0.0
        for sample in range(2 * H.RATE):
            t = sample / H.RATE
            progress = t / 2
            frequency = start * (end / start) ** (progress ** curve)
            phase += 2 * math.pi * frequency / H.RATE
            rotor_phase += 2 * math.pi * (5 + 40 * progress * progress) / H.RATE
            if index == 0:
                tone = math.sin(phase) + .32 * math.sin(2 * phase) + .13 * math.sin(3 * phase)
                tone *= .87 + .13 * math.sin(rotor_phase)
            elif index == 1:
                tone = math.sin(phase + (.15 + .65 * progress) * math.sin(2 * phase))
                tone += .16 * math.sin(phase * .5)
            else:
                tone = math.sin(phase) + .25 * math.sin(phase * 1.5)
                tone *= .65 + .35 * math.sin(rotor_phase)
            # Rising RMS and pitch, with short click-prevention fades rather than distortion.
            envelope = .17 + .83 * progress ** 1.2
            envelope *= min(1, t / .025, (2 - t) / .035)
            values.append(tone * envelope)
        candidate = f'{identity}.{index + 1}'
        evidence = H.write(ROOT / f'audio/alternatives/{identity}/{candidate}.wav', H.normalize(values, -8))
        record['alternatives'].append({'id': candidate, 'path': evidence['path'], 'name': label,
                                       'source_manifest': MANIFEST, 'generation_prompt': BRIEF,
                                       'provenance': 'Original smooth oscillator synthesis; no third-party samples.'})
        outputs.append({'id': candidate, 'description': label, 'start_hz': start, 'end_hz': end,
                        'pitch_curve_exponent': curve, **evidence})
    registry['sounds'].append(record)
    registry_path.write_text(json.dumps(registry, indent=2) + '\n')
    (HERE / 'manifest.json').write_text(json.dumps({
        'date': '2026-12-01', 'brief': BRIEF, 'status': 'Audition only; selection before runtime integration',
        'outputs': outputs, 'recipe': str(Path(__file__).relative_to(ROOT)),
        'provenance': 'Original sample-free synthesis; continuous phase, no clipping or bit reduction.',
        'timing': 'Two-second ramp only; full-charge hold behavior to be synchronized with host after selection.'
    }, indent=2) + '\n')
    print([(o['id'], o['description']) for o in outputs])


if __name__ == '__main__':
    main()
