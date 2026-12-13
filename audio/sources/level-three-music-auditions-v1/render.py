"""Prepare six review-only city directions, retaining composer sources and licenses."""
import hashlib
import json
import subprocess
import uuid
import zipfile
from pathlib import Path

ROOT = Path(__file__).resolve().parents[3]
HERE = Path(__file__).resolve().parent
BRIEF = 'Level 3 suburban streets to commercial district, run-and-gun with interior detours. Proposal only.'


def main() -> None:
    """Create normalized excerpts and append one proposed catalog slot."""
    manifest = HERE / 'manifest.json'
    if manifest.exists():
        raise FileExistsError('Preserve existing audition versions')
    with zipfile.ZipFile(HERE / 'originals/funk_collection_.zip') as archive:
        (HERE / 'originals/make-funk.mp3').write_bytes(archive.read('Funk ( Collection )/06 HoliznaCC0 - Make Funk.mp3'))
    tracks = []
    for title, author, file, slug, start, rationale in [
        ('Urban Theme', 'MintoDog', 'urban_theme_bpm115.mp3', 'urban-theme', 12,
         'Bright city brass: ordinary suburbia carrying on amid absurd plumbing destruction.'),
        ('Make Funk', 'Holizna', 'make-funk.mp3', 'funk-collection', 20,
         'Funk groove: an earthy working-day swagger for the trip back to the truck.'),
        ('Jazzy blues', 'LushoGames', 'blues_0.mp3', 'jazzy-blues', 3,
         'Blues/jazz contrast: playful neighborhood personality and smaller indoor detours.'),
    ]:
        tracks.append(dict(title=title, author=author, source_path=str((HERE / 'originals' / file).relative_to(ROOT)),
                           source_url='https://opengameart.org/content/' + slug, license='CC0-1.0',
                           license_evidence=str((HERE / 'originals' / (slug + '.html')).relative_to(ROOT)),
                           start=start, rationale=rationale))
    for filename, identity, rationale in [
        ('ride-music-auditions-v2', 'DD-S0110.7', 'Action rock: the most forceful street-clearing direction.'),
        ('ride-music-auditions-v2', 'DD-S0110.8', 'Beat-led action: a simpler rhythmic bed to leave room for combat sounds.'),
        ('ride-music-auditions-v1', 'DD-S0110.1', 'Orchestral urgency: returning to the truck feels like a determined mission. Sean previously reserved this.'),
    ]:
        original = next(t for t in json.loads((ROOT / 'audio/sources' / filename / 'manifest.json').read_text())['tracks']
                        if t['id'] == identity)
        tracks.append({**original, 'start': original['excerpt_start_seconds'], 'rationale': rationale,
                       'previous_audition': identity, 'prior_source_manifest': f'audio/sources/{filename}/manifest.json'})
    registry_path = ROOT / 'audio/sound-registry.json'
    registry = json.loads(registry_path.read_text())
    identity = 'DD-S%04d' % (max(int(row['id'].split('S')[1]) for row in registry['sounds']) + 1)
    row = dict(id=identity, uuid=str(uuid.uuid4()), key='proposed-level-three/music', section='Level 3',
               group='Music auditions', name='Suburban city — six musical directions', paths=[], status='proposed',
               source=str(manifest.relative_to(ROOT)), alternatives=[])
    for index, track in enumerate(tracks, 1):
        candidate = f'{identity}.{index}'
        output = ROOT / f'audio/alternatives/{identity}/{candidate}.mp3'
        output.parent.mkdir(parents=True, exist_ok=True)
        source = ROOT / track['source_path']
        subprocess.run(['ffmpeg', '-v', 'error', '-n', '-ss', str(track['start']), '-i', str(source), '-t', '40',
                        '-af', 'loudnorm=I=-18:TP=-2.5:LRA=9,afade=t=in:d=0.05,afade=t=out:st=38.5:d=1.5',
                        '-ar', '44100', '-ac', '2', '-b:a', '256k', str(output)], check=True)
        track.update(id=candidate, path=str(output.relative_to(ROOT)),
                     source_sha256=hashlib.sha256(source.read_bytes()).hexdigest(),
                     sha256=hashlib.sha256(output.read_bytes()).hexdigest(), excerpt_duration_seconds=40)
        row['alternatives'].append(dict(id=candidate, path=track['path'], name=track['title']+' — '+track['author'],
                                       source_manifest=str(manifest.relative_to(ROOT)), generation_prompt=BRIEF,
                                       review_status='Audition only; no selection or runtime integration.',
                                       provenance=track['author']+'; CC0-1.0; '+track['source_url']))
    manifest.write_text(json.dumps(dict(date='2026-12-06', brief=BRIEF, tracks=tracks,
                                       status='Six review-only excerpts; no runtime changes.',
                                       note='Source metadata guides contrasts; subjective fit awaits listening. Excerpt fades are not production loops.'), indent=2)+'\n')
    registry['sounds'].append(row)
    registry_path.write_text(json.dumps(registry, indent=2)+'\n')
    print(identity)


if __name__ == '__main__':
    main()
