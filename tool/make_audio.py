#!/usr/bin/env python3
"""Synthesises every sound effect and music loop used by Mega Obby Challenge.

All audio is generated from code (square / triangle / noise oscillators), so
the game ships with original, royalty-free assets. Re-run after tweaking:

    python3 tool/make_audio.py          # writes assets/audio/*.wav + *.mp3

SFX are short 16-bit mono WAVs (lowest latency on both platforms). Music loops
are encoded to MP3 with ffmpeg when it is available (WAV fallback otherwise).
"""
import math
import os
import random
import shutil
import struct
import subprocess
import wave

SR = 22050
OUT = os.path.join(os.path.dirname(__file__), '..', 'assets', 'audio')
os.makedirs(OUT, exist_ok=True)
rng = random.Random(7)


def note(n):
    """MIDI note number -> Hz."""
    return 440.0 * 2 ** ((n - 69) / 12)


def osc(kind, phase):
    p = phase % 1.0
    if kind == 'square':
        return 1.0 if p < 0.5 else -1.0
    if kind == 'pulse':
        return 1.0 if p < 0.25 else -1.0
    if kind == 'tri':
        return 4 * p - 1 if p < 0.5 else 3 - 4 * p
    if kind == 'saw':
        return 2 * p - 1
    if kind == 'sine':
        return math.sin(2 * math.pi * p)
    if kind == 'noise':
        return rng.uniform(-1, 1)
    raise ValueError(kind)


def env(t, dur, a=0.005, r=0.05):
    if t < a:
        return t / a
    if t > dur - r:
        return max(0.0, (dur - t) / r)
    return 1.0


def tone(kind, f0, f1, dur, vol=0.5, a=0.004, r=0.04, vib=0.0):
    out = []
    ph = 0.0
    n = int(dur * SR)
    for i in range(n):
        t = i / SR
        k = t / dur
        f = f0 * (f1 / f0) ** k if f0 > 0 and f1 > 0 else f0
        if vib:
            f *= 1 + vib * math.sin(2 * math.pi * 6 * t)
        ph += f / SR
        out.append(osc(kind, ph) * vol * env(t, dur, a, r))
    return out


def mix(*tracks, offsets=None):
    offsets = offsets or [0] * len(tracks)
    n = max(len(t) + int(o * SR) for t, o in zip(tracks, offsets))
    buf = [0.0] * n
    for t, o in zip(tracks, offsets):
        s = int(o * SR)
        for i, v in enumerate(t):
            buf[s + i] += v
    return buf


def lowpass(buf, alpha=0.25):
    y = 0.0
    out = []
    for v in buf:
        y += alpha * (v - y)
        out.append(y)
    return out


def write_wav(name, buf, peak=0.85):
    m = max(1e-6, max(abs(v) for v in buf))
    g = min(1.0, peak / m)
    path = os.path.join(OUT, name + '.wav')
    with wave.open(path, 'wb') as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes(b''.join(struct.pack('<h', int(max(-1, min(1, v * g)) * 32000)) for v in buf))
    return path


