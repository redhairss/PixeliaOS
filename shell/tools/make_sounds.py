#!/usr/bin/env python3
"""Make the shell's sounds: 16-bit style UI blips and the menu music loop.

Everything is built from simple square, triangle and sine waves, so it is
original and free to use (on stream too). Change a number below and run it
again to remake the files:

    python3 -I tools/make_sounds.py

Needs ffmpeg (Bazzite has it). Writes assets/audio/*.ogg. Plain Python, no
extra packages.
"""
import math
import random
import subprocess
import sys
import tempfile
import wave
from array import array
from pathlib import Path

RATE = 32000
OUT = Path(__file__).resolve().parent.parent / "assets" / "audio"


def hz(midi: float) -> float:
    return 440.0 * 2 ** ((midi - 69) / 12)


def wave_at(kind: str, phase: float, duty: float) -> float:
    p = phase % 1.0
    if kind == "square":
        return 1.0 if p < duty else -1.0
    if kind == "tri":
        return 4.0 * abs(p - 0.5) - 1.0
    return math.sin(2 * math.pi * p)  # sine


def tone(buf, start, dur, midi, kind="square", vol=0.3, a=0.004, d=0.05, s=0.5, r=0.05,
         duty=0.5, vib=0.0, slide=0.0, wrap=False):
    """Add one note to buf. start/dur/a/d/r in seconds, s = sustain level.
    slide = semitones to bend over the note. wrap = loop around the end
    (music, so the loop is seamless)."""
    def level(t):
        if t < a:
            return t / a
        if t < a + d:
            return 1.0 - (1.0 - s) * (t - a) / d
        return s
    held = level(dur)
    n0 = int(start * RATE)
    total = int((dur + r) * RATE)
    size = len(buf)
    phase = 0.0
    for i in range(total):
        t = i / RATE
        env = level(t) if t < dur else held * max(0.0, 1.0 - (t - dur) / r)
        f = hz(midi + slide * min(t / dur, 1.0)) * (1.0 + vib * math.sin(2 * math.pi * 5.0 * t))
        phase += f / RATE
        j = n0 + i
        if wrap:
            j %= size
        elif j >= size:
            break
        buf[j] += vol * env * wave_at(kind, phase, duty)


def lowpass(buf, cutoff, loop=False):
    """Soften the edges of the square waves (one-pole filter). loop=True
    runs it twice around so the start matches the end."""
    k = 1.0 - math.exp(-2 * math.pi * cutoff / RATE)
    y = 0.0
    out = array("f", buf)
    for _ in range(2 if loop else 1):
        for i in range(len(buf)):
            y += k * (buf[i] - y)
            out[i] = y
    return out


def echo(buf, delay, taps):
    """Echo copies (seconds apart, each quieter), wrapping around the loop."""
    size = len(buf)
    step = int(delay * RATE)
    out = array("f", buf)
    for n, gain in enumerate(taps, start=1):
        off = step * n
        for i in range(size):
            out[i] += gain * buf[(i - off) % size]
    return out


def save(name, buf, peak=0.6, quality=4):
    top = max(abs(x) for x in buf) or 1.0
    pcm = array("h", (int(max(-1.0, min(1.0, x * peak / top)) * 32767) for x in buf))
    OUT.mkdir(parents=True, exist_ok=True)
    with tempfile.TemporaryDirectory() as tmp:
        wav = Path(tmp) / "sound.wav"
        with wave.open(str(wav), "wb") as w:
            w.setnchannels(1)
            w.setsampwidth(2)
            w.setframerate(RATE)
            w.writeframes(pcm.tobytes())
        subprocess.run(["ffmpeg", "-v", "error", "-y", "-i", str(wav), "-c:a", "libvorbis",
                        "-q:a", str(quality), str(OUT / f"{name}.ogg")], check=True)
    print(f"  {name}.ogg  {len(buf) / RATE:.2f}s")


def blank(seconds):
    return array("f", bytes(4 * int(seconds * RATE)))


# ---------------------------------------------------------------- UI sounds

