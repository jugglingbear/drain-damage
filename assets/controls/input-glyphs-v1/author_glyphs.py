"""Author original input glyph SVGs and a manifest for UI integration."""
from pathlib import Path
import json

ROOT = Path('assets/controls/input-glyphs-v1')
INK = '#14232c'
PAPER = '#f5ead0'
MINT = '#93dfc4'
GLYPHS: dict[str, dict[str, str]] = {}

def label(text: str, size: int = 37) -> str:
    return f'<text x="48" y="61" text-anchor="middle" font-family="sans-serif" font-weight="bold" font-size="{size}" fill="{PAPER}" stroke="none">{text}</text>'

def save(family: str, control: str, name: str, art: str, shell: str = 'circle') -> None:
    folder = ROOT / family
    folder.mkdir(parents=True, exist_ok=True)
    boundary = '<circle cx="48" cy="48" r="40"/>' if shell == 'circle' else '<rect x="8" y="13" width="80" height="70" rx="13"/>'
    svg = f'<svg xmlns="http://www.w3.org/2000/svg" width="96" height="96" viewBox="0 0 96 96"><g fill="{INK}" stroke="{PAPER}" stroke-width="5" stroke-linejoin="round" stroke-linecap="round">{boundary}<g fill="none">{art}</g></g></svg>\n'
    path = folder / (control + '.svg')
    path.write_text(svg)
    GLYPHS[f'{family}/{control}'] = {'path':str(path.with_suffix('.png')), 'source':str(path), 'display_name':name}

symbols = {
    'south': ('Cross', '<path d="M33 33L63 63M63 33L33 63"/>'),
    'east': ('Circle', '<circle cx="48" cy="48" r="20"/>'),
    'west': ('Square', '<rect x="29" y="29" width="38" height="38"/>'),
    'north': ('Triangle', '<path d="M48 26L71 66H25Z"/>'),
}
for key, (name, art) in symbols.items():
    save('playstation', key, name, art)
for key, name in [('south','A'),('east','B'),('west','X'),('north','Y')]:
    save('xbox', key, name, label(name,42))
positions = {'south':(48,68),'east':(68,48),'west':(28,48),'north':(48,28)}
for key, pos in positions.items():
    art = ''.join(f'<circle cx="{x}" cy="{y}" r="7" fill="{PAPER if (x,y)==pos else INK}" stroke-width="3"/>' for x,y in positions.values())
    save('neutral', key, key.title(), art)
for family in ['playstation','xbox','neutral']:
    for control, side in [('left-shoulder','L'),('right-shoulder','R'),('left-trigger','L'),('right-trigger','R')]:
        trigger = control.endswith('trigger')
        suffix = ('2' if trigger else '1') if family == 'playstation' else ('T' if trigger else 'B')
        name = side + suffix if family != 'neutral' else control.replace('-',' ').title()
        # Bumpers are wide and shallow; triggers have a tall lower taper.
        shape = '<path d="M22 25H74L68 73H28Z"/>' if trigger else '<rect x="19" y="29" width="58" height="38" rx="10"/>'
        art = shape + label(side if family == 'neutral' else side+suffix,29)
        save(family,control,name,art,'key')
    for control, side in [('left-stick','L'),('right-stick','R')]:
        save(family,control,side+' stick','<path d="M27 73H69M48 66V72"/><circle cx="48" cy="44" r="24"/>'+label(side,32))
    save(family,'dpad','D-pad','<path d="M39 22H57V39H74V57H57V74H39V57H22V39H39Z"/>','key')
    if family == 'neutral':
        for control, selected in [('start',61),('back',35)]:
            art=''.join(f'<rect x="{x-8}" y="34" width="16" height="28" rx="4" fill="{PAPER if x==selected else INK}"/>' for x in [35,61])
            save(family,control,'Center-right' if control=='start' else 'Center-left',art,'key')
    else:
        save(family,'start','Options' if family=='playstation' else 'Menu','<path d="M30 34H66M30 48H66M30 62H66"/>','key')
        art = '<path d="M48 31V57M32 33L37 41M64 33L59 41"/>' if family=='playstation' else '<rect x="25" y="27" width="31" height="29"/><rect x="40" y="41" width="31" height="29"/>'
        save(family,'back','Create' if family=='playstation' else 'View',art,'key')
for key in ['W','A','S','D','J','X','K','M','H','Q','Z','V']:
    save('keyboard',key.lower(),key,label(key,38),'key')
for key,name,art in [
    ('enter','Enter','<path d="M69 30V54H28M40 42L28 54L40 66"/>'),
    ('keypad-enter','Keypad Enter','<path d="M68 29V54H28M40 42L28 54L40 66"/><path d="M25 25H29M36 25H40" stroke-width="3"/>'),
    ('space','Space','<path d="M25 43V60H71V43"/>'),
    ('tab','Tab','<path d="M24 48H66M55 37L66 48L55 59M73 32V64"/>'),
    ('escape','Esc',label('Esc',29)),
    ('blank','Key',''),
]:
    save('keyboard',key,name,art,'key')
for key,points in [('up','M48 70V27M31 44L48 27L65 44'),('down','M48 26V69M31 52L48 69L65 52'),('left','M70 48H27M44 31L27 48L44 65'),('right','M26 48H69M52 31L69 48L52 65')]:
    save('keyboard',key,key.title()+' arrow',f'<path d="{points}"/>','key')
manifest = {
    'schema_version':1,'status':'Original artwork delivered; runtime integration and native prompt review pending',
    'source_canvas':[96,96],'png_canvas':[64,64],'display_size':[24,32],
    'usage':{'baseline':'Vertically center in text line; 6px gap before action text at 960x540.',
             'minimum':'Prefer32px for multi-letter controls and keyboard labels;24px only where readable. Scale with UI text.',
             'contrast':'Opaque dark key face and cream markings; transparent outer margin. Do not multiply tint or rely on color.',
             'binding':'Resolve current InputMap event, then family/control glyph; never assign action from artwork. Neutral positions are not Xbox letters.',
             'unknown_keys':'Use keyboard/blank with runtime key name or plain text; do not truncate names to fit.',
             'native_review':'Not launched. Preview is asset-level only.'},
    'verified_bindings':{'confirm':'Enter/keypad Enter/Space; south or Start','back':'Esc; east',
       'continue':'Enter/keypad Enter/Space; south','skip':'Tab; east',
       'source':'Game Mechanics confirmation December2,2026'},
    'references':[
       'https://controller.dl.playstation.net/controller/lang/gb/2100002.html',
       'https://partner.steamgames.com/doc/features/steam_controller/getting_started_for_devs',
       'https://learn.microsoft.com/en-us/xbox/accessibility/xbox-accessibility-guidelines/101',
       'https://learn.microsoft.com/en-us/xbox/accessibility/xbox-accessibility-guidelines/121'],
    'reference_notes':'Hardware layout checked against Sony; Steam origin lookup informed family separation; Xbox examples informed icon+verb spacing and scalable contrast. No third-party art copied.',
    'glyphs':GLYPHS,
}
(ROOT/'manifest.json').write_text(json.dumps(manifest,indent=2)+'\n')
print(len(GLYPHS),'glyph sources')
