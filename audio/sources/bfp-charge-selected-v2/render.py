#!/usr/bin/env python3
"""Extend selected turbine charge into a phase-continuous high-band hold."""

import importlib.util
import json
import math
from pathlib import Path

ROOT = Path(__file__).resolve().parents[3]
HERE = Path(__file__).resolve().parent
SPEC = importlib.util.spec_from_file_location(
    'helpers', ROOT / 'audio/sources/starter-specials-auditions-v1/generate.py')
H = importlib.util.module_from_spec(SPEC)
SPEC.loader.exec_module(H)
MANIFEST = str((HERE / 'manifest.json').relative_to(ROOT))


def main() -> None:
    """Render two seconds of rise and a one-second cyclic sustain in one stream."""
    if (HERE / 'manifest.json').exists():
        raise FileExistsError('Preserve delivery')
    phase = 0.0
    rotor = 0.0
    values = []
    for i in range(3 * H.RATE):
        t = i / H.RATE
        if t < 2:
            progress = t / 2
            frequency = 80 * 11 ** (progress ** .85)
            rotor_hz = 5 + 40 * progress * progress
            envelope = (.17 + .83 * progress ** 1.2) * min(1, t / .025)
        else:
            # Mean836Hz and44Hz excursion yield792–880Hz, exactly90–100% of the final pitch.
            # Integer cycles per one-second hold keep both tone partials and rotor phase periodic.
            frequency = 836 + 44 * math.cos(4 * math.pi * (t - 2))
            rotor_hz = 45
            envelope = 1.0
        phase += 2 * math.pi * frequency / H.RATE
        rotor += 2 * math.pi * rotor_hz / H.RATE
        values.append((math.sin(phase) + .25 * math.sin(phase * 1.5))
                      * (.65 + .35 * math.sin(rotor)) * envelope)
    values = H.normalize(values, -8)
    runtime = H.write(ROOT / 'assets/audio/sfx/bfp-charge-v2/charge-hold.wav', values)
    preview = values[:2 * H.RATE] + values[2 * H.RATE:] * 4
    for i in range(round(.06 * H.RATE)):
        preview[-i - 1] *= i / (.06 * H.RATE)
    registry_path = ROOT / 'audio/sound-registry.json'
    registry = json.loads(registry_path.read_text())
    slot = next(r for r in registry['sounds'] if r['id'] == 'DD-S0210')
    suffix = max(int(a['id'].split('.')[-1]) for a in slot['alternatives']) + 1
    candidate = f'DD-S0210.{suffix}'
    evidence = H.write(ROOT / f'audio/alternatives/DD-S0210/{candidate}.wav', preview)
    selected = next(a for a in slot['alternatives'] if a['id'] == 'DD-S0210.6')
    selected['review_status'] = 'Selected by Sean; charge shortened to2sec for build279, retain90–100% hold.'
    slot['alternatives'].append({'id': candidate, 'path': evidence['path'],
                                'name': 'Selected turbine — 2s rise + 4s high warble demonstration',
                                'source_manifest': MANIFEST,
                                'provenance': 'Original synthesis extending selected DD-S0210.6.'})
    registry_path.write_text(json.dumps(registry, indent=2) + '\n')
    (HERE / 'manifest.json').write_text(json.dumps({
        'date': '2026-12-04', 'selected': 'DD-S0210.6', 'runtime': runtime, 'preview': evidence,
        'loop_begin_samples': 2 * H.RATE, 'loop_end_samples': 3 * H.RATE,
        'hold_frequency_hz': [792, 880], 'warble_hz': 2, 'gain_db': -5,
        'recipe': str(Path(__file__).relative_to(ROOT)), 'provenance': 'Original sample-free synthesis.',
        'status': 'Sean-authorized two-second charge; Engineering build279 integration pending.',
        'supersedes': 'audio/sources/bfp-charge-selected-v1/manifest.json',
        'charge_seconds': 2.0, 'candidate': candidate
    }, indent=2) + '\n')
    print(candidate)


if __name__ == '__main__':
    main()
