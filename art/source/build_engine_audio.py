"""Generate original, seamless single-cylinder two-stroke loops. Python stdlib only."""
from math import cos, exp, pi, sin, tanh, tau
from pathlib import Path
from random import Random
from struct import pack
import wave

RATE = 32000
SIZE = RATE * 2
OUT = Path(__file__).resolve().parents[2] / "audio" / "bambino"


def render(name, hz, load, misses):
    rng = Random(hz)
    pressure = [0.0] * SIZE
    intake = [0.0] * SIZE
    ring = [0.0] * SIZE
    # One exhaust port opening per revolution. Slightly irregular combustion,
    # with more missed firings at idle and on a closed throttle.
    for cycle in range(hz * 2):
        origin = round((cycle + rng.uniform(-.021, .021)) * RATE / hz)
        strength = (.82 + rng.random() * .34) * (.18 if rng.random() < misses else 1)
        strength *= 1 + .055 * sin(tau * cycle * 4 / hz)
        for i in range(round(RATE / hz)):
            j = (origin + i) % SIZE
            t = i / RATE
            port = sin(pi * min(1, t * hz * 3.3))
            pressure[j] += strength * (exp(-t * 2900) - .24 * exp(-t * 680))
            pressure[j] += strength * rng.uniform(-.22, .22) * port * load
            # Sharp exhaust crack followed by a short, descending metallic ring.
            ring[j] += strength * exp(-t * 610) * sin(tau * (1860*t - 87000*t*t))
            intake[j] += rng.uniform(-1, 1) * (.12 + port) * (.4 + load)
    # A short reflected pressure wave and resonances of pipe, silencer and intake.
    result = [0.0] * SIZE
    for source, freq, decay, level in [
        (pressure, 157 + hz * .32, 130, .23),
        (pressure, 418 + hz * .5, 275, .36),
        (pressure, 870 + hz * .75, 400, .36 + .18 * load),
        (pressure, 1810 + hz, 790, .16 + .12 * load),
        (pressure, 3290, 1500, .15 * load),
        (intake, 620, 460, .065),
        (intake, 2790, 1900, .092),
    ]:
        r = exp(-decay / RATE)
        a, b = 2 * r * cos(tau * freq / RATE), r * r
        y1 = y2 = 0.0
        # Run the end of the loop through each resonator before writing frame 0.
        for i in range(-RATE // 4, SIZE):
            x = source[i] - .54 * source[i - 72] + .21 * source[i - 137]
            y = a * y1 - b * y2 + x
            if i >= 0:
                result[i] += level * (y - y2)
            y2, y1 = y1, y
    samples = [tanh(x * (.18 + .12 * load)) + .46 * click for x, click in zip(result, ring)]
    dc = sum(samples) / SIZE
    gain = 28000 / max(abs(x - dc) for x in samples)
    with wave.open(str(OUT / (name + ".wav")), "wb") as out:
        out.setparams((1, 2, RATE, SIZE, "NONE", "PCM"))
        out.writeframes(pack(f"<{SIZE}h", *(round((x - dc) * gain) for x in samples)))


if __name__ == "__main__":
    OUT.mkdir(parents=True, exist_ok=True)
    render("idle", 38, .21, .23)
    render("drive", 80, .70, .02)
    render("power", 146, 1, .005)
    render("overrun", 110, .12, .41)
