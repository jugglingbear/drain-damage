#!/usr/bin/env python3
"""Fit the approved Shartplate cue to a five-second morph and reveal sequence."""

import array
import hashlib
import json
import math
import shutil
import subprocess
import wave
from pathlib import Path

ROOT = Path(__file__).resolve().parents[3]
HERE = Path(__file__).resolve().parent
MANIFEST = str((HERE / 'manifest.json').relative_to(ROOT))
SOURCE = 'audio/alternatives/DD-S0228/DD-S0228.14.wav'
RUNTIME = 'assets/audio/sfx/shartplate-transform-v1/transformation.wav'
BRIEF = ('Sean approved the Siege gearbox with long fart and requested a matching five-second transformation '
         'sequence and Engineering integration. Preserve the two-second mechanical assembly; fit the approved '
         '3.6-second fart tail into three seconds with pitch-preserving tempo adjustment. '
         'Crawl2s plus powered reveal3s; no change to prior clear travel, howl or zoom.')


def main() -> None:
    """Retain the approved original and publish the timing derivative and integration contract."""
    if (HERE / 'manifest.json').exists():
        raise FileExistsError('Preserve existing delivery')
    registry_path = ROOT / 'audio/sound-registry.json'
    registry = json.loads(registry_path.read_text())
    row = next(r for r in registry['sounds'] if r['id'] == 'DD-S0228')
    suffix = max(int(a['id'].split('.')[-1]) for a in row['alternatives']) + 1
    candidate = f"{row['id']}.{suffix}"
    output = ROOT / RUNTIME
    output.parent.mkdir(parents=True, exist_ok=True)
    filters = (
        '[0:a]asplit=2[a][b];[a]atrim=end=2,asetpts=PTS-STARTPTS[head];'
        '[b]atrim=start=2,asetpts=PTS-STARTPTS,atempo=1.2,apad,atrim=duration=3,'
        'afade=t=out:st=2.7:d=0.3[tail];[head][tail]concat=n=2:v=0:a=1[out]'
    )
    subprocess.run(['ffmpeg', '-v', 'error', '-n', '-i', str(ROOT / SOURCE), '-filter_complex', filters,
                    '-map', '[out]', '-ar', '44100', '-ac', '1', '-c:a', 'pcm_s16le', str(output)], check=True)
    audition = ROOT / f"audio/alternatives/{row['id']}/{candidate}.wav"
    if audition.exists():
        raise FileExistsError(audition)
    shutil.copyfile(output, audition)
    with wave.open(str(output)) as wav:
        rate = wav.getframerate()
        samples = array.array('h', wav.readframes(wav.getnframes()))
    evidence = {'path': RUNTIME, 'duration_seconds': len(samples) / rate,
                'peak_dbfs': round(20 * math.log10(max(map(abs, samples)) / 32768), 3),
                'sha256': hashlib.sha256(output.read_bytes()).hexdigest()}
    name = 'Selected Siege gearbox — five-second transformation and long fart'
    row['alternatives'].append({'id': candidate, 'path': str(audition.relative_to(ROOT)), 'name': name,
                                'source_manifest': MANIFEST, 'generation_prompt': BRIEF,
                                'review_status': 'Approved timing alignment; Engineering integration authorized',
                                'provenance': 'Timing derivative of approved DD-S0228.14; original CC0 sources retained.'})
    for alternative in row['alternatives']:
        if alternative['id'] == 'DD-S0228.14':
            alternative['review_status'] = 'Accepted by Sean; five-second timing alignment and integration authorized.'
    row['source'] = MANIFEST
    (HERE / 'manifest.json').write_text(json.dumps({
        'date': '2026-12-04', 'brief': BRIEF, 'candidate': candidate, 'approved_source': 'DD-S0228.14',
        'status': 'Audio delivered; Engineering runtime integration and build pending',
        'runtime': evidence, 'audition': str(audition.relative_to(ROOT)), 'gain_db': 0, 'loop': False,
        'source': SOURCE, 'source_sha256': hashlib.sha256((ROOT / SOURCE).read_bytes()).hexdigest(),
        'source_manifest': 'audio/sources/shartplate-transform-auditions-v3/manifest-final.json',
        'filters': filters, 'recipe': str(Path(__file__).relative_to(ROOT)),
        'timing_seconds': {'crawl': 2.0, 'reveal': 3.0, 'total_from_crawl_start': 5.0,
                           'gas_onset': 2.0, 'clear_unchanged': 3.0, 'howl_unchanged': 1.2, 'zoom_unchanged': 1.2},
        'integration': {'owner': 'Engineering', 'trigger': 'Once at zoom-to-crawl transition',
                        'voice': 'Dedicated nonlooping voice; do not interrupt approved entrance howl',
                        'lifecycle': 'Pause/resume preserves position; mute cancels without replay; stop on reset/death/menu.',
                        'boundaries': 'Do not stop at crawl-to-reveal; finish before ready/dialogue. No extra ignition layer.',
                        'registry_key': 'proposed-shartplate/transformation',
                        'registry_note': 'Reuse DD-S0228 and current key when adding runtime generator mapping.'},
    }, indent=2) + '\n')
    registry_path.write_text(json.dumps(registry, indent=2) + '\n')
    print(candidate, evidence)


if __name__ == '__main__':
    main()
