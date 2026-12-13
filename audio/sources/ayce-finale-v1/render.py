"""Render the provisional Last Supper mix from retained game audio sources."""
import array
import hashlib
import json
import math
import subprocess
import wave
from pathlib import Path

ROOT = Path(__file__).resolve().parents[3]
RATE = 44100
# Start, duration, source, source offset, gain: all times are cinematic seconds.
LAYERS = [
    (0.0, .55, 'ayce-combat-v1/hit.wav', 0, -3),
    (.8, 2.6, 'ayce-combat-v1/death.wav', 0, -6),
    (2.0, 1.3, 'bfp-discharge-v1/poop.wav', 0, -9),
    (3.65, .42, 'bfp-discharge-v1/fart.wav', 0, -5),
    (4.2, 1.5, 'ride-watery-collapse-v3/track-smash.wav', 0, -3),
    (4.2, .9, 'bfp-discharge-v1/poop.wav', 0, -5),
    (5.0, 1.0, 'ayce-combat-v1/suction.wav', .2, -12),
    (7.0, 2.2, 'ayce-combat-v1/suction.wav', 1, -5),
    (9.2, 2.4, 'shartplate-transform-v1/transformation.wav', 2, -5),
    (10.4, 1.2, 'bfp-discharge-v1/poop.wav', 0, -8),
    (11.6, .8, 'ayce-combat-v1/suction.wav', 2, -5),
    (13.9, 1.1, 'ayce-combat-v1/suction.wav', 3, -3),
]


def main() -> None:
    """Mix bounded, faded layers and retain source hashes for review."""
    mix = [0.0] * (15 * RATE)
    records = []
    for start, duration, relative, offset, gain in LAYERS:
        source = ROOT / 'assets/audio/sfx' / relative
        raw = subprocess.check_output([
            'ffmpeg', '-v', 'error', '-ss', str(offset), '-i', str(source),
            '-t', str(duration), '-ar', str(RATE), '-ac', '1', '-f', 'f32le', '-',
        ])
        samples = array.array('f', raw)
        scale = 10 ** (gain / 20)
        for index, sample in enumerate(samples):
            fade = min(1, index / (RATE * .008), (len(samples) - 1 - index) / (RATE * .08))
            destination = round(start * RATE) + index
            if destination < len(mix):
                mix[destination] += sample * scale * max(0, fade)
        records.append({'start': start, 'duration': len(samples) / RATE, 'source': str(source.relative_to(ROOT)),
                        'offset': offset, 'gain_db': gain, 'sha256': hashlib.sha256(source.read_bytes()).hexdigest()})
    # Smooth short reed-like chirp, provisional rubber-duck punctuation (original synthesis).
    phase = 0.0
    for index in range(round(.24 * RATE)):
        t = index / RATE
        frequency = 1050 - 450 * (t / .24) + 45 * math.sin(2 * math.pi * 24 * t)
        phase += 2 * math.pi * frequency / RATE
        envelope = math.sin(math.pi * t / .24) ** 1.5
        mix[round(8.65 * RATE) + index] += .14 * envelope * (math.sin(phase) + .3 * math.sin(3 * phase))
    records.append({'start': 8.65, 'duration': .24, 'source': 'Original smooth reed synthesis in render.py',
                    'status': 'Provisional duck squeak; not an approved stock recording.'})
    peak = max(abs(value) for value in mix)
    scale = min(1, .8 / peak)
    output = ROOT / 'assets/audio/sfx/ayce-finale-v1/last-supper-duck.wav'
    with wave.open(str(output), 'wb') as stream:
        stream.setparams((1, 2, RATE, 0, 'NONE', 'not compressed'))
        stream.writeframes(array.array('h', (round(value * scale * 32767) for value in mix)).tobytes())
    manifest = {'status': 'Production reuse mix; exact mix awaits Sean listening approval.',
                'duration_seconds': 15, 'path': str(output.relative_to(ROOT)), 'layers': records,
                'sha256': hashlib.sha256(output.read_bytes()).hexdigest(),
                'limitations': ['Provisional synthesized duck squeak; deliberate silence at eyeball glance and unsupported float.',
                                'Suction and crunch-related source mixes retain their provisional listening status.'],
                'provenance': 'Existing retained game sources; follow source manifests and audio registry for licenses.'}
    Path(__file__).with_name('manifest.json').write_text(json.dumps(manifest, indent=2) + '\n')


if __name__ == '__main__':
    main()
