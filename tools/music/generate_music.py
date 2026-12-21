#!/usr/bin/env python3
"""Renders the game's soundtrack into assets/music/*.ogg.

Everything is synthesized here (no samples, no external files), in the same
spirit as the procedural graphics and Sfx. The game only plays the finished
OGG loops, so the phone never has to synthesize music at runtime.

    pip install numpy scipy        # plus ffmpeg with libvorbis on PATH
    python3 tools/music/generate_music.py            # all tracks
    python3 tools/music/generate_music.py desert     # only tracks matching

Tracks (one stage track + one boss track per stage theme, plus the title):
    title              Titel-Bildschirm
    village / _boss    Nachtdorf        (Bleach: dark rock, D minor)
    harbor  / _boss    Hafen im Nebel   (One Piece: shanty in 6/8, A minor)
    desert  / _boss    Wüstenfestung    (Dragon Ball: heroic, E phrygian)
    forest  / _boss    Waldtempel       (Naruto: koto, shakuhachi, taiko)

Every track is a seamless loop: notes that ring past the end are wrapped
around to the start. Melodies are written as "NOTE:beats" strings, e.g.
"A4:1.5 D5:0.5 r:2" (r = rest).
"""
import os
import re
import subprocess
import sys
import tempfile
import wave

import numpy as np
from scipy.signal import butter, lfilter

SR = 32000
OUT_DIR = os.path.join(os.path.dirname(__file__), "..", "..", "assets", "music")
RNG = np.random.default_rng(7)

# ---------------------------------------------------------------------------
# Basics
# ---------------------------------------------------------------------------

NOTE_RE = re.compile(r"^([A-G])([#b]?)(-?\d)$")
SEMI = {"C": 0, "D": 2, "E": 4, "F": 5, "G": 7, "A": 9, "B": 11}


def midi(name):
    m = NOTE_RE.match(name)
    n = SEMI[m.group(1)] + {"#": 1, "b": -1, "": 0}[m.group(2)]
    return 12 * (int(m.group(3)) + 1) + n


def hz(m):
    return 440.0 * 2.0 ** ((m - 69) / 12.0)


def tvec(sec):
    return np.arange(int(sec * SR)) / SR


def lowpass(x, cutoff, order=2):
    b, a = butter(order, min(cutoff, SR * 0.45) / (SR / 2), "low")
    return lfilter(b, a, x)


def highpass(x, cutoff, order=2):
    b, a = butter(order, cutoff / (SR / 2), "high")
    return lfilter(b, a, x)


def bandpass(x, lo, hi, order=2):
    b, a = butter(order, [lo / (SR / 2), min(hi, SR * 0.45) / (SR / 2)], "band")
    return lfilter(b, a, x)


def adsr(n, a=0.01, d=0.1, s=0.7, r=0.05):
    """Envelope over n samples; the release is part of n."""
    e = np.full(n, s, dtype=float)
    na, nd, nr = int(a * SR), int(d * SR), int(r * SR)
    na = min(na, n)
    e[:na] = np.linspace(0, 1, na, endpoint=False)
    nd = min(nd, n - na)
    e[na:na + nd] = np.linspace(1, s, nd, endpoint=False)
    nr = min(nr, n)
    if nr > 0:
        e[n - nr:] *= np.linspace(1, 0, nr)
    return e


def phase(freq, n):
    f = np.broadcast_to(np.asarray(freq, dtype=float), (n,))
    return np.cumsum(f) / SR


def saw(freq, n):
    p = phase(freq, n)
    return 2.0 * (p % 1.0) - 1.0


def square(freq, n, duty=0.5):
    p = phase(freq, n)
    return np.where(p % 1.0 < duty, 1.0, -1.0)


def tri(freq, n):
    p = phase(freq, n)
    return 2.0 * np.abs(2.0 * (p % 1.0) - 1.0) - 1.0


def sine(freq, n):
    return np.sin(2 * np.pi * phase(freq, n))


def vibrato(f, n, depth=0.012, rate=5.5, delay=0.15):
    t = np.arange(n) / SR
    ramp = np.clip((t - delay) / 0.25, 0, 1)
    return f * (1.0 + depth * ramp * np.sin(2 * np.pi * rate * t))


# ---------------------------------------------------------------------------
# Instruments: (freq, seconds) -> mono signal
# ---------------------------------------------------------------------------

def kick(_f=0, dur=0.35, punch=1.0):
    t = tvec(dur)
    f = 45 + 110 * np.exp(-t * 38)
    s = np.sin(2 * np.pi * np.cumsum(f) / SR) * np.exp(-t * 9)
    click = lowpass(RNG.uniform(-1, 1, len(t)), 3000) * np.exp(-t * 200) * 0.4
    return np.tanh((s + click) * 1.5 * punch)


def snare(_f=0, dur=0.22):
    t = tvec(dur)
    noise = bandpass(RNG.uniform(-1, 1, len(t)), 1200, 9000) * np.exp(-t * 18)
    body = np.sin(2 * np.pi * 185 * t) * np.exp(-t * 30)
    return noise * 0.8 + body * 0.6


def rim(_f=0, dur=0.08):
    t = tvec(dur)
    return bandpass(RNG.uniform(-1, 1, len(t)), 1500, 5000) * np.exp(-t * 70) + np.sin(2 * np.pi * 820 * t) * np.exp(-t * 90) * 0.5


def hat(_f=0, dur=0.06, open_=False):
    if open_:
        dur = 0.35
    t = tvec(dur)
    n = highpass(RNG.uniform(-1, 1, len(t)), 7000)
    return n * np.exp(-t * (10 if open_ else 70))


