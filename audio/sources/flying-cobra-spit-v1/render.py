"""Render one short, wet Flying Cobra release from two recorded spit sounds."""

import array
import math
import subprocess
import sys
import wave
from pathlib import Path

ORIGINALS = Path(__file__).resolve().parents[1] / "recorded-creatures-cc0-v1/rubberduck"
RATE = 44100
FRAMES = round(0.18 * RATE)
PEAK_DB = -5
LAYERS = (
    ("spit_03.ogg", 0.014, 1.08, 0.0, 1.0),
    ("spit_01.ogg", 0.078, 0.94, 0.012, 0.64),
)


def render(destination: Path) -> None:
    """Place a small liquid follow-through behind the mouth pop and leave 80 ms before the next release."""
    mix = [0.0] * FRAMES
    for name, offset, speed, delay, gain in LAYERS:
        filters = (
            f"atrim=start={offset},aresample={RATE},asetrate={round(RATE * speed)},aresample={RATE},"
            "highpass=f=125,equalizer=f=1250:t=q:w=1:g=3,lowpass=f=4800"
        )
        raw = subprocess.check_output([
            "ffmpeg", "-v", "error", "-i", str(ORIGINALS / name), "-af", filters, "-ac", "1", "-f", "f32le", "-",
        ])
        start = round(delay * RATE)
        source = array.array("f", raw)[:FRAMES - start]
        scale = gain / max(map(abs, source))
        for i, x in enumerate(source):
            mix[start + i] += x * scale * min(1, i / (0.001 * RATE))
    for i in range(FRAMES):
        remaining = min(1, (FRAMES - 1 - i) / (0.065 * RATE))
        mix[i] = math.tanh(mix[i] * 1.65) * remaining ** 2
    scale = 32767 * 10 ** (PEAK_DB / 20) / max(map(abs, mix))
    samples = array.array("h", (round(x * scale) for x in mix))
    destination.parent.mkdir(exist_ok=True, parents=True)
    with destination.open("xb") as handle, wave.open(handle, "wb") as output:
        output.setparams((1, 2, RATE, 0, "NONE", "not compressed"))
        output.writeframes(samples.tobytes())


if __name__ == "__main__":
    render(Path(sys.argv[1]))
