#!/usr/bin/env python3
"""Fit approved retches to volley spacing without changing pitch or overwriting auditions."""

import hashlib
import json
import subprocess
import wave
from pathlib import Path

ROOT = Path(__file__).resolve().parents[3]
HERE = Path(__file__).resolve().parent
MANIFEST = str((HERE / 'manifest.json').relative_to(ROOT))


def main() -> None:
    """Create three pitch-preserving1.10s runtime derivatives and their catalog alternatives."""
    if (HERE / 'manifest.json').exists():
        raise FileExistsError('Preserve delivery')
    registry_path = ROOT / 'audio/sound-registry.json'
    registry = json.loads(registry_path.read_text())
    slot = next(r for r in registry['sounds'] if r['id'] == 'DD-S0215')
    variants = []
    for suffix in [3, 4, 5]:
        source = ROOT / f'audio/alternatives/DD-S0215/DD-S0215.{suffix}.wav'
        with wave.open(str(source)) as wav:
            duration = wav.getnframes() / wav.getframerate()
        runtime = ROOT / f'assets/audio/sfx/ayce-sushi-v1/retch-{suffix}.wav'
        runtime.parent.mkdir(parents=True, exist_ok=True)
        filters = f'atempo={duration / 1.10},apad,atrim=duration=1.10,afade=t=out:st=1.06:d=0.04'
        subprocess.run(['ffmpeg', '-v', 'error', '-n', '-i', str(source), '-af', filters,
                        '-ar', '44100', '-ac', '1', '-c:a', 'pcm_s16le', str(runtime)], check=True)
        number = max(int(a['id'].split('.')[-1]) for a in slot['alternatives']) + 1
        candidate = f'DD-S0215.{number}'
        audition = ROOT / f'audio/alternatives/DD-S0215/{candidate}.wav'
        audition.write_bytes(runtime.read_bytes())
        slot['alternatives'].append({'id': candidate, 'path': str(audition.relative_to(ROOT)),
                                     'name': f'Volley-fit approved .{suffix} — 1.10s', 'source_manifest': MANIFEST,
                                     'provenance': f'Pitch-preserving timing derivative of approved DD-S0215.{suffix}.'})
        variants.append({'path': str(runtime.relative_to(ROOT)), 'gain_db': -3,
                         'candidate': candidate, 'approved_source': f'DD-S0215.{suffix}',
                         'duration_seconds': 1.1, 'filters': filters,
                         'sha256': hashlib.sha256(runtime.read_bytes()).hexdigest()})
    data_path = ROOT / 'data/ayce-audio.json'
    data = json.loads(data_path.read_text())
    data['sushi'] = {'variants': variants, 'interruption_fade_seconds': .06,
                    'trigger': 'Once per volley; no generic sushi onset growl; rotation persists across attacks.'}
    data['attacks'].pop('sushi-buffet', None)
    data['action_coverage']['sushi-buffet'] = 'Rotate approved male retches once per volley,1.10s each; suppress onset growl.'
    data_path.write_text(json.dumps(data, indent=2) + '\n')
    registry_path.write_text(json.dumps(registry, indent=2) + '\n')
    (HERE / 'manifest.json').write_text(json.dumps({
        'date': '2026-12-02', 'selected': ['DD-S0215.3', 'DD-S0215.4', 'DD-S0215.5'],
        'source_manifest': 'audio/sources/ayce-sushi-v2/manifest.json', 'variants': variants,
        'recipe': str(Path(__file__).relative_to(ROOT)), 'status': 'Approved rotation; runtime delivery pending build',
        'timing': 'Pitch-preserving tempo fit to1.10s leaves50ms gap at1.15s volley spacing; whole gesture retained.'
    }, indent=2) + '\n')
    print([v['candidate'] for v in variants])


if __name__ == '__main__':
    main()
