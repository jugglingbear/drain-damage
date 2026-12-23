"""Produce the Sewer Siege web inventory from the active First Call data without copying game catalogs."""

import json
from pathlib import Path

INPUTS = (
    'data/combat.json', 'data/creature-action-audio.json', 'data/starter-special-audio.json',
    'data/starter-cinematic-audio.json', 'assets/bestiary/sewer-flies/weapon-formations-v3.json',
)
ROSTER = {'toilet': 'runner', 'spider': 'flyer', 'sputtervalve': 'shooter',
          'devil-spider': None, 'sewer-fly-swarm': None}
MODELS = ('room', 'pressure-gun', 'plunger-gun', 'hydro-jetter', 'main-break', 'bolt', 'web',
          'sputtervalve', 'sputtervalve-ceiling', 'cuddlebug', 'gnatastrophe')
FILES = ('index.html', 'style.css', 'game.js', 'battle.js', 'opponents.js', 'sound.js', 'scene.js', 'preview.png',
         *(f'models/{name}.glb' for name in MODELS))


def inventory(root: Path) -> tuple[dict, dict[str, str]]:
    """Return the client rules and the exact public audio allowlist, including shared Widow cues."""
    combat, actions, specials, intro, swarm = [json.loads((root / name).read_text()) for name in INPUTS]
    balance = combat['opening_trial']['balance']
    sources = {}
    cues = {}

    def cue(name: str, path: str, gain: float, shared: str = '') -> None:
        if not path.startswith('assets/audio/sfx/') or '..' in Path(path).parts or not path.endswith('.wav'):
            raise ValueError(f'Unexpected sound path for {name}')
        if not shared:
            sources[name] = path
        cues[name] = [f'../hallowed-widow/audio/{shared}.wav' if shared else f'audio/{name}.wav', gain]

    roster = {}
    for key, role in ROSTER.items():
        monster = combat['monsters'][key]
        hp = balance['roles'][role]['spawn_hp'] if role else monster['health']['spawn_hp']
        roster[key] = {'name': monster['name'], 'hp': hp}
        clips = dict(actions['creatures'].get(key, {}))
        for kind in ('hit', 'death'):
            clips[kind] = monster['audio'][kind]['variants'][0]
        if key == 'toilet':
            clips['death'] = {'path': 'assets/audio/sfx/flushfiend-shatter-v1/porcelain-break.wav', 'gain_db': -3}
        for kind, clip in clips.items():
            cue(f'{key}-{kind}', clip['path'], clip['gain_db'], kind if key == 'spider' else '')

    weapons = {}
    for key, name in [('heavy-plunger-launcher', 'Plunger Gun'), ('pressure-gun', 'Pressure Gun')]:
        tuning = balance['weapons'][key]
        special = combat['weapons'][key]['special']
        hero = tuning['owner']
        weapons[hero] = dict(name=name, damage=tuning['damage'], interval=tuning['attack_interval_seconds'],
                             special=special['name'], duration=special['duration_seconds'],
                             charges=special['uses_per_hero_per_logical_level'], tick=special['tick_interval_seconds'],
                             power=special['damage_per_tick'], intro=intro['heroes'][hero], sound=specials['heroes'][hero])
    cue('sean', 'assets/audio/sfx/starter-weapons-v1/sean-suction-pop.wav', 0, 'fire')
    cue('tony', 'assets/audio/sfx/starter-weapons-v1/tony-water-gush.wav', -6)
    for name, clip in {**specials['cues'], **intro['cues']}.items():
        if name != 'sean-core':
            cue(name, clip['path'], clip['gain_db'])
    cue('buzz', 'assets/audio/sfx/gnatastrophe-recorded-v5/swarm-loop.wav', -8)
    formations = {name: entry['anchors'] for name, entry in swarm['formations'].items()}
    return dict(roster=roster, weapons=weapons, cues=cues, formations=formations), sources


def assemble(root: Path, destination: Path) -> None:
    """Emit only the live configuration and resolved sounds into the generated site."""
    rules, sources = inventory(root)
    (destination / 'audio').mkdir(exist_ok=True)
    for name, source in sources.items():
        data = (root / source).read_bytes()
        if data[:4] != b'RIFF' or data[8:12] != b'WAVE':
            raise ValueError(f'Invalid or unresolved game sound: {name}')
        (destination / 'audio' / f'{name}.wav').write_bytes(data)
    (destination / 'rules.json').write_text(json.dumps(rules, separators=(',', ':')) + '\n')
