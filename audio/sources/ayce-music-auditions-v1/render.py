#!/usr/bin/env python3
"""Create comparable AYCE music auditions from retained CC0 composer releases."""

import hashlib
import json
import subprocess
import uuid
from pathlib import Path

ROOT = Path(__file__).resolve().parents[3]
HERE = Path(__file__).resolve().parent
MANIFEST = str((HERE / 'manifest.json').relative_to(ROOT))
BRIEF = ('AYCE is a giant insatiably hungry head eating and vomiting food/debris. Sean chose ravenous eating '
         'machine that has lost control. Explore industrial electronic, synth-rock hybrid and fast heavy metal; '
         'menacing momentum rather than comedy restaurant music. Audition existing composer tracks before integration.')
TRACKS = [
    ('System Overload', 'Alexander Ehlers / tricksntraps', 'system_overload_154bpm.ogg',
     't-t-free-cyberpunk-pack-2', 32, 'Industrial/electronic direction; source labeled 154 BPM.'),
    ('Glutton', 'Kistol', 'Glutton_0.ogg', 'glutton', 16,
     'Synth-rock/industrial hybrid direction, as tagged by its composer.'),
    ('Electric Stream', 'Alexander Ehlers / tricksntraps', 'electric_stream_180bpm.ogg',
     't-t-free-cyberpunk-pack-2', 16, 'Fast electronic direction; source labeled 180 BPM.'),
    ('Heavy Boss Battle 1', 'MintoDog', 'heavy_boss_battle_1_bpm200_0.ogg',
     'heavy-boss-battle-1', 12, 'Dark heavy-metal boss direction; source labeled 200 BPM and loopable.'),
    ('Boss Battle #9 — Metal', 'nene', 'boss_battle_9_metal_loop.wav',
     'boss-battle-9-metal', 0, 'Fast guitar/bass/drum/keyboard boss theme; separate opening and loop retained.'),
]


def main() -> None:
    """Register five previews without changing the game's music mapping."""
    if (HERE / 'manifest.json').exists():
        raise FileExistsError('Preserve delivered auditions')
    registry_path = ROOT / 'audio/sound-registry.json'
    registry = json.loads(registry_path.read_text())
    key = 'proposed-ayce/boss-music'
    if any(r['key'] == key for r in registry['sounds']):
        raise ValueError('Existing slot: append versioned candidates instead')
    identity = f"DD-S{max(int(r['id'][4:]) for r in registry['sounds']) + 1:04d}"
    row = {'id': identity, 'uuid': str(uuid.uuid4()), 'key': key, 'section': 'Level 2', 'group': 'AYCE boss music',
           'name': 'AYCE — ravenous feeding-machine boss music', 'paths': [], 'status': 'proposed',
           'source': MANIFEST, 'alternatives': []}
    outputs = []
    filters = 'loudnorm=I=-18:TP=-2.5:LRA=9,afade=t=in:d=0.05,afade=t=out:st=38.5:d=1.5'
    for index, (title, author, filename, slug, start, description) in enumerate(TRACKS, 1):
        source = HERE / 'originals' / filename
        candidate = f'{identity}.{index}'
        output = ROOT / f'audio/alternatives/{identity}/{candidate}.mp3'
        output.parent.mkdir(parents=True, exist_ok=True)
        command = ['ffmpeg', '-v', 'error', '-n', '-ss', str(start), '-t', '40', '-i', str(source),
                   '-af', filters, '-ar', '44100', '-ac', '2', '-c:a', 'libmp3lame', '-b:a', '256k', str(output)]
        subprocess.run(command, check=True)
        duration = float(subprocess.check_output([
            'ffprobe', '-v', 'error', '-show_entries', 'format=duration', '-of', 'default=nw=1:nk=1', str(source)]))
        evidence = {'id': candidate, 'title': title, 'author': author, 'description': description,
                    'path': str(output.relative_to(ROOT)), 'sha256': hashlib.sha256(output.read_bytes()).hexdigest(),
                    'source_path': str(source.relative_to(ROOT)),
                    'source_sha256': hashlib.sha256(source.read_bytes()).hexdigest(),
                    'source_url': 'https://opengameart.org/content/' + slug, 'license': 'CC0-1.0',
                    'license_evidence': str((HERE / 'originals' / (slug + '.html')).relative_to(ROOT)),
                    'original_duration_seconds': duration, 'excerpt_start_seconds': start,
                    'excerpt_duration_seconds': 40, 'filters': filters}
        outputs.append(evidence)
        row['alternatives'].append({'id': candidate, 'path': evidence['path'], 'name': f'{title} — {author}',
                                    'source_manifest': MANIFEST, 'generation_prompt': BRIEF,
                                    'provenance': f"{author}; CC0-1.0; {evidence['source_url']}",
                                    'review_status': 'Audition only; awaiting Sean selection.'})
    (HERE / 'manifest.json').write_text(json.dumps({
        'date': '2026-12-04', 'brief': BRIEF, 'status': 'Five listening candidates; no runtime integration',
        'tracks': outputs, 'recipe': str(Path(__file__).relative_to(ROOT)),
        'license_url': 'https://creativecommons.org/publicdomain/zero/1.0/',
        'processing_note': '40-second stereo previews, loudness target -18 LUFS, short edge fades; no pitch/tempo edits.',
        'selection_limit': 'Source genre descriptions guide shortlist. Subjective fit awaits Sean listening. '
                           'Preview fades are not game loops; verify loop and effects/music balance after selection.',
        'retained_unshortlisted': {'shortcuts.ogg': 'CC0 Zane Little source retained; bright/fun description '
                                                   'less aligned with agreed menace, not included in this shortlist.'},
    }, indent=2) + '\n')
    registry['sounds'].append(row)
    registry_path.write_text(json.dumps(registry, indent=2) + '\n')
    print([(t['id'], t['title']) for t in outputs])


if __name__ == '__main__':
    main()
