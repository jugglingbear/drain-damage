"""Assemble Page 13's editorial interruption with editable lettering."""

import argparse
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
SNOWFLAKE_SIZE = 56
BOXES = (
    (10, 10, 321, 280),
    (339, 10, 322, 280),
    (669, 10, 321, 280),
    (10, 298, 980, 390),
    (10, 696, 486, 340),
    (504, 696, 486, 340),
    (10, 1044, 486, 496),
    (504, 1044, 486, 496),
)


def build(finished: bool = False) -> None:
    """Build the satire rough with exact script text and a translucent editorial notice."""
    sections = re.split(r"## Panel \d+\n", (ROOT.parent / "page-13-script.md").read_text())[1:]
    pdfmetrics.registerFont(TTFont("Comic", str(ROOT.parent / "fonts/comicneue/ComicNeue-Bold.ttf")))
    edition = "color" if finished else "rough"
    output = ROOT / f"review/page-13-satire-{edition}.pdf"
    if finished:
        for panel in range(1, 9):
            if not (ROOT / f"finished/satire-v1/p13p{panel}.png").is_file():
                raise FileNotFoundError(f"Color panel {panel} has not been delivered.")
    canvas = Canvas(str(output), pagesize=(477, 738))
    canvas.setTitle(f"Drain Damage - Page 13 {edition} review")
    canvas.scale(477 / 1000, 738 / HEIGHT)
    canvas.setFillColor(HexColor("#f8efdf"))
    canvas.rect(0, 0, 1000, HEIGHT, fill=1, stroke=0)
    for index, (x, top, width, height) in enumerate(BOXES, 1):
        source_number = {1: 1, 2: 3, 3: 2}.get(index, index)
        source_path = (ROOT / f"roughs/idea-row-v1/p13p{source_number}.png" if index <= 3
                       else ROOT / f"roughs/satire-v1/p13p{index - 1}.png")
        if index == 4:
            source_path = ROOT / "roughs/idea-row-v1/interruption.png"
        elif index in (7, 8):
            source_path = ROOT / "roughs/idea-row-v1" / ("glow.png" if index == 7 else "reveal.png")
        if finished:
            source_path = ROOT / f"finished/satire-v1/p13p{index}.png"
        with Image.open(source_path) as source:
            crop = ImageOps.fit(source.convert("RGB"), (width * 2, height * 2), centering=(0.5, 0.5))
            data = BytesIO()
            crop.save(data, "JPEG", quality=95)
        canvas.drawImage(ImageReader(data), x, HEIGHT - top - height, width, height)
        canvas.setStrokeColor(HexColor("#282521"))
        canvas.setLineWidth(2)
        canvas.rect(x, HEIGHT - top - height, width, height)
        if index in (5, 6, 7):
            overlay = ROOT / "roughs/idea-row-v1/floor-props-overlay-trimmed.png"
            ox, oy, ow = (43, 307, 32) if index in (5, 6) else (20, 442, 36)
            with Image.open(overlay) as props:
                oh = ow * props.height / props.width
            canvas.drawImage(str(overlay), x + ox, HEIGHT - top - oy - oh, ow, oh, mask="auto")
        texts = [" ".join(text.split()) for text in re.findall("“(.*?)”", sections[index - 1], re.S)]
        if index == 3:
            # Separate prop icons express Sean's idea without covering his expression.
            canvas.drawImage(str(ROOT / "roughs/idea-row-v1/idea-overlay.png"),
                             x + 145, HEIGHT - top - 70, 170, 70, mask="auto")
        if index == 4:
            # Sean's body hides his work; translucent UI allows the continuing fight to remain visible.
            left, notice_top, notice_width, notice_height = x + 430, top + 45, 520, 295
            canvas.saveState()
            canvas.setFillColor(HexColor("#f2f5f4"))
            canvas.setFillAlpha(0.78)
            canvas.roundRect(left, HEIGHT - notice_top - notice_height, notice_width, notice_height, 12, fill=1)
            canvas.restoreState()
            canvas.drawImage(str(ROOT / "references/satire-v1/digital-avatar-snowflake.png"),
                             left + 4, HEIGHT - notice_top - 180, 85, 57, mask="auto")
            for dx, dy, cell in [(-8, -20, 0), (notice_width - 40, -8, 1),
                                 (notice_width - 40, notice_height - 35, 2)]:
                canvas.saveState()
                flake_x, flake_y = left + dx, HEIGHT - notice_top - dy - SNOWFLAKE_SIZE
                clip = canvas.beginPath()
                clip.rect(flake_x, flake_y, SNOWFLAKE_SIZE, SNOWFLAKE_SIZE)
                canvas.clipPath(clip, stroke=0)
                canvas.drawImage(str(ROOT / "references/satire-v1/snowflake-decoration.png"),
                                 flake_x - cell * SNOWFLAKE_SIZE, flake_y - SNOWFLAKE_SIZE,
                                 SNOWFLAKE_SIZE * 3, SNOWFLAKE_SIZE * 2, mask="auto")
                canvas.restoreState()
            lines = build_pages.wrap(texts[0], 405, "Courier")
            assert len(lines) * 24 <= notice_height - 40
            canvas.setFillColor(HexColor("#282521"))
            canvas.setFont("Courier", 20.5)
            for row, line in enumerate(lines):
                canvas.drawString(left + 95, HEIGHT - notice_top - 65 - row * 24, line)
        elif index in (5, 6):
            # Measured crown positions in the rendered 486x340 crops, not inferred from tail coordinates.
            positions = [(110, 10, 160, 120, 78, 94), (280, 5, 270, 220, 52, 68)] if index == 5 else [
                (110, 10, 160, 120, 78, 94)]
            for text, (cx, by, wrap_width, tx, ty, crown_top) in zip(texts, positions, strict=True):
                assert crown_top - ty >= 16
                build_pages.speech(canvas, text, {
                    "center": x + cx, "top": top + by, "width": wrap_width,
                    "target": [x + tx, top + ty], "head_top": top + crown_top,
                }, None)
            if index == 6:
                canvas.setFillColor(HexColor("#282521"))
                canvas.setFont("Comic", 20.5)
                canvas.drawString(x + 28, HEIGHT - top - 98, "*sigh*")
    canvas.showPage()
    canvas.save()


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--finished", action="store_true", help="Assemble all eight color-finished panels.")
    build(finished=parser.parse_args().finished)
