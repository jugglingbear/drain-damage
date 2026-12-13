"""Render a seven-second electrical car rupture with debris and a burning tail."""

import array
import hashlib
import json
import math
import random
import subprocess
import wave
from pathlib import Path

ROOT = Path(__file__).resolve().parents[3]
RATE = 44100
DURATION = 7.0
SEED = 326
BASE = 'audio/sources/ride-human-fall-and-smash-v1/sfx_breaking_and_falling/'
LAYERS = [
    ('audio/sources/sputtervalve-v1/impactMetal_heavy_002.ogg', 0.0, 0.65, 0.7),
    (BASE + 'bfh1_glass_breaking_01.ogg', 0.045, 0.9, 0.25),
    (BASE + 'bfh1_metal_falling_01.ogg', 0.17, 0.8, 0.32),
]


def main() -> None:
    """Preserve recorded originals and create a deterministic layered one-shot."""
    output = ROOT / 'assets/audio/sfx/city-car-v1/blast.wav'
    if output.exists():
        raise FileExistsError('Frozen asset exists; use a new version instead.')
    rng = random.Random(SEED)
    mix = [0.0] * round(RATE * DURATION)
    low = 0.0
    mid = 0.0
    previous = 0.0
    arcs = [(0.04, .17), (.37, .14), (.74, .22), (1.22, .16), (1.79, .25), (2.53, .20), (3.17, .13)]
    for i in range(len(mix)):
        t = i / RATE
        noise = rng.uniform(-1, 1)
        low += .018 * (noise - low)
        mid += .21 * (noise - mid)
        high = noise - previous
        previous = noise
        # Broad-band pressure and descending resonant body, without square-wave oscillators.
        blast = 3.5 * low * math.exp(-t / .49) + .6 * mid * math.exp(-t / .16)
        body = .25 * math.sin(2 * math.pi * (43 * t + 3 * (1 - math.exp(-t * 15)))) * math.exp(-t / .32)
        fire_env = min(1, t / .15) * max(0, 1 - t / DURATION) ** 1.15
        fire = .22 * mid * fire_env * (1 + .3 * math.sin(t * 19) * math.sin(t * 7.3))
        arc = 0.0
        for start, length in arcs:
            age = t - start
            if 0 <= age < length:
                gate = (.5 + .5 * math.sin(2 * math.pi * 93 * age)) ** 3
                arc += .24 * high * gate * math.sin(math.pi * age / length) ** .4
        mix[i] = blast + body + fire + arc
    # Sparse, irregular crackles become less frequent and quieter as the fire expires.
    for _ in range(95):
        start = rng.uniform(.13, 6.8)
        length = rng.uniform(.003, .024)
        level = rng.uniform(.035, .15) * (1 - start / DURATION)
        for j in range(round(length * RATE)):
            index = round(start * RATE) + j
            if index < len(mix):
                mix[index] += level * rng.uniform(-1, 1) * math.exp(-j / (RATE * length / 4))
    sources = []
    for path, start, pitch, level in LAYERS:
        source = ROOT / path
        filters = f'aresample={RATE},asetrate={round(RATE * pitch)},aresample={RATE},highpass=f=45'
        raw = subprocess.check_output(['ffmpeg', '-v', 'error', '-i', str(source), '-af', filters,
                                       '-ac', '1', '-ar', str(RATE), '-f', 'f32le', '-'])
        values = array.array('f', raw)
        peak = max(map(abs, values))
        onset = next(i for i, value in enumerate(values) if abs(value) > peak * .025)
        values = values[max(0, onset - 22):]
        for j, value in enumerate(values):
            index = round(start * RATE) + j
            if index >= len(mix):
                break
            mix[index] += value / peak * level * min(1, j / 44, (len(values) - 1 - j) / 2205)
        sources.append(dict(path=path,sha256=hashlib.sha256(source.read_bytes()).hexdigest(),
                            start_seconds=start,rate_ratio=pitch,relative_peak=level))
    for i in range(len(mix)):
        mix[i] *= min(1, i / 22, (len(mix) - 1 - i) / (RATE * .45))
    scale = 10 ** (-3 / 20) / max(map(abs, mix))
    pcm = array.array('h', (round(value * scale * 32767) for value in mix))
    with wave.open(str(output), 'wb') as stream:
        stream.setparams((1, 2, RATE, 0, 'NONE', 'not compressed'))
        stream.writeframes(pcm.tobytes())
    manifest = dict(
        status='Frozen for authorized integration; subjective listening and packaged mix pending',
        path=str(output.relative_to(ROOT)), duration_seconds=DURATION, gain_db=-3, loop=False,
        description='Immediate pressure blast and metal/glass rupture, irregular arcs, diminishing fire and crackles.',
        sources=sources, original_synthesis=dict(seed=SEED, layers=['pressure', 'electrical arcs', 'fire', 'crackles']),
        provenance=['audio/sources/sputtervalve-v1/manifest.json',
                    'audio/sources/ride-human-fall-and-smash-v1/manifest.json'],
        source_license='CC0-1.0', sha256=hashlib.sha256(output.read_bytes()).hexdigest(),
        validation=dict(frames=len(pcm), peak_pcm=max(map(abs, pcm)), first_sample=pcm[0], last_sample=pcm[-1]),
    )
    Path(__file__).with_name('manifest.json').write_text(json.dumps(manifest, indent=2) + '\n')


if __name__ == '__main__':
    main()
