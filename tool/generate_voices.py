#!/usr/bin/env python3
"""Generates the bundled voice-over for every dialogue line.

Voices: Microsoft neural TTS via the `edge-tts` tool (needs internet only
while generating; the game itself plays the bundled files offline).
  Urdu    ur-PK-AsadNeural          (male, Pakistani Urdu)
  English en-US-ChristopherNeural   (male)
Each line is spoken slower and lower for a grave, solemn tone, then given a
dark cavern-like reverb, normalised and saved as AAC (.m4a).

Usage (from the project root):
  python3 -m venv /tmp/v && /tmp/v/bin/pip install edge-tts
  python3 tool/generate_voices.py /tmp/v/bin/edge-tts
Add --missing to record only lines that have no file yet.
Add --clean for natural delivery: normal speed and pitch, no reverb (the
solemn effect can blur Urdu consonants). Add --lang ur (or en) for one
language only, and --out DIR to write somewhere other than the assets.
"""

import math
import os
import re
import struct
import subprocess
import sys
import tempfile
import time
import wave

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
DATA = os.path.join(ROOT, "lib", "data", "dialogue_data.dart")
OUT = os.path.join(ROOT, "assets", "audio", "voices")
SR = 24000

VOICES = {
    "ur": ("ur-PK-AsadNeural", "-12%", "-14Hz"),
    "en": ("en-US-ChristopherNeural", "-10%", "-12Hz"),
}

# Per-speaker tweaks: villains even lower and slower.
SPEAKER_TWEAK = {
    "boss": ("-20%", "-22Hz"),
    "enemy": ("-14%", "-18Hz"),
    "captainRival": ("-14%", "-18Hz"),
}


def parse_lines():
    src = open(DATA, encoding="utf-8").read()
    pat = re.compile(
        r"DialogueLine\(\s*'([^']+)',\s*Speaker\.(\w+),\s*'((?:[^'\\]|\\.)*)',\s*en:\s*\"((?:[^\"\\]|\\.)*)\"",
        re.S,
    )
    return [(m.group(1), m.group(2), m.group(3), m.group(4)) for m in pat.finditer(src)]


def read_wav(path):
    with wave.open(path) as w:
        n, ch = w.getnframes(), w.getnchannels()
        raw = w.readframes(n)
    vals = struct.unpack("<%dh" % (n * ch), raw)
    if ch == 2:
        vals = [(vals[i] + vals[i + 1]) / 2 for i in range(0, len(vals), 2)]
    return [v / 32768.0 for v in vals]


def write_wav(path, s):
    peak = max(1e-6, max(abs(x) for x in s))
    g = 0.94 / peak  # normalise loud so speech sits above the music
    with wave.open(path, "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes(b"".join(struct.pack("<h", int(max(-1, min(1, x * g)) * 32767)) for x in s))


def solemn(s):
    """Dark reverb (comb + allpass) and a touch of low-end warmth."""
    tail = int(SR * 1.1)
    x = s + [0.0] * tail
    out = [0.0] * len(x)
    # Low-pass the wet signal so the echo sounds like stone walls.
    for d, fb in ((1557, 0.78), (1617, 0.77), (1491, 0.79), (1422, 0.80)):
        d = int(d * SR / 44100)
        buf = [0.0] * d
        lp = 0.0
        idx = 0
        for i, v in enumerate(x):
            y = buf[idx]
            lp += 0.35 * (y - lp)
            buf[idx] = v + lp * fb
            idx = (idx + 1) % d
            out[i] += y * 0.25
    for d in (225, 556):
        d = int(d * SR / 44100)
        buf = [0.0] * d
        idx = 0
        for i, v in enumerate(out):
            b = buf[idx]
            y = -v + b
            buf[idx] = v + b * 0.5
            idx = (idx + 1) % d
            out[i] = y
    wet = 0.22
    low = 0.0
    res = []
    for i, v in enumerate(x):
        low += 0.08 * (v - low)  # warm body
        res.append(v * 0.95 + low * 0.25 + out[i] * wet)
    # Trim trailing silence.
    end = len(res)
    while end > SR // 4 and abs(res[end - 1]) < 2e-3:
        end -= 1
    return res[:end]


def main():
    argv = sys.argv[1:]
    only = argv[argv.index("--lang") + 1] if "--lang" in argv else None
    out_dir = argv[argv.index("--out") + 1] if "--out" in argv else OUT
    clean = "--clean" in argv
    skip = {"--missing", "--clean", "--lang", only, "--out", out_dir}
    args = [a for a in argv if a not in skip]
    missing_only = "--missing" in argv
    tts = args[0] if args else "edge-tts"
    lines = parse_lines()
    print(len(lines), "lines")
    tmp = tempfile.mkdtemp()
    for lang, (voice, rate, pitch) in VOICES.items():
        if only and lang != only:
            continue
        if clean:
            rate, pitch = "-4%", "+0Hz"
        os.makedirs(os.path.join(out_dir, lang), exist_ok=True)
        for lid, speaker, ur, en in lines:
            if missing_only and os.path.exists(os.path.join(out_dir, lang, f"{lid}.m4a")):
                continue
            text = ur if lang == "ur" else en.replace('\\"', '"')
            r, p = (rate, pitch) if clean else SPEAKER_TWEAK.get(speaker, (rate, pitch))
            mp3 = os.path.join(tmp, f"{lang}_{lid}.mp3")
            for attempt in range(5):  # the service occasionally drops a request
                res = subprocess.run(
                    [tts, "--voice", voice, f"--rate={r}", f"--pitch={p}", "--text", text, "--write-media", mp3],
                    capture_output=True,
                )
                if res.returncode == 0 and os.path.getsize(mp3) > 1000:
                    break
                time.sleep(2 + attempt * 2)
            else:
                raise RuntimeError(f"TTS failed for {lang}/{lid}: {res.stderr.decode()[-300:]}")
            raw = os.path.join(tmp, f"{lang}_{lid}.wav")
            subprocess.run(
                ["afconvert", "-f", "WAVE", "-d", f"LEI16@{SR}", "-c", "1", mp3, raw],
                check=True,
            )
            fx = os.path.join(tmp, f"{lang}_{lid}_fx.wav")
            samples = read_wav(raw)
            write_wav(fx, samples if clean else solemn(samples))
            dest = os.path.join(out_dir, lang, f"{lid}.m4a")
            subprocess.run(
                ["afconvert", "-f", "m4af", "-d", "aac", "-b", "64000", fx, dest],
                check=True,
            )
            print(lang, lid)


if __name__ == "__main__":
    main()