def shaker(_f=0, dur=0.09):
    t = tvec(dur)
    n = bandpass(RNG.uniform(-1, 1, len(t)), 4000, 11000)
    env = np.minimum(t / 0.02, 1) * np.exp(-t * 35)
    return n * env


def crash(_f=0, dur=2.2):
    t = tvec(dur)
    n = highpass(RNG.uniform(-1, 1, len(t)), 3500)
    return n * np.exp(-t * 2.2)


def tom(f=110, dur=0.4):
    t = tvec(dur)
    ff = f * (1 + 0.6 * np.exp(-t * 25))
    return np.sin(2 * np.pi * np.cumsum(ff) / SR) * np.exp(-t * 8)


def taiko(f=62, dur=1.0):
    t = tvec(dur)
    ff = f * (1 + 0.5 * np.exp(-t * 20))
    body = np.sin(2 * np.pi * np.cumsum(ff) / SR) * np.exp(-t * 5)
    skin = lowpass(RNG.uniform(-1, 1, len(t)), 900) * np.exp(-t * 25) * 0.7
    return np.tanh((body + skin) * 1.6)


def darbuka(f=0, dur=0.25, high=False):
    t = tvec(dur)
    if high:  # "tek"
        return bandpass(RNG.uniform(-1, 1, len(t)), 2500, 8000) * np.exp(-t * 60) + np.sin(2 * np.pi * 700 * t) * np.exp(-t * 50) * 0.4
    ff = 120 * (1 + 0.8 * np.exp(-t * 30))  # "doum"
    return np.sin(2 * np.pi * np.cumsum(ff) / SR) * np.exp(-t * 10)


def bass(f, dur, cutoff=700, drive=1.0):
    n = int(dur * SR)
    s = saw(f, n) * 0.7 + sine(f / 2, n) * 0.0 + sine(f, n) * 0.5
    s = lowpass(s, cutoff)
    if drive > 1.0:
        s = np.tanh(s * drive) / np.tanh(drive)
    return s * adsr(n, 0.005, 0.12, 0.75, 0.03)


def guitar(f, dur, muted=True, fifth=True):
    """Distorted power chord. muted = palm-muted chug."""
    n = int(dur * SR)
    s = saw(f * 1.003, n) + saw(f * 0.997, n)
    if fifth:
        s += 0.8 * (saw(f * 1.4983, n) + saw(f * 2.0, n) * 0.6)
    s = np.tanh(lowpass(s, 2400 if muted else 3600) * 4.0)
    s = lowpass(s, 2200 if muted else 4500)
    env = adsr(n, 0.003, 0.08 if muted else 0.3, 0.35 if muted else 0.75, 0.03)
    if muted:
        env *= np.exp(-np.arange(n) / SR * 9)
    return s * env * 0.5


def lead(f, dur, bright=3200, wave_="saw"):
    n = int(dur * SR)
    ff = vibrato(f, n)
    if wave_ == "square":
        s = square(ff, n, 0.3)
    else:
        s = saw(ff, n) * 0.7 + square(ff * 1.004, n) * 0.3
    s = lowpass(s, bright)
    return s * adsr(n, 0.015, 0.15, 0.7, min(0.08, dur * 0.3))


def brass(f, dur):
    n = int(dur * SR)
    s = saw(f * 1.004, n) + saw(f * 0.996, n) + saw(f, n) * 0.8
    # filter "blat": bright attack that settles
    t = np.arange(n) / SR
    cut = 900 + 2400 * np.minimum(t / 0.06, 1) * np.exp(-t * 3) + 900
    lo, hi = lowpass(s, 900), lowpass(s, 3600)
    mix = np.clip((cut - 900) / 2700, 0, 1)
    s = lo * (1 - mix) + hi * mix
    return s * adsr(n, 0.03, 0.2, 0.7, min(0.1, dur * 0.3)) * 0.4


def pad(f, dur, cutoff=1400, detune=0.006):
    n = int(dur * SR)
    s = sum(saw(f * (1 + d), n) for d in (-detune, -detune / 3, detune / 3, detune))
    s = lowpass(s, cutoff) * 0.25
    return s * adsr(n, min(0.4, dur * 0.3), 0.3, 0.8, min(0.5, dur * 0.3))


def choir(f, dur):
    n = int(dur * SR)
    ff = vibrato(f, n, 0.006, 4.8, 0.0)
    s = sum(saw(ff * (1 + d), n) for d in (-0.008, 0, 0.007))
    s = bandpass(s, 350, 1600) * 0.5 + lowpass(s, 600) * 0.2
    return s * adsr(n, min(0.35, dur * 0.3), 0.3, 0.85, min(0.4, dur * 0.3)) * 0.5


def pluck(f, dur, decay=2.5, bright=1.0):
    """Koto / harp-like additive pluck."""
    n = int(dur * SR)
    t = np.arange(n) / SR
    s = np.zeros(n)
    for k in range(1, 9):
        amp = (1.0 / k) * (bright ** (k - 1))
        s += amp * np.sin(2 * np.pi * f * k * (1 + 0.0007 * k * k) * t) * np.exp(-t * decay * (1 + 0.55 * k))
    att = np.minimum(t / 0.003, 1)
    rel = adsr(n, 0, 0, 1, min(0.04, dur * 0.3))
    return s * att * rel * 0.5


def shamisen(f, dur):
    s = pluck(f, dur, decay=6.0, bright=1.25)
    return np.tanh(s * 2.0) * 0.6