# --------------------------------------------------------------------------- SFX
def sfx():
    write_wav('jump', tone('square', 300, 720, 0.14, 0.35, r=0.06))
    write_wav('double_jump', mix(tone('square', 420, 980, 0.12, 0.3), tone('tri', 840, 1600, 0.12, 0.25), offsets=[0, 0.02]))
    write_wav('land', lowpass(tone('noise', 1, 1, 0.08, 0.5, r=0.06), 0.12))
    write_wav('step', lowpass(tone('noise', 1, 1, 0.035, 0.25, r=0.03), 0.08))
    write_wav('coin', mix(tone('square', note(83), note(83), 0.06, 0.28), tone('square', note(88), note(88), 0.16, 0.28, r=0.12), offsets=[0, 0.06]))
    write_wav('gem', mix(*[tone('tri', note(n), note(n), 0.12, 0.35, r=0.09) for n in (76, 81, 85, 88)], offsets=[0, 0.06, 0.12, 0.18]))
    write_wav('checkpoint', mix(*[tone('square', note(n), note(n), 0.14, 0.22, r=0.1) for n in (72, 76, 79, 84)], tone('tri', note(60), note(60), 0.5, 0.3, r=0.3), offsets=[0, 0.07, 0.14, 0.21, 0]))
    fail = mix(tone('square', 520, 90, 0.45, 0.32, r=0.2), lowpass(tone('noise', 1, 1, 0.3, 0.3, r=0.2), 0.2))
    write_wav('fail', fail)
    write_wav('bounce', tone('sine', 180, 900, 0.22, 0.6, r=0.1, vib=0.05))
    write_wav('boost', mix(tone('saw', 200, 1200, 0.3, 0.2, r=0.15), lowpass(tone('noise', 1, 1, 0.3, 0.25, r=0.2), 0.35)))
    write_wav('click', tone('square', 900, 700, 0.04, 0.25, r=0.03))
    write_wav('purchase', mix(*[tone('square', note(n), note(n), 0.1, 0.22, r=0.07) for n in (79, 84, 88, 91)], offsets=[0, 0.05, 0.1, 0.15]))
    write_wav('claim', mix(*[tone('tri', note(n), note(n), 0.18, 0.35, r=0.12) for n in (72, 79, 84, 91)], offsets=[0, 0.08, 0.16, 0.24]))
    write_wav('crumble', lowpass(tone('noise', 1, 1, 0.35, 0.45, a=0.02, r=0.2), 0.06))
    write_wav('laser', tone('saw', 880, 840, 0.25, 0.18, r=0.1, vib=0.02))
    write_wav('countdown', tone('square', note(76), note(76), 0.12, 0.3, r=0.06))
    write_wav('go', tone('square', note(84), note(84), 0.3, 0.3, r=0.2))
    # Victory fanfare
    fan = []
    seq = [(72, .12), (76, .12), (79, .12), (84, .28), (79, .12), (84, .5)]
    t = 0
    parts, offs = [], []
    for n, d in seq:
        parts.append(tone('square', note(n), note(n), d, 0.25, r=0.05))
        parts.append(tone('tri', note(n - 12), note(n - 12), d, 0.3, r=0.05))
        offs += [t, t]
        t += d
    fan = mix(*parts, offsets=offs)
    write_wav('victory', fan)
    write_wav('medal', mix(tone('sine', note(96), note(96), 0.6, 0.3, r=0.5), tone('tri', note(91), note(91), 0.6, 0.25, r=0.5), offsets=[0, 0.03]))


