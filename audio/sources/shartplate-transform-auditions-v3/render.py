#!/usr/bin/env python3
"""Extend the selected siege deployment with a sustained recorded fart release."""

import array
import hashlib
import json
import math
import subprocess
import wave
from pathlib import Path

ROOT = Path(__file__).resolve().parents[3]
HERE = Path(__file__).resolve().parent
MANIFEST = str((HERE / 'manifest-final.json').relative_to(ROOT))
BASE = 'audio/alternatives/DD-S0228/DD-S0228.10.wav'
FART = 'assets/audio/sfx/board-super-fart-v1/huge-fart.wav'
RATE = 44100
BRIEF = ('Sean accepted all six mechanical directions and asked Audio to choose one, replacing the tiny ignition '
         'with a big long fart. Choose Siege gearbox DD-S0228.10. Preserve two-second morph; follow with '
         '3.6 seconds of sustained low wet fart propulsion and a tapered sputtering finish. Audition revision only.')


def main() -> None:
    """Create the next permanent candidate without overwriting any previous sound."""
    if (HERE / 'manifest-final.json').exists():
        raise FileExistsError('Preserve existing delivery')
    registry_path = ROOT / 'audio/sound-registry.json'
    registry = json.loads(registry_path.read_text())
    row = next(r for r in registry['sounds'] if r['id'] == 'DD-S0228')
    suffix = max(int(a['id'].split('.')[-1]) for a in row['alternatives']) + 1
    candidate = f"{row['id']}.{suffix}"
    output = ROOT / f"audio/alternatives/{row['id']}/{candidate}.wav"
    filters = (
        '[0:a]atrim=duration=2,asetpts=PTS-STARTPTS,afade=t=out:st=1.985:d=0.015[a];'
        '[1:a]atrim=start=0.30:duration=1.45,asetpts=PTS-STARTPTS,atempo=0.5,atempo=0.81,'
        'highpass=f=40,lowpass=f=6500,loudnorm=I=-18:TP=-5:LRA=7,aresample=44100,'
        'apad,atrim=duration=3.6,afade=t=in:d=0.015,afade=t=out:st=3.2:d=0.4,'
        'adelay=2000[b];[a][b]amix=inputs=2:normalize=0,apad,atrim=duration=5.6[out]'
    )
    command = ['ffmpeg', '-v', 'error', '-n', '-i', str(ROOT / BASE), '-i', str(ROOT / FART),
               '-filter_complex', filters, '-map', '[out]', '-ar', str(RATE), '-ac', '1',
               '-c:a', 'pcm_s16le', str(output)]
    subprocess.run(command, check=True)
    with wave.open(str(output)) as wav:
        samples = array.array('h', wav.readframes(wav.getnframes()))
    evidence = {'path': str(output.relative_to(ROOT)), 'duration_seconds': len(samples) / RATE,
                'peak_dbfs': round(20 * math.log10(max(map(abs, samples)) / 32768), 3),
                'sha256': hashlib.sha256(output.read_bytes()).hexdigest()}
    name = 'Siege gearbox — long fart ignition'
    row['alternatives'].append({'id': candidate, 'path': evidence['path'], 'name': name,
                                'source_manifest': MANIFEST, 'generation_prompt': BRIEF,
                                'provenance': 'Approved mechanical audition plus LFA CC0 recorded mouth/hand fart foley.',
                                'review_status': 'Mechanical direction accepted; extended fart revision awaiting listening.'})
    for alternative in row['alternatives']:
        if alternative['id'] in [f'DD-S0228.{i}' for i in range(7, 13)]:
            alternative['review_status'] = 'Accepted direction by Sean; Audio chose .10 for requested longer fart revision.'
    row['source'] = MANIFEST
    sources = [{'path': path, 'sha256': hashlib.sha256((ROOT / path).read_bytes()).hexdigest()}
               for path in [BASE, FART]]
    (HERE / 'manifest-final.json').write_text(json.dumps({
        'date': '2026-12-04', 'brief': BRIEF, 'status': 'Audition revision; no runtime integration',
        'selected_base': 'DD-S0228.10', 'accepted_directions': [f'DD-S0228.{i}' for i in range(7, 13)],
        'outputs': [{'id': candidate, 'name': name, **evidence}], 'sources': sources,
        'source_manifests': ['audio/sources/shartplate-transform-auditions-v2/manifest.json',
                             'audio/sources/board-super-fart-v1/manifest.json'],
        'timing': {'morph_seconds': 2.0, 'fart_start_seconds': 2.0, 'fart_duration_seconds': 3.6},
        'processing': filters, 'recipe': str(Path(__file__).relative_to(ROOT)),
        'note': 'Fart stretched at constant pitch; no gameplay timing extension implied. '
                'Original two-second assembly retained; original short ignition replaced.',
    }, indent=2) + '\n')
    registry_path.write_text(json.dumps(registry, indent=2) + '\n')
    print(candidate, evidence)


if __name__ == '__main__':
    main()
