#!/usr/bin/env python3
"""Render six powered board-to-Shartplate assemblies with synchronized organic pressure."""

import array
import hashlib
import importlib.util
import json
import math
import subprocess
from pathlib import Path

ROOT = Path(__file__).resolve().parents[3]
HERE = Path(__file__).resolve().parent
MANIFEST = str((HERE / 'manifest.json').relative_to(ROOT))
SPEC = importlib.util.spec_from_file_location(
    'helpers', ROOT / 'audio/sources/starter-specials-auditions-v1/generate.py')
H = importlib.util.module_from_spec(SPEC)
SPEC.loader.exec_module(H)
BRIEF = ('A poop surfboard transforms around the same hero into Shartplate power armor in one continuous two-second '
         'powered assembly. Mechanical unfolding, telescoping servos, indexed gear movements and heavy locks lead; '
         'sticky compression and fart pressure belong to those movements. Shoulder gas starts at two seconds. '
         'Transformer, Iron Man and Siege Tank references describe force and mechanism, not copied franchise sounds. '
         'Six distinct treatments; audition only, no runtime mapping.')
BASE = str(HERE.relative_to(ROOT)) + '/originals/'
SOURCES = {
    'servo': (BASE + 'servo.wav', 'Joseph Sardin', 'https://bigsoundbank.com/servomotor-1-30-1-s2905.html',
              BASE + 'servo.html', 'Recorded Futaba S3003 motor; original WAV'),
    'drive': (BASE + 'designed-servo.mp3', 'pryanic / Anton Bushinskiy',
              'https://freesound.org/people/pryanic/sounds/776274/', BASE + 'designed-servo.html',
              'Designed Phase Plant servo library; public HQ MP3 preview, not original lossless WAV'),
}
for name in ['clank1', 'mechanical1', 'mechanical2', 'rattle1']:
    SOURCES[name] = (BASE + name + '.wav', 'BMacZero / Brian MacIntosh',
                     'https://opengameart.org/content/mechanical-sounds', BASE + 'mechanical.html',
                     'Original mechanical WAV')
for name in ['organic', 'burble_01', 'spit_02', 'breath']:
    if name == 'organic':
        SOURCES[name] = ('audio/sources/ride-fidget-fart-v1/original-gastric-distress.wav', 'LFA',
                         'https://opengameart.org/content/gastric-distress',
                         'audio/sources/ride-fidget-fart-v1/manifest.json', 'Recorded mouth/hand bodily foley')
    else:
        SOURCES[name] = (f'audio/sources/recorded-creatures-cc0-v1/rubberduck/{name}.ogg', 'rubberduck',
                         '', 'audio/sources/recorded-creatures-cc0-v1/manifest.json', 'Recorded creature foley')
SOURCES['heavy'] = (H.SOURCES['heavy'][0], 'Kenney', '', H.SOURCES['heavy'][1], 'Recorded impact library')
CACHE: dict[tuple, list[float]] = {}
PROCESSING: list[dict] = []


def gesture(source: str, offset: float, duration: float, pitch: float = 1.0,
            reverse: bool = False) -> list[float]:
    """Fit an entire source gesture to its motion window, preserving its speed-shaped pitch."""
    key = (source, offset, duration, pitch, reverse)
    if key in CACHE:
        return CACHE[key].copy()
    # The designed library is arranged as discrete 1.2-second gestures at odd-second starts.
    extract = 1.2 if source == 'drive' else .36 if source == 'servo' else min(1.1, duration * pitch)
    filters = (f'atrim=start={offset}:duration={extract},asetpts=PTS-STARTPTS,aresample=44100,'
               f'asetrate={round(44100 * pitch)},aresample=44100,highpass=f=55,lowpass=f=10000')
    if reverse:
        filters += ',areverse'
    raw = subprocess.run(['ffmpeg', '-v', 'error', '-i', str(ROOT / SOURCES[source][0]),
                          '-af', filters, '-ac', '1', '-f', 'f32le', '-'],
                         check=True, capture_output=True).stdout
    values = list(array.array('f', raw))
    peak = max(map(abs, values))
    if peak < 1e-6:
        raise ValueError(f'Silent gesture: {key}')
    active = [i for i, v in enumerate(values) if abs(v) > peak * .012]
    values = values[max(0, active[0] - 88):min(len(values), active[-1] + 220)]
    # Resample envelope and texture together; exact ratio is retained in the recipe evidence.
    size = round(duration * H.RATE)
    ratio = (len(values) - 1) / max(1, size - 1)
    fitted = []
    for i in range(size):
        position = i * ratio
        left = int(position)
        fraction = position - left
        value = values[left] * (1 - fraction) + values[min(left + 1, len(values) - 1)] * fraction
        envelope = min(1.0, i / 220, (size - i - 1) / 880)
        fitted.append(value / peak * envelope)
    PROCESSING.append({'source': source, 'filters': filters, 'fitted_seconds': duration,
                       'post_trim_resampling_ratio': ratio})
    CACHE[key] = fitted
    return fitted.copy()


