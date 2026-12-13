#!/usr/bin/env python3
"""Prepare the full selected Make Funk score with a crossfaded repeat."""

import array
import hashlib
import json
import math
import subprocess
from pathlib import Path

ROOT = Path(__file__).resolve().parents[3]
HERE = Path(__file__).resolve().parent
SOURCE = ROOT / 'audio/sources/level-three-music-auditions-v1/originals/make-funk.mp3'
OUTPUT = ROOT / 'assets/audio/music/residential-make-funk-v1.ogg'
RATE = 44100
CHANNELS = 2
OVERLAP_SECONDS = 2


def main() -> None:
    """Keep the full first play and crossfade its tail into the next cycle's opening."""
    if OUTPUT.exists() or (HERE / 'manifest.json').exists():
        raise FileExistsError('Preserve delivered versions')
    filters = 'loudnorm=I=-18:TP=-2.5:LRA=9'
    raw = subprocess.check_output(['ffmpeg', '-v', 'error', '-i', str(SOURCE), '-af', filters,
                                   '-ar', str(RATE), '-ac', str(CHANNELS), '-f', 'f32le', '-'])
    values = array.array('f', raw)
    original = values[:]
    overlap = OVERLAP_SECONDS * RATE
    frames = len(values) // CHANNELS
    for frame in range(overlap):
        blend = frame / (overlap - 1)
        # Equal-power fade preserves energy while changing phrases.
        tail_gain = math.cos(blend * math.pi / 2)
        head_gain = math.sin(blend * math.pi / 2)
        for channel in range(CHANNELS):
            tail = (frames - overlap + frame) * CHANNELS + channel
            head = frame * CHANNELS + channel
            values[tail] = original[tail] * tail_gain + original[head] * head_gain
    peak = max(map(abs, values))
    gain = min(1.0, 10 ** (-2.5 / 20) / peak)
    values = array.array('f', (v * gain for v in values))
    OUTPUT.parent.mkdir(parents=True, exist_ok=True)
    subprocess.run(['ffmpeg', '-v', 'error', '-n', '-f', 'f32le', '-ar', str(RATE), '-ac', str(CHANNELS),
                    '-i', '-', '-c:a', 'libvorbis', '-q:a', '7', str(OUTPUT)], input=values.tobytes(), check=True)
    manifest = {
        'date': '2026-12-08', 'status': 'Selected by Sean; Engineering integration in progress',
        'title': 'Make Funk', 'author': 'Holizna', 'selected_audition': 'DD-S0232.2',
        'path': str(OUTPUT.relative_to(ROOT)), 'gain_db': -6, 'loop': True,
        'loop_offset_seconds': 2.0, 'duration_seconds': frames / RATE, 'repeat_period_seconds': frames / RATE - 2,
        'source_path': str(SOURCE.relative_to(ROOT)),
        'source_sha256': hashlib.sha256(SOURCE.read_bytes()).hexdigest(),
        'sha256': hashlib.sha256(OUTPUT.read_bytes()).hexdigest(), 'license': 'CC0-1.0',
        'source_url': 'https://opengameart.org/content/funk-collection',
        'license_evidence': 'audio/sources/level-three-music-auditions-v1/originals/funk-collection.html',
        'processing': {'normalization': filters, 'overlap_seconds': 2, 'curve': 'equal power',
                       'headroom_gain': gain, 'tempo_and_pitch': 'unchanged'},
        'playback': 'Start on Residential entry; full first play, final2s blends into opening2s; repeat from2s. '
                    'One music voice; pause, music mute, death, victory, retry and menu handled by Engineering.',
        'validation_limit': 'Technical repeat continuity checked; '
                            'subjective phrase join and in-game mix need listening.',
        'recipe': str(Path(__file__).relative_to(ROOT)),
    }
    (HERE / 'manifest.json').write_text(json.dumps(manifest, indent=2) + '\n')
    print(manifest['path'], manifest['duration_seconds'])


if __name__ == '__main__':
    main()
