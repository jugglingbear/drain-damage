from pathlib import Path
import json
import re
from PIL import Image, ImageDraw, ImageFont
root=Path('assets/controls/input-glyphs-v1')
for svg in root.glob('*/*.svg'):
 text=re.search(r'<text .*?font-size="(\d+)".*?>(.*?)</text>',svg.read_text())
 if text:
  im=Image.open(svg.with_suffix('.png')).convert('RGBA').resize((384,384),Image.Resampling.LANCZOS)
  d=ImageDraw.Draw(im)
  font=ImageFont.truetype('/System/Library/Fonts/Supplemental/Arial Bold.ttf',int(text[1])*4)
  d.text((192,244),text[2],font=font,fill='#f5ead0',anchor='ms')
  im.resize((64,64),Image.Resampling.LANCZOS).save(svg.with_suffix('.png'))
m=json.loads((root/'manifest.json').read_text())
m['usage']['svg_text']='Editable SVG source includes font text. Runtime must use supplied PNGs: Godot SVG import omits text nodes.'
(root/'manifest.json').write_text(json.dumps(m,indent=2)+'\n')
font=ImageFont.truetype('/System/Library/Fonts/Supplemental/Arial.ttf',14)
sheet=Image.new('RGB',(1120,640),'#0b1926');d=ImageDraw.Draw(sheet)
for row,family in enumerate(['playstation','xbox','neutral','keyboard']):
 d.text((16,row*150+10),family.upper()+'  |  32px and 24px',font=font,fill='#93dfc4')
 files=list((root/family).glob('*.png'))
 for i,file in enumerate(files):
  x=18+(i%14)*78;y=row*150+40+(i//14)*70
  im=Image.open(file)
  for size,dx in [(32,0),(24,38)]:sheet.paste(im.resize((size,size),Image.Resampling.LANCZOS),(x+dx,y),im.resize((size,size),Image.Resampling.LANCZOS))
  d.text((x,y+35),file.stem[:13],font=ImageFont.truetype('/System/Library/Fonts/Supplemental/Arial.ttf',10),fill='#f5ead0')
sheet.save(root/'glyph-preview.png')
