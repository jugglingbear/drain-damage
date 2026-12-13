#!/usr/bin/env python3
"""Prepare actual male retching/heaving performances for AYCE sushi review."""

import array
import hashlib
import importlib.util
import json
import subprocess
from pathlib import Path

ROOT = Path(__file__).resolve().parents[3]
HERE = Path(__file__).resolve().parent
SPEC = importlib.util.spec_from_file_location('helpers', ROOT / 'audio/sources/starter-specials-auditions-v1/generate.py')
H = importlib.util.module_from_spec(SPEC)
SPEC.loader.exec_module(H)
MANIFEST = str((HERE / 'manifest.json').relative_to(ROOT))
BRIEF = ('Sean rejected sushi .1: wants a really gross heaving yelling male puking performance, '
         'not low growl plus bubbling. Use new male performance sources, modest pitch lowering, no layered growl.')


def main() -> None:
    """Retain original sources and register three new performed-vocal excerpts."""
    if (HERE / 'manifest.json').exists():
        raise FileExistsError('Preserve delivery')
    registry_path = ROOT / 'audio/sound-registry.json'
    registry = json.loads(registry_path.read_text())
    slot = next(r for r in registry['sounds'] if r['id'] == 'DD-S0215')
    next(a for a in slot['alternatives'] if a['id'] == 'DD-S0215.1')['review_status'] = (
        'Rejected: needs gross heaving yelling male puking; growl/bubble blend misses intent.')
    outputs = []
    for label, source_id, start, end, semitones in [
            ('C — Male retch, longer heave', 117605, 9.55, 10.97, -3),
            ('D — Male retch, deeper short heave', 117605, 6.90, 7.92, -6),
            ('E — Acted male heave / pained yell', 772689, 6.30, 7.40, -4)]:
        source = HERE / 'originals' / f'{source_id}-hq.mp3'
        speed = 2 ** (semitones / 12)
        filters = f'aresample=44100,asetrate={round(44100 * speed)},aresample=44100,highpass=f=55'
        raw = subprocess.run(['ffmpeg', '-v', 'error', '-ss', str(start), '-t', str(end - start),
                              '-i', str(source), '-af', filters, '-ac', '1', '-f', 'f32le', '-'],
                             check=True, capture_output=True).stdout
        values = list(array.array('f', raw))
        # Strip only quiet edges, preserving breaths and heave development inside the gesture.
        threshold = max(map(abs, values)) * .006
        active = [i for i, value in enumerate(values) if abs(value) > threshold]
        values = values[max(0, active[0] - 220):min(len(values), active[-1] + 1323)]
        for i in range(min(220, len(values))):
            values[i] *= i / 220
        for i in range(min(1323, len(values))):
            values[-i - 1] *= i / 1323
        suffix = max(int(a['id'].split('.')[-1]) for a in slot['alternatives']) + 1
        candidate = f'DD-S0215.{suffix}'
        evidence = H.write(ROOT / f'audio/alternatives/DD-S0215/{candidate}.wav', H.normalize(values, -8))
        slot['alternatives'].append({'id': candidate, 'path': evidence['path'], 'name': label,
                                     'source_manifest': MANIFEST, 'generation_prompt': BRIEF,
                                     'provenance': f'CC0 source {source_id}; actual male performance, edited preview.',
                                     'review_status': 'Awaiting Sean approval; no integration.'})
        outputs.append({'id': candidate, 'name': label, 'source_id': source_id, 'source_start': start,
                        'source_end': end, 'semitones': semitones, 'filters': filters, **evidence})
    sources = json.loads((HERE / 'originals/sources.json').read_text())
    for source in sources:
        path = HERE / 'originals' / f"{source['id']}-hq.mp3"
        source['sha256'] = hashlib.sha256(path.read_bytes()).hexdigest()
        source['path'] = str(path.relative_to(ROOT))
        source['format'] = 'Public HQ MP3 preview, not original lossless recording.'
        source['used'] = source['id'] != 647762
        if not source['used']:
            source['exclusion'] = 'Source-page comment raises possible commercial-library origin; not used.'
    (HERE / 'manifest.json').write_text(json.dumps({
        'date': '2026-12-02', 'brief': BRIEF, 'status': 'Audition only; no runtime changes',
        'sources': sources, 'outputs': outputs, 'recipe': str(Path(__file__).relative_to(ROOT)),
        'timing': 'Performance-first excerpts. Fit selected cue to volley timing after approval; never stack long retches.',
        'validation': 'PCM, headroom and non-silence checked; performance fit awaits subjective review.'
    }, indent=2) + '\n')
    registry_path.write_text(json.dumps(registry, indent=2) + '\n')
    print([(o['id'], o['duration_seconds']) for o in outputs])


if __name__ == '__main__':
    main()
