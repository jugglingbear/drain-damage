"""Render the Flying Cobra flight loop, two warnings and their paired timing previews."""

import array
import math
import subprocess
import sys
import wave
from pathlib import Path

HERE = Path(__file__).resolve().parent
ORIGINALS = HERE / "originals"
SNAKES = HERE.parent / "residential-snake-auditions-v2/originals"
RATE = 44100
LOOP = 4 * RATE
CROSSFADE = round(0.23 * RATE)
WARNING = 0.90
DIVE = 0.55
RECOIL = 0.75
LEAD = 1.80
RELEASE = 0.14


def scaled(values: list[float], db: float) -> list[float]:
    """Set sample peak, preserving the attack envelope."""
    gain = 10 ** (db / 20) / max(map(abs, values))
    return [x * gain for x in values]


def read(path: Path, offset: float, ratio: float, length: int, band: str) -> list[float]:
    """Decode a pitched mono excerpt, leaving input files untouched."""
    filters = f"aresample={RATE},asetrate={round(RATE * ratio)},aresample={RATE},{band}"
    raw = subprocess.check_output([
        "ffmpeg", "-v", "error", "-ss", str(offset), "-i", str(path), "-t", str(length / RATE + 0.05),
        "-af", filters, "-ar", str(RATE), "-ac", "1", "-f", "f32le", "-",
    ])
    samples = array.array("f", raw)[:length]
    if len(samples) != length:
        raise ValueError(f"Short input from {path}")
    return scaled(list(samples), 0)


def rotor() -> list[float]:
    """Reinforce the recorded blade cadence and wrap through a crossfade inside the loop."""
    band = "highpass=f=65,lowpass=f=3100,equalizer=f=850:t=q:w=1:g=4"
    raw = read(ORIGINALS / "454051.mp3", 9.0, 1.0, LOOP + CROSSFADE, band)
    loop = raw[:LOOP]
    for i in range(CROSSFADE):
        angle = math.pi * 0.5 * i / (CROSSFADE - 1)
        loop[i] = raw[LOOP + i] * math.cos(angle) + raw[i] * math.sin(angle)
    # Lock the pulse to the 13 Hz modulation of this particular recording.
    step = math.tau * 13 / RATE
    phase = math.atan2(sum(x * x * math.sin(i * step) for i, x in enumerate(loop)),
                       sum(x * x * math.cos(i * step) for i, x in enumerate(loop)))
    for i in range(LOOP):
        loop[i] *= 0.36 + 0.64 * (0.5 + 0.5 * math.cos(step * i - phase)) ** 2
    # Move the seam to a quiet zero crossing without changing any samples.
    cut = min(range(1, RATE // 8), key=lambda i: abs(loop[i]) + abs(loop[i - 1]))
    return scaled(loop[cut:] + loop[:cut], -12)


def warning(second: bool) -> list[float]:
    """Blend low animal rasp with a brighter sustained hiss, peaking as the dive begins."""
    size = round((WARNING + RELEASE) * RATE)
    if second:
        low = read(ORIGINALS / "437957.mp3", 14.68, 0.64, size, "highpass=f=135,lowpass=f=4200")
        core = read(SNAKES / "540162.mp3", 1.01, 0.49, size, "highpass=f=310")
        edge = read(SNAKES / "706977.mp3", 4.27, 0.92, size, "highpass=f=2300")
    else:
        low = read(ORIGINALS / "437957.mp3", 2.64, 0.52, size, "highpass=f=95,lowpass=f=3600")
        core = read(SNAKES / "706977.mp3", 4.40, 0.36, size, "highpass=f=260")
        edge = read(SNAKES / "540162.mp3", 1.00, 0.81, size, "highpass=f=2400")
    out = []
    for i in range(size):
        t = i / RATE
        ramp = min(1, t / WARNING)
        tail = min(1, (size - i - 1) / (RATE * RELEASE))
        attack = min(1, t / 0.014)
        body = low[i] * (0.47 if second else 0.95) + core[i] * 0.92
        air = edge[i] * (0.72 if second else 0.36)
        out.append((body + air) * attack * (0.62 + 0.38 * ramp) * tail ** 1.4)
    return scaled([math.tanh(x * 1.55) for x in out], -5)


def preview(loop: list[float], hiss: list[float]) -> list[float]:
    """Play the paired cues through approach, brace, dive, recoil and a loop crossing."""
    size = round((LEAD + WARNING + DIVE + RECOIL + 0.65) * RATE)
    result = []
    for i in range(size):
        j = i - round(LEAD * RATE)
        voice = hiss[j] if 0 <= j < len(hiss) else 0.0
        dip = max(0, min(1, j / (0.045 * RATE), (len(hiss) - j) / (RELEASE * RATE)))
        motor = loop[i % LOOP] * 10 ** ((-3 - 4 * dip) / 20)
        fade = min(1, i / (0.09 * RATE), (size - 1 - i) / (0.19 * RATE))
        result.append(fade * (voice + motor))
    return result


def save(folder: Path, cue: str, mix: list[float]) -> None:
    """Write an audition without replacing a previous take."""
    path = folder / cue.split(".")[0] / f"{cue}.wav"
    path.parent.mkdir(parents=True, exist_ok=True)
    pcm = array.array("h", (round(x * 32767) for x in mix))
    with path.open("xb") as output, wave.open(output, "wb") as stream:
        stream.setparams((1, 2, RATE, 0, "NONE", "not compressed"))
        stream.writeframes(pcm.tobytes())


if __name__ == "__main__":
    destination = Path(sys.argv[1])
    blades = rotor()
    save(destination, "DD-S0254.1", blades)
    for take in (1, 2):
        voice = warning(take == 2)
        save(destination, f"DD-S0255.{take}", voice)
        save(destination, f"DD-S0256.{take}", preview(blades, voice))
