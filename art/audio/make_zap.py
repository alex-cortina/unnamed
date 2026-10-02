"""Placeholder zap for Lightning Bolt (the user's call: made in code for now, a real sound later).

A short electric crack: a sharp snap of noise at the start, then a crackling buzz (noise switched on and off in
quick random bursts, over a fast-falling buzzing tone), dying away in about a quarter of a second.

Writes game/assets/audio/spells/zap.wav (44.1 kHz, 16-bit, mono).

    python art/audio/make_zap.py
"""

import math
import os
import random
import struct
import wave

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
OUT = os.path.join(ROOT, "game", "assets", "audio", "spells", "zap.wav")
RATE = 44100
LENGTH = 0.28  # seconds


def build():
    rnd = random.Random(7)
    n = int(RATE * LENGTH)
    samples = []
    lp = 0.0       # a one-pole low-pass on the noise (its body) ...
    hp_prev = 0.0  # ... and the raw noise less it (its fizz)
    gate = 1.0
    gate_left = 0
    phase = 0.0
    for i in range(n):
        t = i / RATE
        # the crackle: noise gated on and off in random bursts of 1-6 ms, more often off as it dies
        if gate_left <= 0:
            gate = 1.0 if rnd.random() < 0.85 - 2.2 * t else 0.15
            gate_left = rnd.randint(int(RATE * 0.001), int(RATE * 0.006))
        gate_left -= 1
        raw = rnd.uniform(-1.0, 1.0)
        lp += 0.25 * (raw - lp)
        fizz = raw - lp
        body = lp
        hp_prev = fizz
        # the buzz: a square-ish tone falling fast from ~900 Hz to ~120 Hz
        freq = 120.0 + 780.0 * math.exp(-t * 18.0)
        phase += freq / RATE
        buzz = 1.0 if (phase % 1.0) < 0.5 else -1.0
        # the snap: a hard click of bright noise in its first 6 ms
        snap = rnd.uniform(-1.0, 1.0) * math.exp(-t * 900.0) * 1.2
        envelope = math.exp(-t * 14.0) * min(1.0, t / 0.0015)
        s = (0.55 * fizz + 0.35 * body) * gate * envelope + 0.18 * buzz * envelope * gate + snap
        samples.append(max(-1.0, min(1.0, s * 0.8)))
    os.makedirs(os.path.dirname(OUT), exist_ok=True)
    with wave.open(OUT, "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(RATE)
        w.writeframes(b"".join(struct.pack("<h", int(x * 32000)) for x in samples))
    print("wrote %s (%.2f s)" % (OUT, LENGTH))


if __name__ == "__main__":
    build()
