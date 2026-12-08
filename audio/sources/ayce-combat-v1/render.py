#!/usr/bin/env python3
"""Derive a short AYCE hit from approved C; retain approved B unchanged for death."""

import array
import hashlib
import json
import shutil
import uuid
import wave
from pathlib import Path

ROOT = Path(__file__).resolve().parents[3]
HERE = Path(__file__).resolve().parent
MANIFEST = str((HERE / 'manifest.json').relative_to(ROOT))


def main() -> None:
    """Preserve approved sources and record exact runtime mappings and trims."""
    if (HERE / 'manifest.json').exists():
        raise FileExistsError('Preserve delivery')
    registry_path = ROOT / 'audio/sound-registry.json'
    registry = json.loads(registry_path.read_text())
    number = max(int(row['id'][4:]) for row in registry['sounds']) + 1
    outputs = []
    for index, (event, selected, gain) in enumerate([('hit', 'DD-S0103.21', -3), ('death', 'DD-S0103.20', 0)]):
        source = ROOT / f'audio/alternatives/DD-S0103/{selected}.wav'
        runtime = ROOT / f'assets/audio/sfx/ayce-combat-v1/{event}.wav'
        runtime.parent.mkdir(parents=True, exist_ok=True)
        if runtime.exists():
            raise FileExistsError(runtime)
        start = 0
        with wave.open(str(source)) as wav:
            params = wav.getparams()
            pcm = array.array('h', wav.readframes(wav.getnframes()))
        if event == 'hit':
            length = round(.32 * params.framerate)
            step = round(.02 * params.framerate)
            start = max(range(0, len(pcm) - length, step), key=lambda i: sum(v * v for v in pcm[i:i + length]))
            pcm = pcm[start:start + length]
            for i in range(round(.008 * params.framerate)):
                pcm[i] = round(pcm[i] * i / (.008 * params.framerate))
            for i in range(round(.06 * params.framerate)):
                pcm[-i - 1] = round(pcm[-i - 1] * i / (.06 * params.framerate))
            with wave.open(str(runtime), 'wb') as wav:
                wav.setparams(params)
                wav.writeframes(pcm.tobytes())
        else:
            shutil.copyfile(source, runtime)
        identity = f'DD-S{number + index:04d}'
        audition = ROOT / f'audio/alternatives/{identity}/{identity}.1.wav'
        audition.parent.mkdir(parents=True, exist_ok=True)
        shutil.copyfile(runtime, audition)
        registry['sounds'].append({'id': identity, 'uuid': str(uuid.uuid4()), 'key': f'creature/ayce/{event}',
                                  'name': f'AYCE — {event}', 'section': 'Level 2', 'group': 'AYCE',
                                  'status': 'proposed', 'paths': [], 'source': MANIFEST,
                                  'alternatives': [{'id': identity + '.1', 'path': str(audition.relative_to(ROOT)),
                                                    'name': f'AYCE {event} — approved huge vocal',
                                                    'source_manifest': MANIFEST,
                                                    'provenance': f'StarNinjas CC0; approved {selected}, -9semitones retained.'}]})
        outputs.append({'event': event, 'candidate': identity + '.1', 'path': str(runtime.relative_to(ROOT)),
                        'gain_db': gain, 'loop': False, 'duration_seconds': len(pcm) / params.framerate,
                        'selected_source': selected, 'source_path': str(source.relative_to(ROOT)),
                        'source_start_seconds': start / params.framerate,
                        'sha256': hashlib.sha256(runtime.read_bytes()).hexdigest()})
    data = {'source_manifest': MANIFEST, 'cues': {o['event']: o for o in outputs}}
    (ROOT / 'data/ayce-audio.json').write_text(json.dumps(data, indent=2) + '\n')
    (HERE / 'manifest.json').write_text(json.dumps({
        'date': '2026-12-02', 'status': 'Engineering-authorized action assignment; integration and mix review pending',
        'source_manifest': 'audio/sources/hungry-head-low-growls-v2/manifest.json',
        'author': 'StarNinjas', 'license': 'CC0-1.0', 'outputs': outputs,
        'recipe': str(Path(__file__).relative_to(ROOT)),
        'processing': 'Hit: strongest320ms segment with8ms attack and60ms release. Death: byte-identical approved B.',
        'provenance': 'Approved performed growls retain -9semitone pitch. No changes to entrance .19.'
    }, indent=2) + '\n')
    registry_path.write_text(json.dumps(registry, indent=2) + '\n')
    print([(o['candidate'], o['event'], o['duration_seconds']) for o in outputs])


if __name__ == '__main__':
    main()