# ------------------------------------------------------------------------- Music
def music(name, bpm, root, prog, scale, lead='square', bass='tri', bars=8, drum_style='pop', swing=0.0, seed=1):
    r = random.Random(seed)
    beat = 60.0 / bpm
    step = beat / 4  # 16th
    total_steps = bars * 16
    n = int(total_steps * step * SR)
    buf = [0.0] * (n + SR)

    def add(kind, f, start, dur, vol, a=0.004, rel=0.05):
        s = int(start * SR)
        ph = 0.0
        for i in range(int(dur * SR)):
            t = i / SR
            ph += f / SR
            j = s + i
            if j < len(buf):
                buf[j] += osc(kind, ph) * vol * env(t, dur, a, min(rel, dur / 2))

    def add_noise(start, dur, vol, lp):
        s = int(start * SR)
        y = 0.0
        for i in range(int(dur * SR)):
            t = i / SR
            y += lp * (rng.uniform(-1, 1) - y)
            j = s + i
            if j < len(buf):
                buf[j] += y * vol * max(0.0, 1 - t / dur) ** 2

    def kick(start):
        s = int(start * SR)
        ph = 0.0
        for i in range(int(0.16 * SR)):
            t = i / SR
            f = 150 * (40 / 150) ** (t / 0.16)
            ph += f / SR
            j = s + i
            if j < len(buf):
                buf[j] += math.sin(2 * math.pi * ph) * 0.55 * (1 - t / 0.16)

    # melody: walk the scale with a seeded motif repeated per 2 bars
    motif = [r.choice([0, 2, 4, 4, 7, 7, 9, 11, -1]) for _ in range(16)]
    for bar in range(bars):
        chord = prog[bar % len(prog)]
        t0 = bar * 16 * step
        # bass: root on 1 and 3, fifth pickups
        for k, off in enumerate([0, 6, 8, 14]):
            deg = chord if k % 2 == 0 else chord + 4
            nn = root - 24 + scale[deg % len(scale)] + 12 * (deg // len(scale))
            add(bass, note(nn), t0 + off * step, step * (5 if k % 2 == 0 else 2), 0.32)
        # arpeggio
        for s16 in range(0, 16, 2):
            deg = chord + [0, 2, 4, 7][(s16 // 2) % 4]
            nn = root + scale[deg % len(scale)] + 12 * (deg // len(scale))
            add('pulse', note(nn), t0 + s16 * step + (swing * step if s16 % 4 else 0), step * 1.6, 0.07)
        # lead (on even bars play motif, odd bars a variation)
        if bar % 4 != 3:
            for s16 in range(16):
                m = motif[(s16 + (bar % 2) * 3) % 16]
                if m < 0 or s16 % 2:
                    continue
                deg = chord + m
                nn = root + 12 + scale[deg % len(scale)] + 12 * (deg // len(scale))
                add(lead, note(nn), t0 + s16 * step, step * 1.8, 0.11, rel=0.06)
        # drums
        for s16 in range(16):
            ts = t0 + s16 * step
            if drum_style == 'pop':
                if s16 in (0, 8, 10):
                    kick(ts)
                if s16 in (4, 12):
                    add_noise(ts, 0.12, 0.35, 0.5)
                if s16 % 2 == 0:
                    add_noise(ts, 0.03, 0.12, 0.9)
            elif drum_style == 'rock':
                if s16 in (0, 3, 8, 11):
                    kick(ts)
                if s16 in (4, 12):
                    add_noise(ts, 0.14, 0.4, 0.45)
                add_noise(ts, 0.025, 0.08, 0.95)
            elif drum_style == 'synth':
                if s16 % 4 == 0:
                    kick(ts)
                if s16 in (4, 12):
                    add_noise(ts, 0.1, 0.3, 0.6)
                if s16 % 4 == 2:
                    add_noise(ts, 0.05, 0.18, 0.95)
            elif drum_style == 'chill':
                if s16 in (0, 10):
                    kick(ts)
                if s16 in (8,):
                    add_noise(ts, 0.1, 0.22, 0.45)
                if s16 % 4 == 2:
                    add_noise(ts, 0.03, 0.08, 0.9)

    buf = buf[:n]
    # tiny fade at the loop seam to avoid clicks
    for i in range(200):
        buf[i] *= i / 200
        buf[-1 - i] *= i / 200
    path = write_wav(name, buf, peak=0.7)
    if shutil.which('ffmpeg'):
        mp3 = os.path.join(OUT, name + '.mp3')
        res = subprocess.run(['ffmpeg', '-y', '-loglevel', 'error', '-i', path, '-codec:a', 'libmp3lame', '-b:a', '64k', mp3])
        if res.returncode == 0:
            os.remove(path)


MAJOR = [0, 2, 4, 5, 7, 9, 11]
MINOR = [0, 2, 3, 5, 7, 8, 10]
DORIAN = [0, 2, 3, 5, 7, 9, 10]

if __name__ == '__main__':
    sfx()
    music('music_menu', 112, 60, [0, 5, 3, 4], MAJOR, drum_style='chill', bars=8, seed=3)
    music('music_sky', 128, 62, [0, 4, 5, 3], MAJOR, drum_style='pop', bars=8, seed=11)
    music('music_lava', 140, 57, [0, 5, 6, 4], MINOR, lead='saw', drum_style='rock', bars=8, seed=21)
    music('music_neon', 124, 59, [0, 3, 5, 4], DORIAN, lead='pulse', bass='saw', drum_style='synth', bars=8, seed=33)
    for f in sorted(os.listdir(OUT)):
        print(f'{f:24s} {os.path.getsize(os.path.join(OUT, f)) // 1024:5d} KB')
