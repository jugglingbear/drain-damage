"""Build editable lettering proofs from independent pencil panels."""
import re
import sys
from io import BytesIO
from pathlib import Path

from PIL import Image, ImageOps
from reportlab.lib.colors import HexColor
from reportlab.lib.utils import ImageReader
from reportlab.pdfbase import pdfmetrics
from reportlab.pdfbase.ttfonts import TTFont
from reportlab.pdfgen.canvas import Canvas

ROOT = Path(__file__).resolve().parent
sys.path.insert(0, str(ROOT.parent / "thumbnails-v3"))
import build_pages
from build_pages import speech

BOXES = {
    7: [(10, 10, 980, 250), (10, 268, 980, 390), (10, 666, 486, 380),
        (504, 666, 486, 380), (10, 1054, 980, 486)],
    8: [(10, 10, 980, 350), (10, 368, 486, 275), (504, 368, 486, 275),
        (10, 651, 980, 420), (10, 1079, 486, 461), (504, 1079, 486, 461)],
}
# Local balloon centers, tops and widths reserve space in the pencil compositions.
BALLOONS = {
    (7, 1): [(735, 8, 440, 635, 140)],
    (7, 2): [(240, 0, 430, 660, 125), (270, 70, 460, 230, 180)],
    (7, 3): [(240, 6, 435, 350, 235)],
    (7, 4): [(125, 6, 210, 100, 220), (330, 55, 270, 380, 300), (170, 235, 260, 155, 290)],
    (7, 5): [(336, 8, 590, 100, 215)],
    (8, 1): [(220, 10, 380, 180, 150), (660, 10, 560, 510, 145)],
    (8, 4): [(260, 0, 440, 735, 90), (260, 65, 440, 280, 170), (750, 125, 400, 735, 230)],
    (8, 5): [(240, 10, 430, 400, 175)],
    (8, 6): [(150, 10, 250, 110, 235), (310, 90, 285, 340, 270)],
}


def revised_page_eight(canvas: Canvas, finished: bool) -> None:
    """Fit the monitor discovery and moved radio exchange into an eight-panel review."""
    boxes = [(10, 10, 980, 280), (10, 298, 486, 230), (504, 298, 486, 230),
             (10, 536, 980, 320), (10, 864, 350, 290), (368, 864, 622, 290),
             (10, 1162, 750, 378), (768, 1162, 222, 378)]
    placements = {
        1: [(210, 5, 340, 190, 100), (680, 5, 520, 345, 112)],
        4: [(700, 5, 430, 735, 140), (240, 70, 400, 280, 145),
            (740, 100, 430, 735, 170)],
        5: [(175, 5, 290, 280, 140)],
        6: [(150, 5, 250, 235, 150), (435, 5, 320, 390, 150)],
        7: [(310, 5, 560, 350, 150), (565, 75, 320, 440, 225)],
    }
    sections = re.split(r"## Panel \d+\n", (ROOT.parent / "page-08-script.md").read_text())[1:]
    canvas.scale(477 / 1000, 738 / 1550)
    canvas.setFillColor(HexColor("#f8efdf"))
    canvas.rect(0, 0, 1000, 1550, fill=1, stroke=0)
    for index, ((x, top, width, height), section) in enumerate(zip(boxes, sections, strict=True), 1):
        folder = "finished" if finished else "roughs"
        with Image.open(ROOT / folder / f"p8p{index}.png") as source:
            if index == 5:
                source = source.crop((source.width*.1, 0, source.width*.95, source.height))
            art = ImageOps.fit(source.convert("RGB"), (round(width*1.5), round(height*1.5)),
                               centering=(.5, {1: .5, 2: 1, 3: 1, 6: 0}.get(index, 0)))
            data = BytesIO()
            art.save(data, "JPEG", quality=95)
        canvas.drawImage(ImageReader(data), x, 1550-top-height, width, height)
        canvas.setStrokeColor(HexColor("#282521"))
        canvas.setLineWidth(2)
        canvas.rect(x, 1550-top-height, width, height)
        texts = [" ".join(t.split()) for t in re.findall("“(.*?)”", section, re.S)]
        if index == 8:
            canvas.setFont("Comic", 18)
            canvas.drawString(x+70, 1550-top-95, "Sigh…")
            continue
        if index == 7:
            with Image.open(ROOT / "finished/bj-radio-left.png") as source:
                portrait = source.convert("RGBA")
                portrait = portrait.crop(portrait.getchannel("A").getbbox())
                portrait_width = 180 * portrait.width / portrait.height
                data = BytesIO()
                portrait.save(data, "PNG")
            canvas.saveState()
            canvas.setFillAlpha(.65)
            canvas.drawImage(ImageReader(data), x+540, 1550-top-373, portrait_width, 180, mask="auto")
            canvas.restoreState()
        for number, (text, (cx, by, bw, tx, ty)) in enumerate(zip(texts, placements.get(index, []), strict=True)):
            options = dict(center=x+cx, top=top+by, width=bw,
                           target=[x+tx, top+ty], head_top=top+ty+8)
            if index == 7 and number == 1:
                options.pop("target")
                options.update(radio=True, radio_tip=[x+610, top+205], radio_tail_edge="bottom")
            speech(canvas, text, options, None)
        if index == 2:
            canvas.setFont("Display", 28)
            canvas.drawString(x+115, 1550-top-40, "SHHHHH")
        if index == 5:
            canvas.setFont("Courier-Bold", 10)
            canvas.setFillColor(HexColor("#a9e76c"))
            for label, baseline in (("LAST RECEIVED", 107), ("8:14 AM", 120),
                                    ("CURRENT TIME", 140), ("6:12 PM", 153)):
                canvas.drawString(x+90, 1550-top-baseline, label)
    canvas.showPage()


