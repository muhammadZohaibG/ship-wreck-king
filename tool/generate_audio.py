#!/usr/bin/env python3
"""Procedural audio generator for Ship Wreck King.

Every sound in assets/audio/sfx, assets/audio/ambience and assets/audio/music
is synthesised by this script from scratch (no samples, no third-party
material), so the output is original and freely bundleable.

Usage:  python3 tool/generate_audio.py   (run from the project root)
Music is written as WAV and converted to AAC (.m4a) with macOS `afconvert`
when available; otherwise the WAV is kept and the Dart side falls back.
"""

import math
import sys
import os
import random
import shutil
import struct
import subprocess
import wave

SR = 22050
ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "assets", "audio")
rng = random.Random(1337)


def write_wav(path, samples, sr=SR, peak=None):
    os.makedirs(os.path.dirname(path), exist_ok=True)
    top = max(1e-6, max(abs(s) for s in samples))
    if peak is None:
        gain = 0.89 / top if top > 0.89 else 1.0
    else:
        gain = peak / top
    with wave.open(path, "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(sr)
        frames = bytearray()
        for s in samples:
            v = int(max(-1.0, min(1.0, s * gain)) * 32767)
            frames += struct.pack("<h", v)
        w.writeframes(bytes(frames))


def n(sec):
    return int(sec * SR)


def noise():
    return rng.uniform(-1.0, 1.0)


class LowPass:
    def __init__(self, cutoff):
        self.set(cutoff)
        self.y = 0.0

    def set(self, cutoff):
        rc = 1.0 / (2 * math.pi * max(10.0, cutoff))
        dt = 1.0 / SR
        self.a = dt / (rc + dt)

    def __call__(self, x):
        self.y += self.a * (x - self.y)
        return self.y


def env_exp(t, decay):
    return math.exp(-t / decay)


def env_adsr(t, length, a=0.01, r=0.08):
    if t < a:
        return t / a
    if t > length - r:
        return max(0.0, (length - t) / r)
    return 1.0


# --------------------------------------------------------------------------
# Sound effects
# --------------------------------------------------------------------------

def cannon(heavy=False):
    dur = 1.4 if heavy else 1.0
    out = []
    lp = LowPass(1800)
    lp2 = LowPass(300)
    base = 55 if heavy else 75
    for i in range(n(dur)):
        t = i / SR
        crack = noise() * env_exp(t, 0.03) * 0.9
        rumble = lp2(noise()) * env_exp(t, 0.35 if heavy else 0.22) * 3.2
        thump = math.sin(2 * math.pi * base * t * (1 - 0.4 * t)) * env_exp(t, 0.12) * 0.9
        lp.set(2400 * env_exp(t, 0.15) + 200)
        out.append(lp(crack + rumble) + thump)
    return out


def impact_wood():
    out = []
    lp = LowPass(2500)
    for i in range(n(0.45)):
        t = i / SR
        knock = sum(math.sin(2 * math.pi * f * t) * a for f, a in ((180, 1.0), (410, 0.5), (730, 0.3)))
        s = knock * env_exp(t, 0.05) + lp(noise()) * env_exp(t, 0.08) * 1.2
        out.append(s * 0.8)
    return out


def splash():
    out = []
    lp = LowPass(3000)
    for i in range(n(0.8)):
        t = i / SR
        lp.set(4000 * env_exp(t, 0.3) + 300)
        e = min(1.0, t / 0.02) * env_exp(t, 0.22)
        bubble = math.sin(2 * math.pi * (600 + 400 * math.sin(t * 40)) * t) * 0.15 * env_exp(t, 0.2)
        out.append(lp(noise()) * e * 1.4 + bubble)
    return out


def explosion():
    out = []
    lp = LowPass(1200)
    sub = LowPass(150)
    for i in range(n(1.8)):
        t = i / SR
        lp.set(3000 * env_exp(t, 0.25) + 150)
        body = lp(noise()) * env_exp(t, 0.5) * 1.6
        boom = sub(noise()) * env_exp(t, 0.7) * 5.0
        crackle = (noise() if rng.random() < 0.02 else 0) * env_exp(t, 0.6)
        out.append(body + boom + crackle)
    return out


def ship_sink():
    out = []
    lp = LowPass(800)
    for i in range(n(2.6)):
        t = i / SR
        creak_f = 120 + 60 * math.sin(t * 2.3) + 30 * math.sin(t * 7)
        creak = (1 if math.sin(2 * math.pi * creak_f * t) > 0 else -1) * 0.12 * env_adsr(t, 1.4, 0.2, 0.5) if t < 1.4 else 0
        gurgle = math.sin(2 * math.pi * (200 + 300 * abs(math.sin(t * 13))) * t) * 0.2 * min(1, t / 0.8) * env_exp(max(0, t - 0.8), 1.0)
        wash = lp(noise()) * 1.2 * env_adsr(t, 2.6, 0.3, 1.2)
        out.append(lp(creak) * 2 + gurgle + wash)
    return out


def coin():
    out = []
    for i in range(n(0.35)):
        t = i / SR
        f = 1318 if t < 0.07 else 1760
        s = math.sin(2 * math.pi * f * t) + 0.4 * math.sin(2 * math.pi * f * 2.01 * t)
        out.append(s * env_exp(t if t < 0.07 else t - 0.07, 0.09) * 0.5)
    return out


def treasure_open():
    out = []
    notes = [784, 988, 1175, 1568, 1976]
    lp = LowPass(900)
    for i in range(n(1.3)):
        t = i / SR
        creak = lp(noise()) * env_adsr(t, 0.3, 0.05, 0.1) * 0.8 if t < 0.3 else 0
        s = creak
        for k, f in enumerate(notes):
            st = 0.25 + k * 0.08
            if t >= st:
                tt = t - st
                s += math.sin(2 * math.pi * f * tt) * env_exp(tt, 0.25) * 0.28
        out.append(s)
    return out


def button():
    out = []
    for i in range(n(0.12)):
        t = i / SR
        s = math.sin(2 * math.pi * 520 * t) * 0.6 + math.sin(2 * math.pi * 1040 * t) * 0.2
        out.append(s * env_exp(t, 0.03))
    return out


def hammer():
    out = []
    for hit in range(3):
        for i in range(n(0.22)):
            t = i / SR
            ring = sum(math.sin(2 * math.pi * f * t) * a for f, a in ((1250, 0.6), (2730, 0.3), (3900, 0.15)))
            out.append((ring + noise() * 0.5) * env_exp(t, 0.06))
    return out


def upgrade():
    out = []
    seq = [523, 659, 784, 1046]
    for k, f in enumerate(seq):
        dur = 0.11 if k < 3 else 0.45
        for i in range(n(dur)):
            t = i / SR
            s = sum(math.sin(2 * math.pi * f * h * t) / h for h in (1, 2, 3))
            out.append(s * env_adsr(t, dur, 0.005, 0.08 if k < 3 else 0.35) * 0.4)
    return out


def bell_warning():
    out = []
    for rep in range(2):
        for i in range(n(0.4)):
            t = i / SR
            s = sum(math.sin(2 * math.pi * f * t) * a for f, a in ((880, 0.6), (2211, 0.3), (3520, 0.1)))
            out.append(s * env_exp(t, 0.15) * 0.6)
    return out


def jingle(notes, step=0.16, last=0.8, minor=False):
    out = []
    for k, f in enumerate(notes):
        dur = step if k < len(notes) - 1 else last
        for i in range(n(dur)):
            t = i / SR
            vib = 1 + 0.004 * math.sin(2 * math.pi * 5.5 * t)
            s = sum(math.sin(2 * math.pi * f * h * vib * t) / (h * 1.3) for h in (1, 2, 3, 4))
            out.append(s * env_adsr(t, dur, 0.01, 0.06 if k < len(notes) - 1 else 0.5) * 0.35)
    return out


def ocean_loop(seconds=8.0, gull=False):
    total = n(seconds)
    out = [0.0] * total
    lp = LowPass(500)
    lp2 = LowPass(1500)
    for i in range(total):
        t = i / SR
        swell = 0.55 + 0.45 * math.sin(2 * math.pi * t / seconds * 2) ** 2
        out[i] = (lp(noise()) * 2.2 * swell + lp2(noise()) * 0.25 * swell)
    if gull:
        for start in (1.3, 4.9):
            for i in range(n(0.5)):
                t = i / SR
                f = 1500 + 700 * math.sin(math.pi * t / 0.5)
                idx = n(start) + i
                if idx < total:
                    out[idx] += math.sin(2 * math.pi * f * t) * 0.08 * math.sin(math.pi * t / 0.5)
        lpC = LowPass(400)
        for start in (2.8, 6.6):
            for i in range(n(0.7)):
                t = i / SR
                f = 90 + 40 * math.sin(t * 9)
                idx = n(start) + i
                if idx < total:
                    out[idx] += lpC((1 if math.sin(2 * math.pi * f * t) > 0 else -1)) * 0.25 * math.sin(math.pi * t / 0.7)
    # crossfade tail into head for seamless loop
    fade = n(0.5)
    for i in range(fade):
        a = i / fade
        out[i] = out[i] * a + out[total - fade + i] * (1 - a)
    return out[: total - fade]


# --------------------------------------------------------------------------
# Music: original 6/8 sea-shanty style tunes in D minor
# --------------------------------------------------------------------------

NOTE = {"C": -9, "C#": -8, "D": -7, "D#": -6, "E": -5, "F": -4, "F#": -3, "G": -2, "G#": -1, "A": 0, "A#": 1, "B": 2}


def freq(name):
    if name in ("-", "="):
        return 0.0
    pitch, octave = name[:-1], int(name[-1])
    return 440.0 * 2 ** ((NOTE[pitch] + (octave - 4) * 12) / 12)


def render_tune(melody, bass, chords, bpm_eighth, drums=True, bright=1.0):
    step = 60.0 / bpm_eighth
    total_steps = len(melody)
    total = n(total_steps * step)
    out = [0.0] * total
    # melody: accordion-like reed
    for k, note in enumerate(melody):
        f = freq(note)
        if f == 0:
            continue
        length = step
        j = k + 1
        while j < total_steps and melody[j] == "=":
            length += step
            j += 1
        s0 = n(k * step)
        for i in range(n(length)):
            t = i / SR
            vib = 1 + 0.005 * math.sin(2 * math.pi * 6 * t)
            ph = f * vib * t
            v = (math.sin(2 * math.pi * ph) + 0.5 * math.sin(4 * math.pi * ph) * bright
                 + 0.3 * math.sin(6 * math.pi * ph) * bright + 0.12 * math.sin(10 * math.pi * ph))
            idx = s0 + i
            if idx < total:
                out[idx] += v * env_adsr(t, length, 0.015, 0.05) * 0.22
    # bass: plucked triangle, one note per 3 eighths
    for k, note in enumerate(bass):
        f = freq(note)
        if f == 0:
            continue
        s0 = n(k * 3 * step)
        for i in range(n(3 * step)):
            t = i / SR
            tri = 2 * abs(2 * ((f * t) % 1) - 1) - 1
            idx = s0 + i
            if idx < total:
                out[idx] += tri * env_exp(t, 0.35) * 0.32
    # chords: soft pad per bar (6 eighths)
    for k, chord in enumerate(chords):
        s0 = n(k * 6 * step)
        L = 6 * step
        for i in range(n(L)):
            t = i / SR
            v = sum(math.sin(2 * math.pi * freq(c) * t) for c in chord) / len(chord)
            idx = s0 + i
            if idx < total:
                out[idx] += v * env_adsr(t, L, 0.08, 0.2) * 0.12
    if drums:
        lp = LowPass(160)
        for k in range(total_steps):
            s0 = n(k * step)
            pos = k % 6
            if pos in (0, 3):  # kick-like barrel drum
                for i in range(n(0.25)):
                    t = i / SR
                    idx = s0 + i
                    if idx < total:
                        out[idx] += math.sin(2 * math.pi * (90 - 50 * t) * t) * env_exp(t, 0.08) * (0.55 if pos == 0 else 0.4)
            # tambourine-ish shaker on every eighth
            for i in range(n(0.06)):
                t = i / SR
                idx = s0 + i
                if idx < total:
                    hp = noise() - lp(noise())
                    out[idx] += hp * env_exp(t, 0.015) * (0.16 if pos in (0, 3) else 0.09)
    return out


def war_march(bpm, bars_melody, chords, snare=False, drum_gain=1.0, seed=7):
    """Slow, solemn war march in D minor.

    Layers: low drone, dark string chords with slow swells, deep war drums
    (with a roll every fourth bar), an optional marching snare, and a
    lamenting horn melody. One list item per beat in [bars_melody]; '=' holds.
    """
    beat = 60.0 / bpm
    bars = len(chords)
    total = n(bars * 4 * beat)
    out = [0.0] * total
    r = random.Random(seed)

    # Low drone on D with a slow swell.
    lp = LowPass(220)
    for i in range(total):
        t = i / SR
        f = freq("D2")
        saw = 2 * ((f * t) % 1) - 1 + 0.5 * (2 * ((f * 1.003 * t) % 1) - 1)
        swell = 0.55 + 0.45 * math.sin(2 * math.pi * t / (beat * 16)) ** 2
        out[i] += lp(saw) * 0.16 * swell

    # String chords: detuned saws, filtered dark, slow attack.
    for b, chord in enumerate(chords):
        s0 = n(b * 4 * beat)
        L = 4 * beat
        lpc = LowPass(900)
        for i in range(n(L)):
            t = i / SR
            v = 0.0
            for c in chord:
                f = freq(c)
                for det in (0.997, 1.0, 1.004):
                    v += 2 * ((f * det * t) % 1) - 1
            v /= len(chord) * 3
            env = min(1.0, t / (beat * 1.2)) * min(1.0, (L - t) / (beat * 0.8))
            idx = s0 + i
            if idx < total:
                out[idx] += lpc(v) * env * 0.22

    # War drums.
    def drum(at, gain, low=55.0):
        lpd = LowPass(140)
        for i in range(n(1.1)):
            t = i / SR
            idx = at + i
            if idx >= total:
                break
            body = math.sin(2 * math.pi * (low + 50 * math.exp(-t * 18)) * t) * math.exp(-t / 0.35)
            skin = lpd(r.uniform(-1, 1)) * math.exp(-t / 0.05) * 2.5
            out[idx] += (body * 0.9 + skin) * gain * drum_gain

    def snare_hit(at, gain):
        lps = LowPass(5000)
        for i in range(n(0.18)):
            t = i / SR
            idx = at + i
            if idx >= total:
                break
            nz = r.uniform(-1, 1)
            out[idx] += (nz - lps(nz)) * math.exp(-t / 0.045) * gain + math.sin(2 * math.pi * 190 * t) * math.exp(-t / 0.03) * gain * 0.5

    for b in range(bars):
        bs = b * 4 * beat
        drum(n(bs), 0.85)
        drum(n(bs + 2 * beat), 0.65)
        if b % 4 == 3:  # roll into the next phrase
            for k in range(8):
                drum(n(bs + 2 * beat + k * beat / 4), 0.25 + k * 0.06, low=62)
        if snare:
            for q in (1, 3):
                snare_hit(n(bs + q * beat), 0.28)
            for g in (0.5, 0.75, 3.5, 3.75):
                snare_hit(n(bs + g * beat), 0.08)

    # Horn melody (filtered brass-like saw with slow vibrato).
    k = 0
    while k < len(bars_melody):
        note = bars_melody[k]
        length = 1
        while k + length < len(bars_melody) and bars_melody[k + length] == "=":
            length += 1
        if note not in ("-", "="):
            f = freq(note)
            L = length * beat
            s0 = n(k * beat)
            lph = LowPass(1400)
            for i in range(n(L)):
                t = i / SR
                vib = 1 + 0.006 * math.sin(2 * math.pi * 5 * t) * min(1, t / 0.6)
                ph = f * vib * t
                v = 2 * (ph % 1) - 1
                v += 0.6 * math.sin(2 * math.pi * ph)
                env = min(1.0, t / 0.18) * min(1.0, (L - t) / 0.25)
                idx = s0 + i
                if idx < total:
                    out[idx] += lph(v) * env * 0.17
        k += length
    return out


# Harmony: Dm | Bb | Gm | A  (x2), then Dm | C | Bb | A.
DM, BB, GM, A7, CM = ["D3", "F3", "A3"], ["A#2", "D3", "F3"], ["G2", "A#2", "D3"], ["A2", "C#3", "E3"], ["C3", "E3", "G3"]
MARCH_CHORDS = [DM, BB, GM, A7, DM, BB, GM, A7, DM, CM, BB, A7]


def menu_theme():
    rest = ["-"] * 16
    tune = [
        "D4", "=", "=", "F4", "A4", "=", "G4", "F4", "D4", "=", "=", "=", "E4", "=", "C#4", "=",
        "D4", "=", "=", "F4", "A4", "=", "A#4", "A4", "G4", "=", "F4", "=", "E4", "=", "=", "=",
        "F4", "=", "E4", "D4", "C4", "=", "=", "=", "A#3", "=", "C4", "D4", "C#4", "=", "=", "=",
    ]
    return war_march(60, rest + tune, MARCH_CHORDS, snare=False, drum_gain=0.75)


def battle_theme():
    tune = [
        "D4", "=", "A4", "=", "A#4", "A4", "G4", "F4", "G4", "=", "D4", "=", "E4", "=", "C#4", "=",
        "D4", "=", "A4", "=", "A#4", "=", "C5", "A#4", "A4", "=", "G4", "=", "E4", "=", "=", "=",
        "F4", "=", "G4", "A4", "E4", "=", "=", "C4", "D4", "=", "F4", "E4", "C#4", "=", "=", "=",
    ]
    return war_march(72, ["-"] * 16 + tune, MARCH_CHORDS, snare=True, drum_gain=1.0)


def war_theme():
    """Loading-screen battle music: a heavier, faster call to arms with a
    driving low ostinato and distant cannon fire."""
    tune = [
        "D4", "=", "D4", "F4", "A4", "=", "=", "=", "A#4", "=", "A4", "G4", "A4", "=", "=", "=",
        "D5", "=", "C5", "A#4", "A4", "=", "G4", "F4", "E4", "=", "F4", "G4", "A4", "=", "=", "=",
        "A#4", "=", "A4", "G4", "F4", "=", "E4", "D4", "C#4", "=", "E4", "=", "D4", "=", "=", "=",
    ]
    beat = 60.0 / 88
    out = war_march(88, ["-"] * 16 + tune, MARCH_CHORDS, snare=True, drum_gain=1.35, seed=11)
    total = len(out)
    # Driving eighth-note ostinato on the chord roots, low and dark.
    lpo = LowPass(420)
    for b, chord in enumerate(MARCH_CHORDS):
        root = freq(chord[0]) / 2
        for e in range(8):
            s0 = n((b * 4 + e * 0.5) * beat)
            L = n(0.5 * beat * 0.85)
            for i in range(L):
                t = i / SR
                idx = s0 + i
                if idx >= total:
                    break
                v = 2 * ((root * t) % 1) - 1
                out[idx] += lpo(v) * math.exp(-t / 0.18) * (0.2 if e % 2 == 0 else 0.13)
    # Distant cannon fire every other bar.
    r = random.Random(3)
    boom = cannon(True)
    for b in range(1, len(MARCH_CHORDS), 2):
        at = n((b * 4 + 3.5) * beat)
        g = 0.35 + r.random() * 0.15
        for i, v in enumerate(boom):
            idx = at + i
            if idx >= total:
                break
            out[idx] += v * g
    return out


def to_m4a(wav_path, m4a_path):
    if shutil.which("afconvert") is None:
        return False
    subprocess.run(["afconvert", "-f", "m4af", "-d", "aac", "-b", "64000", wav_path, m4a_path], check=True)
    return True


def main():
    sfx = {
        "cannon_fire": cannon(False),
        "cannon_heavy": cannon(True),
        "impact_wood": impact_wood(),
        "splash": splash(),
        "explosion": explosion(),
        "ship_sink": ship_sink(),
        "coin": coin(),
        "treasure_open": treasure_open(),
        "button": button(),
        "repair": hammer(),
        "upgrade": upgrade(),
        "warning": bell_warning(),
        "victory": jingle([587, 740, 880, 1175, 880, 1175], 0.14, 0.9),
        "defeat": jingle([440, 415, 392, 294], 0.28, 1.1),
        "unlock": jingle([784, 1046, 1318, 1568], 0.1, 0.7),
    }
    for name, data in sfx.items():
        write_wav(os.path.join(ROOT, "sfx", name + ".wav"), data)
        print("sfx", name)
    write_wav(os.path.join(ROOT, "ambience", "ocean_waves.wav"), ocean_loop(8.0))
    write_wav(os.path.join(ROOT, "ambience", "dockyard.wav"), ocean_loop(8.0, gull=True))
    print("ambience done")
    for name, data in (("menu_theme", menu_theme()), ("battle_theme", battle_theme())):
        wav = os.path.join(ROOT, "music", name + ".wav")
        # Music is mastered quieter so voices and effects sit on top.
        write_wav(wav, data, peak=0.55)
        if to_m4a(wav, os.path.join(ROOT, "music", name + ".m4a")):
            os.remove(wav)
        print("music", name)


if __name__ == "__main__":
    if len(sys.argv) > 1 and sys.argv[1] == "war":
        # Only the loading-screen theme (the full run takes a while).
        wav = os.path.join(ROOT, "music", "war_theme.wav")
        write_wav(wav, war_theme(), peak=0.6)
        if to_m4a(wav, os.path.join(ROOT, "music", "war_theme.m4a")):
            os.remove(wav)
        print("music war_theme")
    else:
        main()