def ui_sounds():
    # move: a tiny tick when focus moves
    b = blank(0.06)
    tone(b, 0, 0.018, 91, "square", 0.25, a=0.001, d=0.015, s=0.2, r=0.02, duty=0.25)
    save("move", lowpass(b, 6000), peak=0.35)

    # select: two quick notes going up
    b = blank(0.2)
    tone(b, 0.0, 0.04, 84, "square", 0.25, d=0.03, s=0.5, r=0.02, duty=0.25)
    tone(b, 0.045, 0.06, 91, "square", 0.25, d=0.05, s=0.4, r=0.05, duty=0.25)
    save("select", lowpass(b, 5000), peak=0.45)

    # back: two notes going down, rounder
    b = blank(0.2)
    tone(b, 0.0, 0.04, 79, "square", 0.25, d=0.03, s=0.5, r=0.02, duty=0.5)
    tone(b, 0.045, 0.06, 72, "square", 0.25, d=0.05, s=0.4, r=0.05, duty=0.5)
    save("back", lowpass(b, 3500), peak=0.4)

    # toggle: one short pip
    b = blank(0.1)
    tone(b, 0, 0.035, 88, "square", 0.25, d=0.03, s=0.4, r=0.03, duty=0.125)
    save("toggle", lowpass(b, 5000), peak=0.4)

    # notice: a bright three-note crystal chime
    b = blank(0.7)
    for n, midi in enumerate([88, 92, 95]):
        tone(b, n * 0.06, 0.05, midi, "tri", 0.3, d=0.04, s=0.5, r=0.35)
        tone(b, n * 0.06, 0.03, midi + 12, "sine", 0.08, d=0.03, s=0.3, r=0.25)
    save("notice", lowpass(echo(b, 0.12, [0.3]), 7000), peak=0.45)

    # warn: two low notes, for "could not..." notices
    b = blank(0.35)
    tone(b, 0.0, 0.08, 69, "square", 0.25, d=0.06, s=0.5, r=0.04, duty=0.5)
    tone(b, 0.1, 0.12, 65, "square", 0.25, d=0.08, s=0.5, r=0.08, duty=0.5)
    save("warn", lowpass(b, 2500), peak=0.4)

    # boot: a rising crystal arpeggio that rings out (Cmaj9)
    b = blank(2.6)
    for n, midi in enumerate([60, 64, 67, 71, 74, 79, 83]):
        tone(b, n * 0.085, 0.08, midi, "tri", 0.3, d=0.06, s=0.6, r=1.1)
        tone(b, n * 0.085, 0.05, midi + 12, "square", 0.05, d=0.05, s=0.3, r=0.5, duty=0.125)
    for midi in [48, 55, 64, 71]:  # soft chord under the end
        tone(b, 0.6, 0.8, midi, "tri", 0.1, a=0.15, d=0.3, s=0.7, r=0.9)
    save("boot", lowpass(echo(b, 0.18, [0.35, 0.15]), 6000), peak=0.5)


# -------------------------------------------------------------- menu music

BPM = 76
BEAT = 60.0 / BPM
BAR = 4 * BEAT
# Calm, dreamy loop in C: chord tones as MIDI notes (root first).
CHORDS = [
    [53, 57, 60, 64],  # Fmaj7
    [52, 55, 59, 62],  # Em7
    [50, 53, 57, 60],  # Dm7
    [48, 52, 55, 59],  # Cmaj7
    [57, 60, 64, 67],  # Am7
    [53, 57, 60, 64],  # Fmaj7
    [55, 60, 62, 67],  # Gsus
    [48, 52, 55, 59],  # Cmaj7
]
PENTATONIC = [72, 74, 76, 79, 81, 84, 86, 88]  # C D E G A, two octaves


def music():
    bars = len(CHORDS) * 2  # the progression twice, second melody different
    buf = blank(bars * BAR)
    rnd = random.Random(7)  # same tune every time the script runs
    for bar in range(bars):
        chord = CHORDS[bar % len(CHORDS)]
        t0 = bar * BAR
        # pad: soft held chord
        for midi in chord:
            tone(buf, t0, BAR, midi, "tri", 0.05, a=0.6, d=0.6, s=0.8, r=0.9, vib=0.002, wrap=True)
        # bass: root on beats 1 and 3
        root = chord[0] - 12 if chord[0] >= 52 else chord[0]
        tone(buf, t0, 1.6 * BEAT, root - 12, "tri", 0.16, a=0.01, d=0.3, s=0.6, r=0.25, wrap=True)
        tone(buf, t0 + 2 * BEAT, 1.4 * BEAT, root - 12, "tri", 0.13, a=0.01, d=0.3, s=0.6, r=0.25, wrap=True)
        # arpeggio: plucked eighth notes an octave up
        for step, idx in enumerate([0, 1, 2, 3, 2, 1, 2, 3]):
            tone(buf, t0 + step * BEAT / 2, 0.12, chord[idx] + 12, "square", 0.035,
                 a=0.002, d=0.1, s=0.0, r=0.05, duty=0.125, wrap=True)
        # melody: a few slow notes from the chord / pentatonic scale
        second_half = bar >= len(CHORDS)
        spots = [0, 1.5, 3] if second_half else [0, 2]
        if bar % 4 == 3:
            spots = [0]  # breathe at the end of each phrase
        for spot in spots:
            if rnd.random() < 0.25:
                continue
            fits = [m for m in PENTATONIC if (m % 12) in {c % 12 for c in chord}] or PENTATONIC
            midi = rnd.choice(fits)
            length = (1.4 if spot < 3 else 0.9) * BEAT
            tone(buf, t0 + spot * BEAT, length, midi, "tri", 0.09, a=0.03, d=0.2, s=0.6, r=0.4,
                 vib=0.004, wrap=True)
        # sparkle: a high bell every other bar
        if bar % 2 == 1:
            tone(buf, t0 + 3.5 * BEAT, 0.05, rnd.choice(PENTATONIC) + 12, "sine", 0.03,
                 d=0.05, s=0.3, r=0.6, wrap=True)
    buf = echo(buf, BEAT * 0.75, [0.25, 0.1])
    save("music_menu", lowpass(buf, 4500, loop=True), peak=0.55, quality=5)


if __name__ == "__main__":
    print("UI sounds:")
    ui_sounds()
    print("Music (takes a little while):")
    music()
    sys.exit(0)
