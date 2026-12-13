#!/usr/bin/env python3
"""Create contrasting choir AYCE music auditions from retained CC0 composer releases."""

import hashlib
import json
import subprocess
from pathlib import Path

ROOT = Path(__file__).resolve().parents[3]
HERE = Path(__file__).resolve().parent
MANIFEST = str((HERE / 'manifest.json').relative_to(ROOT))
BRIEF = ('Sean prefers DD-S0229.5 so far, but requests eerie gospel/choir music: haunting, weird and melodic, '
         'creating an odd contrast with AYCE speed and grotesque visuals. Explore choir, church organ and '
         'orchestral voices; these are choral/cathedral directions rather than traditional gospel performances. '
         'Preserve current favorite and all earlier auditions. No integration authorized by this exploration.')
TRACKS = [
    ('Eerie Choir', 'TheFrenchDodo', 'eeriechoir.ogg', 'retro-tunes', 20,
     'Eerie choir direction from the composer’s retro-with-modern-twist collection.'),
    ('Mysterious', 'nene', 'Mysterious.wav', 'mysterious', 18,
     'Creepy strings and choir; composer describes a mysterious carnival character.'),
    ('Cathedral', 'Umplix', 'cathedral.wav', 'cathedral-0', 8,
     'Calm emotional organ and choir; deliberately contrasting church atmosphere.'),
    ('Fantasy Choir 1', 'César da Rocha / cesisco', 'Fantasy Choir 1.wav',
     'fantasy-choir-3-orchestral-pieces', 5, 'Orchestral choir and strings; ceremonial fantasy direction.'),
]


def main() -> None:
    """Append four previews without changing the game's music mapping."""
    if (HERE / 'manifest.json').exists():
        raise FileExistsError('Preserve delivered auditions')
    registry_path = ROOT / 'audio/sound-registry.json'
    registry = json.loads(registry_path.read_text())
    key = 'proposed-ayce/boss-music'
    row = next(r for r in registry['sounds'] if r['key'] == key)
    identity = row['id']
    suffix = max(int(a['id'].split('.')[-1]) for a in row['alternatives']) + 1
    outputs = []
    filters = 'loudnorm=I=-18:TP=-2.5:LRA=9,afade=t=in:d=0.05,afade=t=out:st=38.5:d=1.5'
    for index, (title, author, filename, slug, start, description) in enumerate(TRACKS, suffix):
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
        'date': '2026-12-04', 'brief': BRIEF, 'status': 'Four choir contrast candidates; no runtime integration',
        'current_favorite': 'DD-S0229.5 remains Sean favorite; no final selection',
        'tracks': outputs, 'recipe': str(Path(__file__).relative_to(ROOT)),
        'license_url': 'https://creativecommons.org/publicdomain/zero/1.0/',
        'processing_note': '40-second stereo previews, loudness target -18 LUFS, short edge fades; no pitch/tempo edits.',
        'selection_limit': 'Source genre descriptions guide shortlist. Subjective fit awaits Sean listening. '
                           'Preview fades are not game loops; verify loop and effects/music balance after selection.',
    }, indent=2) + '\n')
    row['source'] = MANIFEST
    registry_path.write_text(json.dumps(registry, indent=2) + '\n')
    print([(t['id'], t['title']) for t in outputs])


if __name__ == '__main__':
    main()
