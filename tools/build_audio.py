#!/usr/bin/env python3
"""Synthesises all sound effects and the music loop (original, generated from code)."""
import os, wave, subprocess
import numpy as np
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, "assets", "audio")
SR = 44100
rng = np.random.default_rng(7)

def t(d): return np.arange(int(SR * d)) / SR
def env(x, a=0.004, k=18.0):
    n = len(x); tt = np.arange(n) / SR
    return x * np.minimum(tt / a, 1.0) * np.exp(-k * tt)
def save(name, x, peak=0.8):
    x = x / (np.max(np.abs(x)) + 1e-9) * peak
    fade = min(256, len(x)); x[-fade:] *= np.linspace(1, 0, fade)
    with wave.open(os.path.join(OUT, name + ".wav"), "wb") as w:
        w.setnchannels(1); w.setsampwidth(2); w.setframerate(SR)
        w.writeframes((x * 32767).astype("<i2").tobytes())
def tone(f, d, k=9.0, harm=((1, 1.0), (2, 0.35), (4, 0.12))):
    tt = t(d); return env(sum(a * np.sin(2 * np.pi * f * h * tt) for h, a in harm), k=k)
def sweep(f0, f1, d, k):
    tt = t(d); f = f0 * (f1 / f0) ** (tt / d); ph = 2 * np.pi * np.cumsum(f) / SR
    return env(np.sin(ph) + 0.3 * np.sin(2 * ph), k=k)
def lp(x, n=24): return np.convolve(x, np.ones(n) / n, mode="same")
def mix(parts, total):
    out = np.zeros(int(SR * total))
    for at, x in parts:
        i = int(at * SR); x = x[: len(out) - i]; out[i:i + len(x)] += x
    return out

save("plop", sweep(560, 300, 0.22, 16) + 0.25 * env(lp(rng.standard_normal(int(SR * 0.22)), 8), k=90))
save("click", env(lp(rng.standard_normal(int(SR * 0.05)), 3), a=0.001, k=120) + 0.5 * tone(1900, 0.05, k=110), 0.5)
save("erase", env(lp(rng.standard_normal(int(SR * 0.06)), 10), a=0.001, k=80) + 0.4 * tone(900, 0.06, k=90), 0.4)
save("thud", sweep(130, 62, 0.28, 13) + 0.5 * env(lp(rng.standard_normal(int(SR * 0.28)), 60), k=30), 0.9)
save("tap", tone(700, 0.08, k=45), 0.45)
save("star", mix([(0, tone(988, 0.35, k=10)), (0.07, tone(1319, 0.4, k=9))], 0.5), 0.55)
save("win", mix([(0.0, tone(523.25, 0.6)), (0.13, tone(659.25, 0.6)), (0.26, tone(783.99, 0.6)), (0.42, tone(1046.5, 1.1, k=4.5)), (0.42, 0.5 * tone(1318.5, 1.1, k=5))], 1.6), 0.7)
save("fail", mix([(0.0, tone(392, 0.5, k=7)), (0.2, tone(311.13, 0.5, k=7)), (0.42, tone(261.63, 0.9, k=5))], 1.4), 0.6)
save("unlock", mix([(0.0, tone(659.25, 0.3)), (0.09, tone(880, 0.3)), (0.18, tone(1108.7, 0.3)), (0.27, tone(1318.5, 0.8, k=5))], 1.1), 0.6)

save("coin", mix([(0, tone(1568, 0.12, k=30)), (0.06, tone(2093, 0.3, k=14))], 0.4), 0.45)
save("pop", sweep(420, 900, 0.09, 30), 0.45)
save("whoosh", env(lp(rng.standard_normal(int(SR * 0.3)), 14), a=0.12, k=9), 0.3)
save("chest", mix([(0, 0.6 * env(lp(rng.standard_normal(int(SR * 0.25)), 20), k=14)), (0.18, tone(783.99, 0.4)), (0.28, tone(1046.5, 0.4)), (0.38, tone(1318.5, 0.5)), (0.48, tone(1568, 1.0, k=4))], 1.6), 0.65)
save("levelup", mix([(0, tone(523.25, 0.25)), (0.1, tone(659.25, 0.25)), (0.2, tone(783.99, 0.25)), (0.3, tone(1046.5, 0.3)), (0.45, tone(1318.5, 1.0, k=4)), (0.45, 0.6 * tone(1046.5, 1.0, k=4))], 1.6), 0.65)

# --- music: gentle pentatonic kalimba loop over soft pads (C G Am F), 84 bpm, 8 bars ---
beat = 60 / 84; bars = 8; total = bars * 4 * beat
penta = [261.63, 293.66, 329.63, 392.0, 440.0, 523.25, 587.33, 659.25, 783.99]
chords = [(130.81, 164.81, 196.0), (98.0, 146.83, 196.0), (110.0, 130.81, 164.81), (87.31, 130.81, 174.61)]
melody = [4, 5, 7, 5, 3, 5, 4, 2,  3, 4, 6, 4, 3, 1, 3, -1,  4, 5, 7, 8, 7, 5, 4, 5,  2, 3, 5, 3, 2, 0, 2, -1,
          7, 5, 4, 5, 3, 5, 4, 2,  6, 4, 3, 4, 1, 3, 4, -1,  4, 5, 7, 5, 8, 7, 5, 4,  3, 2, 0, 2, 3, 2, 0, -1]
parts = []
for i, n in enumerate(melody):
    if n >= 0:
        parts.append((i * beat / 2, 0.55 * tone(penta[n], 1.2, k=5.5, harm=((1, 1.0), (3, 0.18), (6.3, 0.05)))))
for b in range(bars):
    ch = chords[(b // 1) % 4]
    tt = t(4 * beat + 0.6)
    pad = sum(np.sin(2 * np.pi * f * tt) + 0.3 * np.sin(2 * np.pi * 2 * f * tt + 0.5) for f in ch)
    e = np.minimum(tt / 0.5, 1) * np.minimum((tt[-1] - tt) / 0.6, 1)
    parts.append((b * 4 * beat, 0.11 * pad * e))
    parts.append((b * 4 * beat, 0.5 * tone(ch[0] / 2 * 2, 1.6, k=3)))
n = int(SR * total)
long = mix(parts, total + 2.0)
loop = long[:n].copy(); tail = long[n:]; loop[: len(tail)] += tail  # wrap tails so the loop is seamless
loop = loop / np.max(np.abs(loop)) * 0.6
tmp = os.path.join(OUT, "_music.wav")
with wave.open(tmp, "wb") as w:
    w.setnchannels(1); w.setsampwidth(2); w.setframerate(SR); w.writeframes((loop * 32767).astype("<i2").tobytes())
subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-i", tmp, "-c:a", "libvorbis", "-q:a", "3", os.path.join(OUT, "music.ogg")], check=True)
os.remove(tmp)
print("audio built")