def main() -> None:
    """Append six auditions to the existing slot, preserving the first round and all source files."""
    if (HERE / 'manifest.json').exists():
        raise FileExistsError('Preserve rendered auditions')
    # Each mechanical tuple: onset, duration, source, source offset, playback pitch, gain, reverse.
    recipes = [
        ('Geared combat deployment', [
            (0, .42, 'drive', 9, 1, .9, False), (.34, .46, 'drive', 17, 1, .95, False),
            (.77, .55, 'drive', 25, 1, 1, False), (1.30, .35, 'drive', 17, 1, .9, False),
            (1.57, .32, 'drive', 25, 1, 1, False)], .52, .7, .55),
        ('Precision servo shell', [
            (0, .72, 'servo', 0, .85, 1, False), (.52, .83, 'drive', 33, 1, .75, False),
            (1.24, .43, 'servo', 0, 1, .9, False), (1.56, .32, 'servo', 0, 1.2, .8, True)], .32, .42, .4),
        ('Hydraulic compactor', [
            (0, .75, 'drive', 5, 1, .9, False), (.58, .68, 'mechanical1', 0, .25, .9, True),
            (1.16, .69, 'drive', 9, 1, 1, False), (.12, 1.25, 'breath', 0, .8, .35, True)], .72, .85, .8),
        ('Siege gearbox', [
            *[(at, length, 'drive', offset, 1, .95, False) for at, length, offset in
              [(0, .29, 9), (.29, .3, 17), (.59, .29, 9), (.88, .38, 17),
               (1.27, .31, 9), (1.58, .28, 17)]]], .42, 1.0, .68),
        ('Pneumatic piston suit', [
            *[(at, .34, 'servo', 0, 1, .8, False) for at in [0, .38, .8, 1.24, 1.58]],
            *[(at, .22, 'breath', 0, 1.2, .6, True) for at in [.5, .55, .97, 1.42, 1.7]]], .7, .58, 1),
        ('Heavy folding war machine', [
            (0, .92, 'drive', 9, 1, 1, False), (.48, .78, 'drive', 25, 1, .7, True),
            (.93, .86, 'drive', 17, 1, 1, False), (1.38, .48, 'mechanical2', 0, .55, .85, False),
            (1.53, .35, 'servo', 0, .6, .75, False)], .25, .9, .9),
    ]
    registry_path = ROOT / 'audio/sound-registry.json'
    registry = json.loads(registry_path.read_text())
    row = next(r for r in registry['sounds'] if r['key'] == 'proposed-shartplate/transformation')
    suffix = max(int(a['id'].split('.')[-1]) for a in row['alternatives']) + 1
    outputs = []
    for index, (name, mechanics, wet_gain, lock_gain, exhaust_gain) in enumerate(recipes):
        layers = []
        record = []

        def add(at: float, duration: float, source: str, offset: float, pitch: float,
                gain: float, reverse: bool = False) -> None:
            """Place and document a synchronous motion layer."""
            layers.append((at, gesture(source, offset, duration, pitch, reverse), gain))
            record.append([at, duration, source, offset, pitch, gain, reverse])

        for layer in mechanics:
            add(*layer)
        # Compression lands at the end of each motor movement, rather than unrelated wet impacts.
        for i, (at, duration, source, offset, pitch, gain, reverse) in enumerate(mechanics[:5]):
            end = min(1.85, at + duration)
            add(max(0, end - .16), .18, 'organic', 2.08 if i % 2 else 16.09, 1,
                wet_gain * .62)
            add(max(0, end - .06), .13, 'mechanical2', 0, 1, lock_gain * .35)
        add(0, .25, 'burble_01', .12, .8, wet_gain * .55, True)
        add(.78, .38, 'mechanical1', 0, .8, lock_gain * .42)
        add(1.43, .22, 'clank1', 0, .8, lock_gain * .5)
        add(1.64, .2, 'clank1', 0, .8, lock_gain * .58)
        add(1.86, .3, 'heavy', 0, .65, 1)
        add(1.85, .22, 'organic', 2.08, .8, wet_gain)
        # Gas begins at reveal, after the single unified suit-and-pod assembly.
        add(2.0, .23, 'organic', 16.09, 1, exhaust_gain)
        add(2.12, .25, 'organic', 2.08, .9, exhaust_gain * .8)
        values = H.mix(2.4, layers)
        # Gentle broadband compression keeps motor travel audible beneath locking transients.
        raw = array.array('f', H.normalize(values, -3)).tobytes()
        compressed = subprocess.run(['ffmpeg', '-v', 'error', '-f', 'f32le', '-ar', '44100', '-ac', '1',
                                     '-i', '-', '-af',
                                     'acompressor=threshold=0.12:ratio=3:attack=8:release=70,'
                                     'afade=t=out:st=2.32:d=0.08', '-f', 'f32le', '-'],
                                    input=raw, capture_output=True, check=True).stdout
        result = H.normalize(list(array.array('f', compressed)), -5)
        candidate = f"{row['id']}.{suffix + index}"
        evidence = H.write(ROOT / f"audio/alternatives/{row['id']}/{candidate}.wav", result)
        row['alternatives'].append({'id': candidate, 'path': evidence['path'], 'name': name,
                                    'source_manifest': MANIFEST, 'generation_prompt': BRIEF,
                                    'review_status': 'Revised audition; awaiting Sean selection',
                                    'provenance': 'CC0 recorded mechanisms, designed servo library and bodily foley.'})
        outputs.append({'id': candidate, 'name': name, 'layers': record, **evidence})
    sources = {name: {'path': data[0], 'author': data[1], 'url': data[2], 'license_evidence': data[3],
                       'description': data[4], 'license': 'CC0-1.0',
                       'sha256': hashlib.sha256((ROOT / data[0]).read_bytes()).hexdigest()}
               for name, data in SOURCES.items()}
    (HERE / 'manifest.json').write_text(json.dumps({
        'date': '2026-12-04', 'brief': BRIEF, 'status': 'Auditions only; no runtime integration',
        'consultation': {'art': 'consulted',
                         'storyboarding': 'consulted',
                         'authority': 'scripts/ride_boss_entrance.gd; scripts/ride_shoulder_jets.gd',
                         'direction': 'Single continuous two-second organic board-to-armor-and-shoulder-pods morph; '
                                      'powered mechanisms lead; wet compression follows each movement; '
                                      'gas at reveal.',
                         'limits': 'Intermediate accents are design proposals, not literal animation events. '
                                   'Open face remains visible; no gunshot, flame, boot rocket or second transformation.'},
        'timing': {'morph_seconds': 2.0, 'ignition_start': 2.0, 'preview_seconds': 2.4,
                   'integration_note': 'After selection, separate short gas tail if runtime already plays ignition.'},
        'sources': sources, 'processing': PROCESSING, 'outputs': outputs,
        'recipe': str(Path(__file__).relative_to(ROOT)),
        'layer_fields': ['onset', 'duration', 'source', 'original_offset', 'pitch_before_fit', 'gain', 'reverse'],
    }, indent=2) + '\n')
    row['source'] = MANIFEST
    row['name'] = 'Shartplate — powered board-to-suit transformation'
    registry_path.write_text(json.dumps(registry, indent=2) + '\n')
    print([(o['id'], o['name']) for o in outputs])


if __name__ == '__main__':
    main()
