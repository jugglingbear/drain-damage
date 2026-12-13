"""Assemble independent continuation roughs with editable approved dialogue."""

import json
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

HEIGHT = 1550
TAPE_SETUP_BOXES = [(10, 10, 340, 350), (358, 10, 632, 350), (10, 368, 980, 340),
                    (10, 716, 980, 310), (10, 1034, 980, 280), (10, 1322, 980, 218)]
# All positions are page-space; artwork fills each panel without manufactured lettering bands.
BOXES = {
    9: [(10, 10, 340, 400), (358, 10, 632, 400), (10, 418, 980, 380),
        (10, 806, 980, 350), (10, 1164, 980, 376)],
    10: [(10, 10, 980, 230), (10, 248, 980, 445), (10, 701, 980, 350),
         (10, 1059, 980, 481)],
    11: [(10, 10, 980, 480), (10, 498, 980, 480), (10, 986, 980, 260),
         (10, 1254, 980, 286)],
    12: [(10, 10, 980, 350), (10, 368, 980, 730), (10, 1106, 980, 434)],
}
# center, top, wrap width, tail x, tail y; panel-local coordinates.
BALLOONS = {
    (9, 1): [(170, 5, 285, 205, 115)],
    (9, 2): [(330, 8, 550, 0, 170)],
    (9, 3): [(700, 8, 420, 565, 185), (290, 70, 500, 200, 205)],
    (9, 4): [(490, 8, 860, 735, 140), (300, 82, 510, 235, 155)],
    (9, 5): [(650, 8, 550, 590, 110), (250, 195, 410, 85, 215)],
    (10, 1): [(650, 8, 450, 255, 70)],
    (10, 2): [(440, 8, 300, 300, 125), (145, 185, 240, 215, 115)],
    (10, 3): [(450, 10, 490, 285, 140)],
    (11, 1): [(700, 90, 490, 520, 235)],
    (11, 2): [(620, 8, 350, 405, 105), (710, 85, 450, 505, 205)],
    (11, 4): [(550, 8, 320, 260, 125)],
    (12, 3): [(250, 8, 400, 260, 130), (730, 70, 460, 485, 155)],
}


def build(finished: bool = False, tape_setup: bool = False) -> None:
    """Render four layout proofs and record every balloon for editorial review."""
    pdfmetrics.registerFont(TTFont("Comic", str(ROOT.parent / "fonts/comicneue/ComicNeue-Bold.ttf")))
    output = "lettered-finished-proof.pdf" if finished else "lettered-roughs.pdf"
    if tape_setup:
        output = "lettered-tape-setup-proof.pdf"
    canvas = Canvas(str(ROOT / output), pagesize=(477, 738))
    measured = []
    for page, boxes in BOXES.items():
        if tape_setup and page == 9:
            boxes = TAPE_SETUP_BOXES
        sections = re.split(r"## Panel \d+\n", (ROOT.parent / f"page-{page:02d}-script.md").read_text())[1:]
        if page == 9 and not tape_setup:
            sections = sections[:5]
        canvas.scale(477 / 1000, 738 / HEIGHT)
        canvas.setFillColor(HexColor("#f8efdf"))
        canvas.rect(0, 0, 1000, HEIGHT, fill=1, stroke=0)
        for index, ((x, top, panel_width, height), section) in enumerate(zip(boxes, sections, strict=True), 1):
            source_path = ROOT / ("finished" if finished else "roughs") / f"p{page}p{index}.png"
            if tape_setup and page == 9 and index in (5, 6):
                source_path = ROOT / "finished/tape-setup" / f"p9p{index}.png"
            with Image.open(source_path) as source:
                if (page, index) == (9, 1):
                    source = source.crop((0, source.height*.08, source.width*.43, source.height*.93))
                if tape_setup and (page, index) == (9, 5):
                    source = source.crop((0, 90, 1672, 568))
                elif tape_setup and (page, index) == (9, 6):
                    source = source.crop((0, 144, 2172, 627))
                elif page == 9 and index in (3, 5):
                    source = source.crop((0, 0, source.width, source.height*(.58 if index == 5 else .72)))
                center_y = {(10, 1): .15, (10, 4): .7, (11, 1): .3, (11, 2): .3}.get((page, index), 0)
                crop = ImageOps.fit(source.convert("RGB"), (round(panel_width*1.5), round(height*1.5)),
                                    centering=(.5, center_y))
                data = BytesIO()
                crop.save(data, "JPEG", quality=95)
            canvas.drawImage(ImageReader(data), x, HEIGHT - top - height, panel_width, height)
            if finished and (page, index) == (12, 2):
                canvas.drawImage(
                    str(ROOT / "finished/p12p2-snake-thought-overlay.png"),
                    x + 314, HEIGHT - top - 91 - 84, 145, 84, mask="auto",
                )
            canvas.setStrokeColor(HexColor("#282521"))
            canvas.setLineWidth(2)
            canvas.rect(x, HEIGHT - top - height, panel_width, height)
            texts = [" ".join(t.split()) for t in re.findall("“(.*?)”", section, re.S)]
            balloons = BALLOONS.get((page, index), [])
            if tape_setup and (page, index) == (9, 5):
                balloons = [(650, 0, 550, 590, 72), (330, 90, 330, 145, 135)]
            for number, (text, (cx, by, width, tx, ty)) in enumerate(
                    zip(texts, balloons, strict=True)):
                options = dict(center=x+cx, top=top+by, width=width,
                               target=[x+tx, top+ty], head_top=top+ty+8)
                if (page, index) in ((10, 1), (11, 4)):
                    options.update(edge="left")
                if (page, index, number) == (10, 2, 1):
                    options.update(edge="top")
                if (page, index, number) == (9, 3, 0):
                    options.update(anchor=.25)
                if (page, index, number) == (9, 5, 1):
                    options.update(edge="left")
                if tape_setup and (page, index, number) == (9, 5, 0):
                    # Leave a visible tail below the two-line balloon and above Tony's rendered hair.
                    options.update(padding=6)
                if tape_setup and (page, index, number) == (9, 5, 1):
                    # Sean requested a short side approach toward the manager, not an upward-pointing tail.
                    options.update(anchor=.45)
                result = build_pages.speech(canvas, text, options, None)
                measured.append(dict(page=page, panel=index, **result))
        canvas.showPage()
    canvas.save()
    (ROOT / "lettering-measured.json").write_text(json.dumps(measured, indent=2) + "\n")


if __name__ == "__main__":
    build(finished="--finished" in sys.argv, tape_setup="--tape-setup" in sys.argv)
