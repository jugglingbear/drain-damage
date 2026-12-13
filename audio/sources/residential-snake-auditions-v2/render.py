"""Render the Flying Cobra reactions and Rainsnake approach auditions into a fresh directory."""

import array
import math
import subprocess
import sys
import wave
from pathlib import Path

HERE = Path(__file__).resolve().parent
RATE = 44100
AIR = HERE / "originals/706977.mp3"
BITE = HERE / "originals/540162.mp3"
BODY = HERE.parent / "residential-air-auditions-v1/originals/soft-impact.ogg"
IMPACT = 0.30 / 0.67
CONTACT = 0.48


def sample(path: Path, offset: float, speed: float, duration: float, highpass: int) -> list[float]:
    """Decode an active stretch at a given playback speed and normalize its peak."""
    filters = f"aresample={RATE},asetrate={round(RATE * speed)},aresample={RATE},highpass=f={highpass}"
    raw = subprocess.check_output([
        "ffmpeg", "-v", "error", "-ss", str(offset), "-i", str(path), "-af", filters,
        "-ar", str(RATE), "-ac", "1", "-f", "f32le", "-",
    ])
    values = array.array("f", raw)[:round(duration * RATE)]
    if len(values) != round(duration * RATE):
        raise ValueError(f"Short source at {offset}s in {path}")
    peak = max(map(abs, values))
    return [value / peak for value in values]


def cobra(lethal: bool) -> list[float]:
    """Modulate low air rushes to suggest a spinning tail losing lift."""
    duration = 0.65 if lethal else 0.145
    hiss = sample(BITE, 1.01, 0.76 if lethal else 1.09, duration, 600)
    air = sample(AIR, 4.18, 0.145, duration, 170)
    impact = sample(BODY, 0, 0.83 if lethal else 1.35, 0.16 if lethal else 0.08, 55)
    phase = 0.0
    mix = []
    for i, voice in enumerate(hiss):
        t = i / RATE
        phase += (max(4, 24 - 45 * t) if lethal else 27) / RATE
        pulse = (0.5 + 0.5 * math.cos(math.tau * phase)) ** 3
        spin = air[i] * pulse * min(1, max(0, (CONTACT - t) / 0.075))
        voice *= math.exp(-t / (0.36 if lethal else 0.085))
        j = i - round((CONTACT if lethal else 0) * RATE)
        body = impact[j] * min(1, (len(impact) - j - 1) / (0.03 * RATE)) if 0 <= j < len(impact) else 0.0
        mix.append(voice + (0.82 if lethal else 0.52) * spin + (0.90 if lethal else 0.62) * body)
    return mix


def rain(offset: float, speed: float, lead: float) -> list[float]:
    """Bring the snake forward and leave a clean edge for the separate glass thud."""
    hiss = sample(AIR, offset, speed, IMPACT + lead, 500)
    return [x * (0.24 + 0.76 * (i / len(hiss)) ** 1.35) for i, x in enumerate(hiss)]


def save(folder: Path, cue: str, mix: list[float], attack: float, release: float, peak_db: float) -> None:
    """Write a mono PCM audition, preserving all earlier takes."""
    path = folder / cue.split(".")[0] / f"{cue}.wav"
    path.parent.mkdir(parents=True, exist_ok=True)
    values = [x * min(1, i / (RATE * attack), (len(mix) - 1 - i) / (RATE * release)) for i, x in enumerate(mix)]
    gain = 32767 * 10 ** (peak_db / 20) / max(map(abs, values))
    pcm = array.array("h", (round(x * gain) for x in values))
    with path.open("xb") as output, wave.open(output, "wb") as stream:
        stream.setparams((1, 2, RATE, 0, "NONE", "not compressed"))
        stream.writeframes(pcm.tobytes())


if __name__ == "__main__":
    destination = Path(sys.argv[1])
    save(destination, "DD-S0252.1", cobra(False), 0.001, 0.045, -9)
    save(destination, "DD-S0253.1", cobra(True), 0.003, 0.055, -6)
    save(destination, "DD-S0247.4", rain(4.43, 1.0, 0), 0.012, 0.025, -6)
    save(destination, "DD-S0247.5", rain(3.05, 0.69, 0), 0.008, 0.03, -6)
    save(destination, "DD-S0247.6", rain(4.91, 0.94, 0.55), 0.07, 0.023, -6)
