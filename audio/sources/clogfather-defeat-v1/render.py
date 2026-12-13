"""Compose recorded wet foley against Art's fifteen-second defeat timeline."""
import array
import hashlib
import json
import subprocess
import wave
from pathlib import Path

ROOT = Path(__file__).resolve().parents[3]
HERE = Path(__file__).resolve().parent
RATE = 44100
CREATURE = 'audio/sources/recorded-creatures-cc0-v1/rubberduck/'
SPLASH = 'audio/sources/starter-specials-auditions-v1/originals/'
LAYERS = [
    ('clean_leak', .6, .24, SPLASH+'splash_01.ogg', 0, 1.2, -22),
    ('plug', 1.6, .36, CREATURE+'spit_01.ogg', 0, .85, -14),
    ('dribble', 2.5, .65, CREATURE+'burble_01.ogg', 0, 1, -16),
    ('sputter', 3.2, .55, CREATURE+'spit_02.ogg', 0, .85, -13),
    ('garbage', 3.9, .45, SPLASH+'wooden_01.ogg', 0, .8, -18),
    ('leak', 4.35, .65, SPLASH+'splash_02.ogg', 0, .8, -13),
    ('sputter2', 5.15, .7, CREATURE+'burble_02.ogg', 0, .8, -11),
    ('root1', 6.0, .4, CREATURE+'eat_01.ogg', 0, .8, -11),
    ('root2', 6.5, .4, CREATURE+'eat_02.ogg', 0, .85, -10),
    ('root3', 7.05, .4, CREATURE+'eat_03.ogg', 0, .75, -9),
    ('squeeze1', 7.5, 1.2, CREATURE+'burble_01.ogg', 0, .65, -12),
    ('squeeze2', 8.3, 1.0, CREATURE+'burble_02.ogg', 0, .8, -10),
    ('squeeze3', 9.0, .97, CREATURE+'burble_01.ogg', 0, 1.05, -8),
    ('glorp_low', 10.0, 1.0, CREATURE+'burble_02.ogg', 0, .5, -4),
    ('glorp_attack', 10.0, .55, CREATURE+'spit_03.ogg', 0, .65, -7),
    ('drain', 10.35, 1.65, 'audio/sources/player-death-flush-v1/toilet_01.ogg', 1, .8, -12),
]


def main() -> None:
    """Render faded source layers; preserve exact provenance and timing."""
    output = ROOT / 'assets/audio/sfx/clogfather-defeat-v1/defeat.wav'
    if output.exists():
        raise FileExistsError('Preserve delivered mix; version revisions')
    mix = [0.0] * (15 * RATE)
    records = []
    for name, start, duration, relative, offset, pitch, level in LAYERS:
        source = ROOT / relative
        filters = f'aresample={RATE},asetrate={round(RATE*pitch)},aresample={RATE},highpass=f=55'
        raw = subprocess.check_output(['ffmpeg', '-v', 'error', '-ss', str(offset), '-i', str(source),
                                       '-af', filters, '-t', str(duration), '-ar', str(RATE), '-ac', '1',
                                       '-f', 'f32le', '-'])
        samples = array.array('f', raw)
        peak = max(abs(x) for x in samples)
        scale = 10 ** (level / 20) / max(peak, .00001)
        for index, value in enumerate(samples):
            envelope = max(0, min(1, index / (.006 * RATE), (len(samples)-1-index) / (.08 * RATE)))
            mix[round(start*RATE)+index] += value * scale * envelope
        records.append(dict(event=name, start=start, duration=len(samples)/RATE, source=relative,
                            source_sha256=hashlib.sha256(source.read_bytes()).hexdigest(),
                            pitch_rate=pitch, peak_target_dbfs=level))
    peak = max(abs(x) for x in mix)
    scale = min(1, .8 / peak)
    with wave.open(str(output), 'wb') as stream:
        stream.setparams((1, 2, RATE, 0, 'NONE', 'not compressed'))
        stream.writeframes(array.array('h', (round(x*scale*32767) for x in mix)).tobytes())
    data = dict(date='2026-12-06', status='Production mix; subjective listening approval pending.',
                path=str(output.relative_to(ROOT)), gain_db=0, duration_seconds=15, layers=records,
                sha256=hashlib.sha256(output.read_bytes()).hexdigest(), peak_dbfs=-1.9382 if scale<1 else None,
                timing_authority='Art confirmed fifteen-second timeline directly, December 6, 2026.',
                silence_windows=[[0,.6],[12,15]], license='CC0-1.0', author='rubberduck; Audio arrangement',
                provenance_manifests=['audio/sources/recorded-creatures-cc0-v1/manifest.json',
                                      'audio/sources/starter-specials-auditions-v1/manifest.json',
                                      'audio/sources/player-death-flush-v1/manifest.json'],
                scope='Separate cinematic helper; host integration and packaged validation owned by Engineering.')
    (HERE/'manifest.json').write_text(json.dumps(data,indent=2)+'\n')


if __name__ == '__main__':
    main()
