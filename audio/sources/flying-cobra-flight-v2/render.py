"""Make a sustained Flying Cobra warning and a review mix using the existing flight loop."""

import array
import math
import subprocess
import sys
import wave
from pathlib import Path

ROOT = Path(__file__).resolve().parents[3]
SNAKE = ROOT / "audio/sources/residential-snake-auditions-v2/originals/706977.mp3"
ROTOR = ROOT / "audio/alternatives/DD-S0254/DD-S0254.1.wav"
RATE = 44100
OFFSET = 3.64
SPEED = 0.92
BRACE = 0.90
DIVE = 0.55
RELEASE = 0.30
LEAD = 1.80
PREVIEW = 4.65


def smooth(progress: float) -> float:
    """Ease an envelope between zero and one."""
    t = min(1.0, max(0.0, progress))
    return t * t * (3 - 2 * t)


def warning() -> list[float]:
    """Keep the unbroken, steady portion of the recording through the end of the dive."""
    count = round((BRACE + DIVE + RELEASE) * RATE)
    filters = (
        f"aresample={RATE},asetrate={round(RATE * SPEED)},aresample={RATE},"
        "highpass=f=900,equalizer=f=5700:t=q:w=1:g=1.5"
    )
    raw = subprocess.check_output([
        "ffmpeg", "-v", "error", "-i", str(SNAKE), "-af", f"atrim=start={OFFSET}:duration=1.8,{filters}",
        "-ac", "1", "-ar", str(RATE), "-f", "f32le", "-",
    ])
    values = array.array("f", raw)[:count]
    if len(values) != count:
        raise ValueError("Incomplete snake recording")
    out = []
    for i, value in enumerate(values):
        t = i / RATE
        fade = smooth(t / 0.045) * smooth((count - i - 1) / (RATE * RELEASE))
        out.append(value * fade * (0.82 + 0.18 * smooth(t / BRACE)))
    gain = 10 ** (-5 / 20) / max(map(abs, out))
    return [x * gain for x in out]


def paired(voice: list[float]) -> list[float]:
    """Pull down only the rotor, holding its level steady under the hiss."""
    with wave.open(str(ROTOR)) as stream:
        if stream.getparams()[:3] != (1, 2, RATE):
            raise ValueError("Unexpected loop format")
        loop = array.array("h", stream.readframes(stream.getnframes()))
    count = round(PREVIEW * RATE)
    mixed = []
    for i in range(count):
        j = i - round(LEAD * RATE)
        hiss = voice[j] if 0 <= j < len(voice) else 0.0
        duck = smooth(j / (0.045 * RATE)) * smooth((len(voice) - j) / (RELEASE * RATE))
        rotor = loop[i % len(loop)] / 32767 * 10 ** ((-3 - 9 * duck) / 20)
        fade = smooth(i / (0.09 * RATE)) * smooth((count - i - 1) / (0.19 * RATE))
        mixed.append((rotor + hiss) * fade)
    return mixed


def write_take(folder: Path, slot: str, values: list[float]) -> None:
    """Save one new audition without overwriting existing material."""
    path = folder / slot / f"{slot}.3.wav"
    path.parent.mkdir(parents=True, exist_ok=True)
    pcm = array.array("h", (round(x * 32767) for x in values))
    with path.open("xb") as output, wave.open(output, "wb") as stream:
        stream.setparams((1, 2, RATE, 0, "NONE", "not compressed"))
        stream.writeframes(pcm.tobytes())


if __name__ == "__main__":
    target = Path(sys.argv[1])
    solo = warning()
    write_take(target, "DD-S0255", solo)
    write_take(target, "DD-S0256", paired(solo))
