"""Register generated construction props and VFX to the agreed runtime canvases."""
import hashlib
import json
from pathlib import Path

from PIL import Image

ROOT = Path(__file__).resolve().parents[3]
OUT = ROOT / 'assets/world/residential/works-v1'
DESIGN = ROOT / 'design/level-three/works-v1'


def source(name: str) -> Image.Image:
    """Read the preserved source alongside this registration script."""
    return Image.open(DESIGN / f'{name}-source.png').convert('RGBA')


def save(name: str, image: Image.Image) -> None:
    """Save one registered asset."""
    image.save(OUT / f'{name}.png')


car = source('car')
for name, box, size in [('car', (32, 125, 1225, 612), (352, 140)),
                        ('wreck', (32, 825, 1225, 1210), (352, 106))]:
    canvas = Image.new('RGBA', (376, 192))
    piece = car.crop(box).resize(size, Image.Resampling.LANCZOS)
    canvas.alpha_composite(piece, (12, 176 - size[1]))
    save(name, canvas)
for name in ('blast', 'fire'):
    atlas = source(name)
    strip = Image.new('RGBA', (3072, 448))
    for frame in range(6):
        x, y = (frame % 3) * 512, (frame // 3) * 512
        cell = atlas.crop((x + 16, y, x + 496, y + 440))
        cell = cell.resize((320, 336), Image.Resampling.LANCZOS)
        strip.alpha_composite(cell, (frame * 512 + 96, 80))
    save(name, strip)
scaffolds = source('scaffolds')
print('scaffold source', scaffolds.size)
for index, box in enumerate(((28, 0, 1060, 566), (1117, 0, 2145, 566)), 1):
    piece = scaffolds.crop(box)
    # Horizontal plank top source292 ->96; feet566 ->224; map rear rails separately.
    canvas = Image.new('RGBA', (512, 240))
    canvas.alpha_composite(piece.crop((0, 0, piece.width, 292)).resize((512, 96)), (0, 0))
    canvas.alpha_composite(piece.crop((0, 292, piece.width, 566)).resize((512, 128)), (0, 96))
    save(f'scaffold-{index}', canvas)
buckle = source('buckle')
canvas = Image.new('RGBA', (384, 128))
canvas.alpha_composite(buckle.crop((10, 225, 2160, 501)).resize((384, 40)), (0, 36))
save('buckle', canvas)
trench = source('trench')
print('trench source', trench.size)
canvas = Image.new('RGBA', (272, 224))
# Fit the two supported lips and the104logical-pixel cavity independently.
for left, right, target_x, width, top in [(15, 360, 0, 32, 162),
                                        (360, 1080, 32, 208, 225),
                                        (1080, 1440, 240, 32, 162)]:
    piece = trench.crop((left, top, right, 1055)).resize((width, 200), Image.Resampling.LANCZOS)
    canvas.alpha_composite(piece, (target_x, 24))
save('trench', canvas)
files = []
for path in sorted(OUT.glob('*.png')):
    im = Image.open(path)
    files.append({'path': str(path.relative_to(ROOT)), 'size': list(im.size),
                  'sha256': hashlib.sha256(path.read_bytes()).hexdigest()})
(DESIGN / 'files.json').write_text(json.dumps(files, indent=2) + '\n')
# Actual logical-size contact preview on a neutral checker-free dark background.
preview = Image.new('RGBA', (960, 720), '#303944')
positions = {'car': (20, 20), 'wreck': (240, 20), 'scaffold-1': (20, 145),
             'scaffold-2': (300, 145), 'buckle': (20, 295), 'trench': (270, 280)}
for name, position in positions.items():
    im = Image.open(OUT / f'{name}.png')
    preview.alpha_composite(im.resize((im.width // 2, im.height // 2)), position)
for name, y in [('blast', 420), ('fire', 560)]:
    im = Image.open(OUT / f'{name}.png')
    for frame in range(6):
        preview.alpha_composite(im.crop((frame * 512, 0, (frame + 1) * 512, 448)).resize((154, 134)),
                                (frame * 160, y))
preview.convert('RGB').save(DESIGN / 'contact.png')
print('Registered', len(files), 'assets')