def build(finished: bool = False) -> None:
    """Render two draft pages with the approved text and room for review."""
    for name, file in (("Comic", "comicneue/ComicNeue-Bold.ttf"), ("Display", "bangers/Bangers-Regular.ttf")):
        pdfmetrics.registerFont(TTFont(name, str(ROOT.parent / "fonts" / file)))
    output = "lettered-finished-proof.pdf" if finished else "lettered-roughs.pdf"
    canvas = Canvas(str(ROOT / output), pagesize=(477, 738))
    for page, boxes in BOXES.items():
        if page == 8:
            revised_page_eight(canvas, finished)
            continue
        if finished and page == 7:
            boxes = [(10, 10, 980, 300), (10, 318, 980, 330),
                     (10, 656, 486, 370), (504, 656, 486, 370), (10, 1034, 980, 506)]
        sections = re.split(r"## Panel \d+\n", (ROOT.parent / f"page-0{page}-script.md").read_text())[1:]
        canvas.scale(477/1000, 738/1550)
        canvas.setFillColor(HexColor("#f8efdf"))
        canvas.rect(0, 0, 1000, 1550, fill=1, stroke=0)
        for index, ((x, top, width, height), section) in enumerate(zip(boxes, sections, strict=True), 1):
            with Image.open(ROOT / ("finished" if finished else "roughs") / f"p{page}p{index}.png") as art:
                key = (page, index)
                if finished and page == 7:
                    if index == 1:
                        art = art.crop((0, art.height*.14, art.width, art.height*.80))
                    if index == 2:
                        art = art.crop((0, art.height*.08, art.width, art.height))
                    crop = ImageOps.fit(art.convert("RGB"), (round(width*1.5), round(height*1.5)),
                                        centering=(.5, .4 if index == 1 else 0))
                    BALLOONS.update({
                        (7, 1): [(735, 5, 440, 635, 70)],
                        (7, 2): [(240, 0, 430, 660, 100), (270, 65, 460, 230, 160)],
                        (7, 3): [(245, 5, 455, 390, 150)],
                        (7, 4): [(120, 5, 220, 140, 80), (345, 40, 265, 370, 155),
                                 (105, 90, 180, 150, 140)],
                        (7, 5): [(190, 8, 340, 355, 150), (675, 8, 590, 265, 110)],
                    })
                elif key == (7, 5):
                    # Separate reaction and reply beats avoid crossed speaker tails.
                    close = art.crop((art.width*.30, art.height*.24, art.width*.48, art.height*.66))
                    close = ImageOps.fit(close.convert("RGB"), (450, round((height-120)*1.5)),
                                        centering=(.5, 0))
                    data = BytesIO()
                    close.save(data, "JPEG", quality=94)
                    canvas.setFillColor(HexColor("#f5ebdc"))
                    canvas.rect(x, 1550-top-height, 300, height, fill=1, stroke=0)
                    canvas.drawImage(ImageReader(data), x, 1550-top-height, 300, height-120)
                    canvas.setStrokeColor(HexColor("#282521"))
                    canvas.setLineWidth(2)
                    canvas.rect(x, 1550-top-height, 300, height)
                    question = " ".join(re.findall("“(.*?)”", section, re.S)[0].split())
                    speech(canvas, question, dict(center=x+150, top=top+8, width=255,
                                                 target=[x+165, top+140], head_top=top+150), None)
                    x += 308
                    width -= 308
                    art = art.crop((art.width*.12, 0, art.width, art.height))
                    if finished:
                        art = art.crop((0, art.height*.14, art.width, art.height*.84))
                    scaled = ImageOps.fit(art.convert("RGB"), (round(width*1.5), round((height-150)*1.5)),
                                          centering=(.5, 0))
                    crop = Image.new("RGB", (round(width*1.5), round(height*1.5)), "#f5ebdc")
                    crop.paste(scaled, (0, 225))
                elif key == (8, 4):
                    art = art.crop((0, round(art.height*.10), art.width, art.height))
                    scaled = ImageOps.fit(art.convert("RGB"), (round(width*1.5), round((height-120)*1.5)),
                                          centering=(.5, 0))
                    crop = Image.new("RGB", (round(width*1.5), round(height*1.5)), "#f5ebdc")
                    crop.paste(scaled, (0, 180))
                elif key in ((7, 1), (7, 2), (8, 1), (8, 4)):
                    cut = {(7, 1): .08, (7, 2): .02, (7, 5): 0, (8, 1): .08, (8, 4): .05}[key]
                    art = art.crop((0, round(art.height * cut), art.width, art.height))
                    crop = ImageOps.fit(art.convert("RGB"), (round(width*1.5), round(height*1.5)),
                                        centering=(.5, 0))
                else:
                    pad = 0 if key in ((8, 2), (8, 3)) else (230 if key == (7, 4) else 170)
                    art = art.crop((0, round(art.height * .23), art.width, art.height))
                    scaled = ImageOps.fit(art.convert("RGB"), (round(width*1.5), round((height-pad)*1.5)),
                                          centering=(.5, 0))
                    crop = Image.new("RGB", (round(width*1.5), round(height*1.5)), "#f5ebdc")
                    crop.paste(scaled, (0, round(pad*1.5)))
                data = BytesIO()
                crop.save(data, "JPEG", quality=94)
            canvas.drawImage(ImageReader(data), x, 1550-top-height, width, height)
            canvas.setStrokeColor(HexColor("#282521"))
            canvas.setLineWidth(2)
            canvas.rect(x, 1550-top-height, width, height)
            texts = [" ".join(s.split()) for s in re.findall("“(.*?)”", section, re.S)]
            if (page, index) == (7, 5):
                texts = [texts[0], " ".join(texts[1:])] if finished else [" ".join(texts[1:])]
            previous = None
            original_size, original_leading = build_pages.SIZE, build_pages.LEADING
            if finished and (page, index) == (7, 4):
                build_pages.SIZE, build_pages.LEADING = 17, 20
            if finished and (page, index) == (8, 1):
                BALLOONS[(8, 1)] = [(220, 10, 380, 210, 175), (660, 10, 560, 580, 165)]
            if finished and (page, index) == (7, 4):
                bounds = []
                for number, (text, placement) in enumerate(zip(texts, BALLOONS[(7, 4)], strict=True)):
                    cx, by, bw, tx, ty = placement
                    options = dict(center=x+cx, top=top+by, width=bw)
                    if number != 0:
                        options.update(target=[x+tx, top+ty], head_top=top+ty+8)
                    bounds.append(speech(canvas, text, options, None)["bounds"])
                # Join Tony's balloons directly; the intervening reply belongs to the manager.
                first, last = bounds[0], bounds[2]
                join_x = x + 115
                upper = 1550 - first[1] - first[3] + 3
                lower = 1550 - last[1] - 3
                canvas.setFillColor(HexColor("#fffdf7"))
                canvas.rect(join_x-5, lower, 10, upper-lower, fill=1, stroke=0)
                canvas.setStrokeColor(HexColor("#282521"))
                canvas.setLineWidth(1.7)
                canvas.line(join_x-5, lower, join_x-5, upper)
                canvas.line(join_x+5, lower, join_x+5, upper)
                build_pages.SIZE, build_pages.LEADING = original_size, original_leading
                continue
            for text, (cx, by, bw, tx, ty) in zip(texts, BALLOONS.get((page,index), []), strict=True):
                linked = (page,index) == (7,5) and text.startswith("Once")
                result = speech(canvas, text, dict(center=x+cx, top=top+by, width=bw,
                                          **({"edge": "right"} if ((page,index)==(7,2) and text.startswith("When")) or ((page,index)==(8,4) and text.startswith("Tony,")) else {}),
                                          **({"anchor": .9} if (page,index)==(7,5) and text.startswith("I thought") else {}),
                                          **({"link": True} if linked else {"target": [x+tx,top+ty], "head_top":top+ty+8})), previous)
                previous = result["bounds"]
            build_pages.SIZE, build_pages.LEADING = original_size, original_leading
            if (page,index)==(8,5):
                canvas.setFont("Courier-Bold", 12)
                canvas.setFillColor(HexColor("#ffffff"))
                canvas.drawString(x+155,1550-top-(235 if finished else 300),"LAST RECEIVED 8:14 AM")
                canvas.drawString(x+155,1550-top-(270 if finished else 330),"CURRENT TIME  6:12 PM")
            if (page,index)==(8,2):
                canvas.setFont("Display",32)
                canvas.drawString(x+25,1550-top-45,"SHHHHH")
        canvas.showPage()
    canvas.save()


if __name__ == "__main__":
    build(finished="--finished" in sys.argv)