def flute(f, dur, breath=0.18):
    """Shakuhachi / tin whistle."""
    n = int(dur * SR)
    t = np.arange(n) / SR
    # little scoop up into the note
    ff = vibrato(f, n, 0.01, 5.0, 0.25) * (1 - 0.03 * np.exp(-t * 18))
    s = sine(ff, n) + 0.22 * sine(ff * 2, n) + 0.06 * sine(ff * 3, n)
    br = bandpass(RNG.uniform(-1, 1, n), f * 0.8, f * 3.0) * breath
    br *= 0.5 + 0.5 * np.exp(-t * 6)
    return (s + br) * adsr(n, 0.06, 0.1, 0.85, min(0.12, dur * 0.3)) * 0.6


def fiddle(f, dur):
    n = int(dur * SR)
    ff = vibrato(f, n, 0.008, 6.0, 0.1)
    s = saw(ff, n)
    s = bandpass(s, 400, 3500) + 0.3 * lowpass(s, 900)
    return s * adsr(n, 0.04, 0.1, 0.8, min(0.08, dur * 0.3)) * 0.45


def accordion(f, dur):
    n = int(dur * SR)
    t = np.arange(n) / SR
    s = square(f * 1.0025, n, 0.35) + square(f * 0.9975, n, 0.35) + 0.5 * square(f * 2, n, 0.4)
    s = lowpass(s, 2000) * (1 + 0.15 * np.sin(2 * np.pi * 6 * t))
    return s * adsr(n, 0.02, 0.05, 0.85, min(0.05, dur * 0.3)) * 0.18


def bell(f, dur):
    t = tvec(dur)
    mod = 2.4 * np.exp(-t * 2.5) * np.sin(2 * np.pi * f * 3.5 * t)
    s = np.sin(2 * np.pi * f * t + mod) * np.exp(-t * 1.6)
    return s * np.minimum(t / 0.002, 1) * 0.5


def drone(f, dur):
    n = int(dur * SR)
    t = np.arange(n) / SR
    s = saw(f, n) + saw(f * 1.5, n) * 0.5
    swell = 0.5 + 0.5 * np.sin(2 * np.pi * 0.12 * t)  # slow filter sweep
    s = lowpass(s, 250) * (1 - swell) + lowpass(s, 600) * swell
    return s * adsr(n, 1.0, 0.1, 1.0, 1.0) * 0.4


def hit(f, dur=1.5):
    """Orchestra-ish hit: brass + choir + low boom."""
    s = brass(f, dur) * 1.2 + choir(f * 2, dur) * 0.8
    b = taiko(55, dur) * 0.6
    n = min(len(s), len(b))
    t = np.arange(n) / SR
    return (s[:n] * np.exp(-t * 2.5) + b[:n])


# ---------------------------------------------------------------------------
# Song: a stereo loop buffer with beat-based placement
# ---------------------------------------------------------------------------

class Song:
    def __init__(self, bpm, bars, beats_per_bar=4):
        self.spb = 60.0 / bpm
        self.bpb = beats_per_bar
        self.bars = bars
        self.n = int(round(bars * beats_per_bar * self.spb * SR))
        self.buf = np.zeros((2, self.n))

    def sec(self, beats):
        return beats * self.spb

    def add(self, sig, beat, vol=1.0, pan=0.0):
        start = int(round(beat * self.spb * SR)) % self.n
        sig = np.asarray(sig) * vol
        gl, gr = np.cos((pan + 1) * np.pi / 4), np.sin((pan + 1) * np.pi / 4)
        pos = 0
        while pos < len(sig):  # wrap around: seamless loop
            take = min(len(sig) - pos, self.n - start)
            self.buf[0, start:start + take] += sig[pos:pos + take] * gl
            self.buf[1, start:start + take] += sig[pos:pos + take] * gr
            pos += take
            start = 0

    def play(self, inst, note, beat, beats, vol=1.0, pan=0.0, legato=1.0, **kw):
        f = hz(midi(note)) if isinstance(note, str) else hz(note)
        self.add(inst(f, self.sec(beats * legato), **kw), beat, vol, pan)

    def melody(self, inst, text, start_beat, vol=1.0, pan=0.0, transpose=0, legato=0.95, **kw):
        """Plays "A4:1 r:0.5 C5:0.5 ..." from start_beat. Returns end beat."""
        b = start_beat
        for tok in text.split():
            name, length = tok.split(":")
            length = float(length)
            if name != "r":
                self.play(inst, midi(name) + transpose, b, length, vol, pan, legato, **kw)
            b += length
        return b

    def chord(self, inst, notes, beat, beats, vol=1.0, spread=0.5, **kw):
        k = len(notes)
        for i, nm in enumerate(notes):
            p = 0.0 if k == 1 else -spread + 2 * spread * i / (k - 1)
            self.play(inst, nm, beat, beats, vol / np.sqrt(k), p, **kw)

    def drum(self, inst, pattern, bar_from, bar_to, vol=1.0, pan=0.0, step=0.5, skip=(), **kw):
        """pattern: string, one char per `step` beats. 'x' hit, 'X' accent,
        '.' rest. Repeated over bars [bar_from, bar_to)."""
        per_bar = int(round(self.bpb / step))
        for bar in range(bar_from, bar_to):
            if bar in skip:
                continue
            for i in range(per_bar):
                c = pattern[i % len(pattern)]
                if c in "xX":
                    v = vol * (1.0 if c == "X" else 0.6)
                    self.add(inst(**kw), bar * self.bpb + i * step, v, pan)

    def render(self, name, loudness_db=-15.0):
        x = highpass(self.buf, 35)
        # Phone speakers can't play deep bass: tame everything below
        # ~150 Hz a bit so the mix isn't judged (and limited) by the kick.
        x = x - 0.35 * lowpass(x, 150)
        # Same loudness for every track, then a soft limiter on the peaks.
        rms = np.sqrt(np.mean(x ** 2)) + 1e-9
        x *= 10 ** (loudness_db / 20) / rms
        x = 0.95 * np.tanh(x / 0.95)
        write_ogg(name, x)


