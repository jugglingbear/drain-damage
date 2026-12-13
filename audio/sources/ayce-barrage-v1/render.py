#!/usr/bin/env python3
"""Fit approved Flush mouth-water audio to the AYCE barrage cadence."""

import array
import hashlib
import json
import subprocess
import uuid
import wave
from pathlib import Path

ROOT = Path(__file__).resolve().parents[3]
HERE = Path(__file__).resolve().parent
MANIFEST = str((HERE / 'manifest.json').relative_to(ROOT))
SOURCE = ROOT / 'assets/audio/sfx/flush-buttons-v1/DD-S0205.7.wav'
RUNTIME = ROOT / 'assets/audio/sfx/ayce-barrage-v1/spit.wav'
BRIEF = ('Reuse recognizable approved Flush mouth-water audio for a short AYCE barrage spit, once per0.70s '
         'volley. Separate impact voice at+0.65s; ordinary Flush splash or louder material crunch. '
         'Provisional listening fit; Engineering authorized trim/fade, no new voice recording.')


def main() -> None:
    """Retain originals and register one shortened source derivative with exact provenance."""
    if (HERE / 'manifest.json').exists():
        raise FileExistsError('Preserve prior render')
    with wave.open(str(SOURCE)) as wav:
        rate = wav.getframerate()
        assert wav.getnchannels() == 1 and wav.getsampwidth() == 2
        samples = array.array('h', wav.readframes(wav.getnframes()))
    length = round(.55 * rate)
    offsets = range(0, len(samples) - length + 1, round(.01 * rate))
    start = max(offsets, key=lambda i: sum(v * v for v in samples[i:i + length])) / rate
    filters = (f'atrim=start={start}:duration=0.55,asetpts=PTS-STARTPTS,'
               'afade=t=in:d=0.008,afade=t=out:st=0.50:d=0.05')
    RUNTIME.parent.mkdir(parents=True, exist_ok=True)
    subprocess.run(['ffmpeg', '-v', 'error', '-n', '-i', str(SOURCE), '-af', filters,
                    '-ar', '44100', '-ac', '1', '-c:a', 'pcm_s16le', str(RUNTIME)], check=True)
    registry_path = ROOT / 'audio/sound-registry.json'
    registry = json.loads(registry_path.read_text())
    identity = f"DD-S{max(int(r['id'][4:]) for r in registry['sounds']) + 1:04d}"
    candidate = identity + '.1'
    audition = ROOT / f'audio/alternatives/{identity}/{candidate}.wav'
    audition.parent.mkdir(parents=True, exist_ok=True)
    if audition.exists():
        raise FileExistsError(audition)
    audition.write_bytes(RUNTIME.read_bytes())
    spit = {'path': str(RUNTIME.relative_to(ROOT)), 'candidate': candidate, 'source_candidate': 'DD-S0205.7',
            'gain_db': -3, 'loop': False, 'duration_seconds': .55,
            'sha256': hashlib.sha256(RUNTIME.read_bytes()).hexdigest(), 'source_manifest': MANIFEST}
    data_path = ROOT / 'data/ayce-audio.json'
    data = json.loads(data_path.read_text())
    impact = {'path': 'assets/audio/sfx/level-two-flush-v1/debris-impact.wav', 'candidate': 'DD-S0088',
              'gain_db': -6, 'loop': False, 'duration_seconds': .32,
              'source_manifest': 'audio/sources/level-two-flush-v1/manifest.json'}
    impact['sha256'] = hashlib.sha256((ROOT / impact['path']).read_bytes()).hexdigest()
    data['barrage'] = {'spit': spit, 'impact': impact, 'heavy': data['crunch'].copy(),
                       'volley_interval_seconds': .7, 'impact_delay_seconds': .65,
                       'trigger': 'One spit per volley; one ordinary/heavy impact per column. Separate bounded voices.',
                       'selection_status': 'Existing Flush and approved-source reuse; shortened spit/mix provisional.',
                       'lifecycle': 'Pause/resume, mute/reset, death/fall/capture cancel. No queued muted cues.'}
    data_path.write_text(json.dumps(data, indent=2) + '\n')
    registry['sounds'].append({'id': identity, 'uuid': str(uuid.uuid4()), 'key': 'ayce/barrage/spit',
                               'section': 'Level 2', 'group': 'AYCE', 'name': 'AYCE barrage — short wet spit',
                               'paths': [], 'source': MANIFEST, 'status': 'proposed',
                               'alternatives': [{'id': candidate, 'path': str(audition.relative_to(ROOT)),
                                                 'source_manifest': MANIFEST, 'name': 'Flush-derived wet spit',
                                                 'generation_prompt': BRIEF, 'review_status': 'Provisional listening fit'}]})
    registry_path.write_text(json.dumps(registry, indent=2) + '\n')
    (HERE / 'manifest.json').write_text(json.dumps({
        'date': '2026-12-04', 'brief': BRIEF, 'source': str(SOURCE.relative_to(ROOT)),
        'source_sha256': hashlib.sha256(SOURCE.read_bytes()).hexdigest(), 'source_start_seconds': start,
        'source_manifest': 'audio/sources/flush-button-v3/manifest.json', 'processing': filters,
        'runtime': spit, 'audition': str(audition.relative_to(ROOT)),
        'recipe': str(Path(__file__).relative_to(ROOT)),
        'status': 'Audio controller delivery; host integration/build owned by Engineering.',
    }, indent=2) + '\n')
    print(candidate, start)


if __name__ == '__main__':
    main()