def write_ogg(name, stereo):
    os.makedirs(OUT_DIR, exist_ok=True)
    pcm = (np.clip(stereo.T, -1, 1) * 32000).astype("<i2")
    with tempfile.TemporaryDirectory() as tmp:
        wav_path = os.path.join(tmp, name + ".wav")
        with wave.open(wav_path, "wb") as w:
            w.setnchannels(2)
            w.setsampwidth(2)
            w.setframerate(SR)
            w.writeframes(pcm.tobytes())
        out = os.path.join(OUT_DIR, name + ".ogg")
        subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-i", wav_path,
                        "-c:a", "libvorbis", "-q:a", "1", out], check=True)
    print(f"{name:14s} {stereo.shape[1] / SR:5.1f}s  {os.path.getsize(out) / 1024:6.0f} KB")


def chord_notes(root, kind="m", octave=3):
    """root like 'D', kind 'm' | 'M' | '5' | 'sus' -> list of note names."""
    r = midi(root + str(octave))
    iv = {"m": [0, 3, 7], "M": [0, 4, 7], "5": [0, 7, 12], "sus": [0, 5, 7], "m7": [0, 3, 7, 10], "7": [0, 4, 7, 10]}[kind]
    return [r + i for i in iv]


# ---------------------------------------------------------------------------
# Tracks
# ---------------------------------------------------------------------------

def title():
    """Calm, a bit heroic: pad + bell arpeggios, C minor, 84 BPM."""
    s = Song(84, 16)
    prog = [("C", "m"), ("Ab", "M"), ("Eb", "M"), ("Bb", "M")]
    for bar in range(16):
        root, kind = prog[bar % 4]
        notes = chord_notes(root, kind, 3)
        s.chord(pad, notes, bar * 4, 4, 0.55, cutoff=1100)
        s.play(bass, notes[0] - 12, bar * 4, 4, 0.35, cutoff=300)
        arp = [notes[0] + 12, notes[1] + 12, notes[2] + 12, notes[0] + 24]
        for i in range(8):
            s.play(bell, arp[[0, 1, 2, 3, 2, 1, 2, 3][i]], bar * 4 + i * 0.5, 1.5, 0.16, -0.4 + 0.8 * (i % 2))
    tune = ("G4:2 Eb5:1.5 D5:0.5 C5:4 Eb5:2 C5:1 Ab4:1 G4:4 "
            "Bb4:2 G5:1.5 F5:0.5 Eb5:4 D5:2 Bb4:1 C5:1 D5:4")
    s.melody(flute, tune, 32, 0.32, 0.1, breath=0.12)
    s.add(crash(), 0, 0.15)
    s.add(taiko(55, 2.0), 0, 0.35)
    s.add(taiko(55, 2.0), 32, 0.35)
    s.render("title")


# --- Nachtdorf (Bleach) -----------------------------------------------------

def village():
    """Night village: dark, driving rock in D minor, 150 BPM, 32 bars."""
    s = Song(150, 32)
    prog = ["D", "Bb", "C", "A"]  # 2 bars each, i-VI-VII-V
    for bar in range(32):
        root = prog[(bar // 2) % 4]
        r = midi(root + "2") if root in ("D", "C") else midi(root + "1")
        start = bar * 4
        # palm-muted chug with an accent on the 2-bar downbeat
        for i in range(8):
            b = start + i * 0.5
            if bar % 2 == 0 and i == 0:
                s.play(guitar, r + 12, b, 1.5, 0.55, -0.35, muted=False)
                s.play(guitar, r + 12, b, 1.5, 0.55, 0.35, muted=False)
                continue
            if bar % 2 == 0 and i in (1, 2):
                continue
            s.play(guitar, r + 12, b, 0.45, 0.42, -0.35)
            s.play(guitar, r + 12, b, 0.45, 0.42, 0.35)
            s.play(bass, r, b, 0.45, 0.55, cutoff=800, drive=1.5)
        kind = "M" if root == "A" else ("m" if root == "D" else "M")
        s.chord(pad, chord_notes(root, kind, 3), start, 4, 0.18, cutoff=900)
    # drums
    s.drum(kick, "X..xX...", 0, 32, 0.9)
    s.drum(snare, "..X...X.", 0, 32, 0.55, skip=(7, 15, 23, 31))
    s.drum(hat, "xxxxxxxx", 0, 32, 0.16, 0.3)
    for fill_bar in (7, 15, 23, 31):
        for i in range(8):
            s.add(snare(), fill_bar * 4 + i * 0.25 + 2, 0.35 + 0.05 * i)
        s.add(snare(), fill_bar * 4 + 1, 0.55)
    for b in (0, 8, 16, 24):
        s.add(crash(), b * 4, 0.22, 0.4)
    # hook: bell motif in A2, lead melody in B
    hook = "D5:1 A4:1 F5:1 E5:1 D5:2 r:2 Bb4:1 F5:1 D5:1 C5:1 Bb4:2 r:2 C5:1 G5:1 E5:1 D5:1 C5:2 r:2 E5:1 C#5:1 A4:1 C#5:1 E5:4"
    s.melody(bell, hook, 8 * 4, 0.28, -0.2, legato=1.5)
    tune1 = ("A4:1.5 D5:1.5 E5:1 F5:2 E5:1 D5:1 D5:1.5 C5:1.5 Bb4:1 F5:3 r:1 "
             "E5:1.5 F5:1.5 G5:1 A5:2 G5:1 E5:1 C#5:1.5 E5:1.5 A5:1 G5:1 F5:1 E5:1 C#5:1")
    tune2 = ("A4:1.5 D5:1.5 E5:1 F5:2 E5:1 D5:1 D5:1.5 C5:1.5 Bb4:1 F5:3 r:1 "
             "E5:1.5 F5:1.5 G5:1 A5:2 G5:1 E5:1 A5:3 G5:0.5 F5:0.5 E5:2 C#5:2")
    end = s.melody(lead, tune1, 16 * 4, 0.42, 0.1)
    s.melody(lead, tune2, end, 0.42, 0.1)
    s.melody(lead, tune1, 16 * 4, 0.14, -0.3, transpose=-12)
    s.melody(lead, tune2, end, 0.14, -0.3, transpose=-12)
    s.render("village")


def village_boss():
    """Arrancar commander: faster, gallop riffs, choir, D minor, 172 BPM."""
    s = Song(172, 16)
    prog = ["D", "D", "Bb", "A", "D", "D", "C", "A"]
    for bar in range(16):
        root = prog[bar % 8]
        r = midi(root + ("2" if root in ("D", "C") else "1"))
        start = bar * 4
        for beat in range(4):  # gallop: 8th + two 16ths
            for off, ln in ((0, 0.45), (0.5, 0.22), (0.75, 0.22)):
                s.play(guitar, r + 12, start + beat + off, ln, 0.4, -0.4)
                s.play(guitar, r + 12, start + beat + off, ln, 0.4, 0.4)
            s.play(bass, r, start + beat, 0.45, 0.5, cutoff=900, drive=2.0)
            s.play(bass, r, start + beat + 0.5, 0.45, 0.5, cutoff=900, drive=2.0)
        kind = "m" if root == "D" else "M"
        s.chord(choir, chord_notes(root, kind, 4), start, 4, 0.35)
    s.drum(kick, "XxXxXxXxXxXxXxXx", 0, 16, 0.5, step=0.25)
    s.drum(snare, "..X...X.", 0, 16, 0.6)
    s.drum(hat, "x.x.x.x.", 0, 16, 0.12, 0.3)
    for b in (0, 4, 8, 12):
        s.add(crash(), b * 4, 0.25, -0.3)
    tune = ("D5:0.5 E5:0.5 F5:0.5 A5:0.5 G5:1 F5:1 E5:0.5 F5:0.5 E5:0.5 D5:0.5 A4:2 "
            "Bb4:0.5 D5:0.5 F5:1 Bb5:2 A5:0.5 G5:0.5 F5:0.5 E5:0.5 C#5:2 E5:2 "
            "D6:1.5 C6:0.5 A5:1 F5:1 G5:1.5 F5:0.5 E5:1 D5:1 E5:0.5 F5:0.5 G5:0.5 A5:0.5 Bb5:2 "
            "A5:1 E5:1 C#5:1 E5:1 A5:4")
    s.melody(lead, tune, 32, 0.4, 0.15)
    s.melody(lead, tune, 32, 0.15, -0.2, transpose=-12)
    s.render("village_boss")


# --- Hafen im Nebel (One Piece) ---------------------------------------------

def harbor():
    """Foggy harbour: sea shanty in 6/8, A minor. One beat = one eighth."""
    s = Song(200, 24, beats_per_bar=6)
    prog = [("A", "m"), ("A", "m"), ("D", "m"), ("A", "m"), ("F", "M"), ("G", "M"), ("A", "m"), ("E", "M")]
    for bar in range(24):
        root, kind = prog[bar % 8]
        notes = chord_notes(root, kind, 3)
        start = bar * 6
        s.play(bass, notes[0] - 12, start, 2, 0.55, cutoff=500)
        s.play(bass, notes[2] - 12 if notes[2] - 12 > 38 else notes[2], start + 3, 2, 0.45, cutoff=500)
        for off in (1, 2, 4, 5):  # oom-pah-pah
            s.chord(accordion, [n + 12 for n in notes], start + off, 0.8, 0.5, spread=0.3)
        s.chord(pad, notes, start, 6, 0.15, cutoff=700)
    s.drum(kick, "X.....", 0, 24, 0.6, step=1.0)
    s.drum(snare, "...x..", 0, 24, 0.22, step=1.0)
    s.drum(shaker, "xxxxxx", 0, 24, 0.14, 0.4, step=1.0)
    s.add(drone(hz(45), s.sec(48)), 0, 0.5)
    s.add(drone(hz(45), s.sec(48)), 48, 0.5)
    s.add(drone(hz(45), s.sec(48)), 96, 0.5)
    for b in (0, 64, 96):  # ship bell in the fog
        s.play(bell, "A5", b, 6, 0.25, 0.5)
        s.play(bell, "A5", b + 3, 6, 0.18, 0.5)
    tune = ("E5:2 A5:1 A5:2 B5:1 C6:2 B5:1 A5:2 E5:1 F5:2 A5:1 D6:2 C6:1 B5:2 A5:1 E5:3 "
            "F5:2 G5:1 A5:2 C6:1 B5:2 A5:1 G5:2 D5:1 E5:2 C5:1 A4:2 B4:1 G#4:2 B4:1 E5:3")
    s.melody(fiddle, tune, 48, 0.4, 0.2)
    s.melody(flute, tune, 96, 0.35, -0.2, breath=0.1)
    s.melody(fiddle, tune, 96, 0.2, 0.3, transpose=-12)
    s.render("harbor")


def harbor_boss():
    """Marine vice admiral: marching 6/8, snare rolls, brass, A minor."""
    s = Song(240, 16, beats_per_bar=6)
    prog = [("A", "m"), ("F", "M"), ("G", "M"), ("E", "M")]
    for bar in range(16):
        root, kind = prog[bar % 4]
        notes = chord_notes(root, kind, 3)
        start = bar * 6
        for off in range(6):
            s.play(bass, notes[0] - 12, start + off, 0.9, 0.5, cutoff=700, drive=1.8)
        s.chord(brass, notes, start, 1.5, 0.6)
        s.chord(brass, notes, start + 3, 1.5, 0.5)
        s.chord(choir, [n + 12 for n in notes], start, 6, 0.3)
        s.add(taiko(60, 1.2), start, 0.7)
        s.add(taiko(75, 0.8), start + 3, 0.45)
    s.drum(snare, "xxXxxXxxXxxX", 0, 16, 0.3, 0.2, step=0.5)
    s.drum(kick, "X..X..", 0, 16, 0.6, step=1.0)
    for b in (0, 8):
        s.add(crash(), b * 6, 0.25)
    tune = ("A4:3 C5:2 E5:1 F5:3 E5:2 D5:1 D5:2 B4:1 G4:3 G#4:3 B4:3 "
            "A5:3 G5:2 E5:1 F5:3 A5:2 C6:1 B5:2 G5:1 D6:3 B5:3 G#5:3")
    s.melody(brass, tune, 24, 0.7, 0.15)
    s.melody(lead, tune, 48, 0.3, -0.15, transpose=12, bright=2500)
    s.melody(brass, tune, 48, 0.6, 0.15)
    s.render("harbor_boss")


# --- Wüstenfestung (Dragon Ball) --------------------------------------------

def desert():
    """Desert fortress: E phrygian dominant ostinato, then heroic brass. 160 BPM."""
    s = Song(160, 32)
    ost = "E2:0.5 E2:0.5 F2:0.5 E2:0.5 G#2:0.5 F2:0.5 E2:0.5 B1:0.5"
    for bar in range(16):
        s.melody(bass, ost, bar * 4, 0.6, cutoff=900, drive=1.4)
        s.chord(pad, [midi("E3"), midi("B3"), midi("E4")], bar * 4, 4, 0.16, cutoff=800)
    # darbuka groove
    for bar in range(32):
        st = bar * 4
        for b, hi in ((0, False), (1.5, False), (1, True), (2.5, True), (3, True), (3.5, True)):
            s.add(darbuka(high=hi), st + b, 0.4 if hi else 0.6, 0.25 if hi else -0.1)
    s.drum(kick, "X...x...", 4, 16, 0.6)
    s.drum(hat, "x.xxx.xx", 4, 32, 0.12, 0.35)
    motif = ("E5:0.5 F5:0.5 G#5:1 A5:0.5 G#5:0.5 F5:1 E5:2 r:2 "
             "E5:0.5 F5:0.5 G#5:1 B5:1 A5:0.5 G#5:0.5 F5:1 E5:0.5 F5:0.5 E5:2")
    for rep in range(3):
        s.melody(lead, motif, (4 + rep * 4) * 4, 0.33, 0.15, wave_="square", bright=2600)
        s.melody(flute, motif, (4 + rep * 4) * 4, 0.18, -0.25, transpose=-12, breath=0.25)
    # heroic part
    hero_prog = [("C", "M"), ("D", "M"), ("E", "M"), ("E", "M"), ("C", "M"), ("D", "M"), ("B", "M"), ("B", "M"),
                 ("A", "m"), ("B", "M"), ("C", "M"), ("D", "M"), ("E", "M"), ("E", "M"), ("E", "M"), ("E", "M")]
    for i, (root, kind) in enumerate(hero_prog):
        bar = 16 + i
        notes = chord_notes(root, kind, 3)
        for k in range(8):
            s.play(bass, notes[0] - 12, bar * 4 + k * 0.5, 0.45, 0.55, cutoff=1000, drive=1.5)
        s.chord(brass, notes, bar * 4, 0.9, 0.55)
        s.chord(brass, notes, bar * 4 + 1.5, 0.9, 0.45)
        s.chord(brass, notes, bar * 4 + 3, 0.9, 0.45)
        s.chord(pad, [n + 12 for n in notes], bar * 4, 4, 0.18)
    s.drum(kick, "X..xX...", 16, 32, 0.85)
    s.drum(snare, "..X...X.", 16, 32, 0.5)
    for b in (16, 24):
        s.add(crash(), b * 4, 0.25)
    s.add(hit(hz(midi("E3"))), 16 * 4, 0.5)
    hero = ("E5:1.5 G5:1.5 C6:1 D6:1.5 C6:1.5 A5:1 B5:4 r:2 G#5:1 A5:1 "
            "E5:1.5 G5:1.5 C6:1 D6:1.5 E6:1.5 F#6:1 D#6:4 r:4 "
            "C6:2 B5:1 A5:1 D#6:2 B5:2 E6:2 C6:2 F#6:2 D6:2 "
            "E6:4 B5:2 G#5:2 E5:4 r:4")
    s.melody(lead, hero, 64, 0.45, 0.1, bright=3800)
    s.melody(brass, hero, 64, 0.3, -0.15, transpose=-12)
    s.render("desert")


def desert_boss():
    """Saiyan warrior: fast power synths, E minor, 176 BPM."""
    s = Song(176, 16)
    prog = [("E", "m"), ("E", "m"), ("C", "M"), ("D", "M"), ("E", "m"), ("E", "m"), ("C", "M"), ("B", "M")]
    for bar in range(16):
        root, kind = prog[bar % 8]
        notes = chord_notes(root, kind, 3)
        for k in range(16):
            s.play(bass, notes[0] - 12 + (12 if k % 4 == 3 else 0), bar * 4 + k * 0.25, 0.22, 0.45, cutoff=1200, drive=2.5)
        for off in (0.5, 1.5, 2.5, 3.5):  # offbeat stabs
            s.chord(brass, [n + 12 for n in notes], bar * 4 + off, 0.4, 0.4)
        s.chord(choir, [n + 12 for n in notes], bar * 4, 4, 0.3)
    s.drum(kick, "X.x.X.x.X.x.X.xx", 0, 16, 0.8, step=0.25)
    s.drum(snare, "..X...X.", 0, 16, 0.6)
    s.drum(hat, "xxxxxxxx", 0, 16, 0.14, -0.3)
    for b in (0, 8):
        s.add(crash(), b * 4, 0.3)
        s.add(hit(hz(midi("E3"))), b * 4, 0.4)
    tune = ("B5:3 A5:0.5 B5:0.5 G5:2 E5:2 F#5:1 G5:1 A5:1 B5:1 E5:4 "
            "C6:3 B5:0.5 C6:0.5 D6:2 C6:1 B5:1 A5:2 F#5:2 D#5:4 "
            "B5:3 A5:0.5 B5:0.5 G5:2 E5:2 F#5:1 G5:1 A5:1 B5:1 E6:4 "
            "G6:2 F#6:2 E6:2 D6:2 C6:2 B5:2 D#6:2 F#6:2")
    s.melody(lead, tune, 0, 0.42, 0.15, bright=4000)
    s.melody(lead, tune, 0, 0.15, -0.25, transpose=-12)
    s.render("desert_boss")


# --- Waldtempel (Naruto) ----------------------------------------------------

def forest():
    """Forest temple: koto arpeggios, taiko, shakuhachi. A minor, 120 BPM."""
    s = Song(120, 32)
    prog = [("A", "m"), ("A", "m"), ("F", "M"), ("G", "M"), ("D", "m"), ("F", "M"), ("E", "sus"), ("E", "M")]
    for bar in range(32):
        root, kind = prog[bar % 8]
        notes = chord_notes(root, kind, 3)
        arp = [notes[0], notes[2], notes[0] + 12, notes[1] + 12, notes[2] + 12, notes[0] + 12, notes[2], notes[1] + 12]
        for k in range(8):
            s.play(pluck, arp[k] + 12, bar * 4 + k * 0.5, 2.0, 0.32, -0.3 + 0.6 * (k % 2), decay=2.0)
        s.play(bass, notes[0] - 12, bar * 4, 3.5, 0.45, cutoff=400)
        s.chord(pad, [n + 12 for n in notes], bar * 4, 4, 0.13, cutoff=900)
        s.add(taiko(58, 1.2), bar * 4, 0.6)
        if bar % 2 == 1:
            s.add(taiko(70, 0.7), bar * 4 + 2.5, 0.4)
            s.add(taiko(70, 0.7), bar * 4 + 3, 0.45)
    s.drum(kick, "X..x..X.", 8, 32, 0.55)
    s.drum(rim, "..x...x.", 8, 32, 0.4, 0.2)
    s.drum(shaker, "xxxxxxxx", 8, 32, 0.12, -0.35)
    riff = "A4:0.5 C5:0.5 D5:0.5 E5:1 D5:0.5 C5:0.5 A4:0.5"
    for bar in range(8, 16):
        s.melody(shamisen, riff, bar * 4, 0.25, 0.35, transpose=-12 if bar % 2 else 0)
    tune1 = ("E5:3 D5:0.5 E5:0.5 A5:4 G5:1.5 F5:1.5 E5:1 D5:4 "
             "F5:2 E5:1 D5:1 C5:2 A4:2 B4:3 C5:0.5 B4:0.5 E4:4")
    tune2 = ("E5:3 D5:0.5 E5:0.5 A5:4 C6:1.5 B5:1.5 G5:1 A5:4 "
             "F5:2 E5:1 D5:1 C5:2 D5:2 B4:2 G#4:2 E5:4")
    end = s.melody(flute, tune1, 64, 0.5, 0.1)
    s.melody(flute, tune2, end, 0.5, 0.1)
    s.add(crash(), 64, 0.15)
    s.render("forest")


def forest_boss():
    """Akatsuki ninja: dark 'in' scale, fast koto, taiko ensemble. 150 BPM."""
    s = Song(150, 16)
    # A "in" scale: A Bb D E F
    ost = ["A3", "Bb3", "E4", "A4", "F4", "E4", "Bb3", "D4"]
    for bar in range(16):
        tr = 0 if (bar // 4) % 2 == 0 else -2  # sinks to G for tension
        for k in range(16):
            s.play(pluck, midi(ost[k % 8]) + 12 + tr, bar * 4 + k * 0.25, 1.0, 0.25, -0.3 + 0.6 * (k % 2), decay=4.0, bright=1.1)
        for k in range(8):
            s.play(bass, midi("A1") + tr, bar * 4 + k * 0.5, 0.45, 0.5, cutoff=600, drive=2.5)
        s.chord(choir, [midi("A3") + tr, midi("E4") + tr, midi("Bb4") + tr], bar * 4, 4, 0.3)
        s.add(taiko(52, 1.2), bar * 4, 0.8)
        s.add(taiko(66, 0.8), bar * 4 + 1.5, 0.5)
        s.add(taiko(52, 1.2), bar * 4 + 2, 0.7)
        s.add(taiko(80, 0.5), bar * 4 + 3, 0.45)
        s.add(taiko(80, 0.5), bar * 4 + 3.5, 0.5)
    s.drum(snare, "..X...X.", 4, 16, 0.45)
    s.drum(hat, "x.xxx.xx", 4, 16, 0.12, 0.3)
    for b in (0, 8):
        s.add(crash(), b * 4, 0.25)
    tune = ("A5:3 Bb5:1 A5:2 E5:2 F5:3 E5:1 D5:4 "
            "E5:1 F5:1 A5:1 Bb5:1 D6:3 Bb5:1 A5:6 r:2")
    s.melody(flute, tune, 16, 0.5, 0.15, breath=0.3)
    s.melody(shamisen, tune, 48, 0.35, 0.2)
    s.melody(flute, tune, 48, 0.25, -0.2, transpose=12, breath=0.3)
    s.render("forest_boss")


# --- Himmelsriss (final region) ---------------------------------------------

def rift():
    """Sky rift: floating ruins, eerie bells over a slow pulse. C# phrygian, 104 BPM."""
    s = Song(104, 16)
    prog = ["C#", "D", "C#", "B", "C#", "D", "A", "G#"]
    for bar in range(16):
        root = prog[bar % 8]
        r = midi(root + "2")
        s.chord(pad, chord_notes(root, "m" if root in ("C#", "G#") else "M", 3), bar * 4, 4, 0.3, cutoff=1100)
        s.play(drone, r, bar * 4, 4, 0.25)
        for k in range(8):
            arp = chord_notes(root, "m" if root in ("C#", "G#") else "M", 5)
            s.play(bell, arp[k % 3] + (12 if k == 7 else 0), bar * 4 + k * 0.5, 0.5, 0.12, -0.5 + (k % 4) * 0.33)
        for k in range(4):
            s.play(bass, r, bar * 4 + k, 0.8, 0.4, cutoff=500)
    s.drum(kick, "X...X.x.", 4, 16, 0.45)
    s.drum(rim, "..x...x.", 4, 16, 0.2, 0.2)
    s.drum(hat, "xxxxxxxx", 8, 16, 0.08, -0.3)
    s.add(crash(), 16, 0.15)
    tune = ("C#5:3 D5:1 E5:2 D5:2 C#5:4 B4:2 A4:2 "
            "G#4:3 A4:1 B4:2 D5:2 C#5:8 "
            "E5:3 F#5:1 E5:2 D5:2 C#5:3 D5:1 B4:4 "
            "A4:2 B4:2 C#5:2 D5:2 C#5:8")
    s.melody(choir, tune, 16, 0.35, 0.1)
    s.melody(bell, tune, 48, 0.2, -0.2, transpose=12)
    s.render("rift")


def rift_boss():
    """Nihil, the void emperor: pounding taiko and choir, C# minor, 160 BPM."""
    s = Song(160, 16)
    prog = ["C#", "C#", "A", "B", "C#", "C#", "D", "G#"]
    for bar in range(16):
        root = prog[bar % 8]
        r = midi(root + "1")
        kind = "m" if root in ("C#", "G#") else "M"
        s.chord(choir, chord_notes(root, kind, 4), bar * 4, 4, 0.4)
        for k in range(8):
            s.play(bass, r + 12, bar * 4 + k * 0.5, 0.45, 0.5, cutoff=800, drive=2.5)
        for k in range(16):
            s.play(pluck, chord_notes(root, kind, 5)[k % 3], bar * 4 + k * 0.25, 0.25, 0.15, -0.4 + 0.8 * (k % 2), decay=5.0)
        s.add(taiko(50, 1.2), bar * 4, 0.8)
        s.add(taiko(70, 0.6), bar * 4 + 1.5, 0.5)
        s.add(taiko(50, 1.2), bar * 4 + 2, 0.7)
        s.add(taiko(84, 0.5), bar * 4 + 3.5, 0.5)
    s.drum(kick, "XxXxXxXx", 0, 16, 0.5)
    s.drum(snare, "..X...X.", 4, 16, 0.55)
    for b in (0, 4, 8, 12):
        s.add(crash(), b * 4, 0.25)
    tune = ("C#6:1 B5:1 G#5:1 E5:1 F#5:2 E5:2 D5:3 C#5:1 B4:4 "
            "C#5:1 E5:1 G#5:1 B5:1 C#6:3 D6:1 C#6:8 "
            "E6:2 D6:2 C#6:2 B5:2 A5:3 G#5:1 F#5:4 "
            "G#5:2 B5:2 D6:2 C#6:2 G#5:8")
    s.melody(lead, tune, 16, 0.38, 0.15)
    s.melody(brass, tune, 48, 0.3, -0.15, transpose=-12)
    s.render("rift_boss")


TRACKS = {
    "title": title,
    "village": village, "village_boss": village_boss,
    "harbor": harbor, "harbor_boss": harbor_boss,
    "desert": desert, "desert_boss": desert_boss,
    "forest": forest, "forest_boss": forest_boss,
    "rift": rift, "rift_boss": rift_boss,
}

if __name__ == "__main__":
    want = sys.argv[1:]
    for name, fn in TRACKS.items():
        if not want or any(w in name for w in want):
            fn()
