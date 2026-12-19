#!/usr/bin/env python3
"""Generate the game's synthesized sounds (drones, hums, phone sounds, stingers, music beds).

Run from the project root:  python3 tools/synth_sounds.py
Writes WAV files to assets/audio/synth/. Everything here is original and generated in code.
"""
import os
import wave

import numpy as np

SR = 44100
OUT = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "assets", "audio", "synth")
rng = np.random.default_rng(7)


def t(sec):
    return np.arange(int(SR * sec)) / SR


def write(name, x, stereo=False):
    os.makedirs(OUT, exist_ok=True)
    x = np.asarray(x, dtype=np.float64)
    peak = np.max(np.abs(x)) or 1.0
    x = x / peak * 0.89
    if stereo and x.ndim == 1:
        x = np.stack([x, x], axis=1)
    data = (x * 32767).astype(np.int16)
    with wave.open(os.path.join(OUT, name + ".wav"), "wb") as w:
        w.setnchannels(2 if data.ndim == 2 else 1)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes(data.tobytes())
    print("wrote", name)


def lowpass(x, cutoff):
    # Simple one-pole low-pass, applied twice for a gentler 12 dB/oct slope.
    a = np.exp(-2 * np.pi * cutoff / SR)
    for _ in range(2):
        y = np.empty_like(x)
        acc = 0.0
        for i in range(len(x)):
            acc = (1 - a) * x[i] + a * acc
            y[i] = acc
        x = y
    return x


def lowpass_fast(x, cutoff):
    # FFT brick-wall-ish low-pass with a soft knee; fine for noise beds.
    X = np.fft.rfft(x)
    f = np.fft.rfftfreq(len(x), 1 / SR)
    X *= 1 / (1 + (f / cutoff) ** 4)
    return np.fft.irfft(X, len(x))


def bandpass_fast(x, lo, hi):
    X = np.fft.rfft(x)
    f = np.fft.rfftfreq(len(x), 1 / SR)
    X *= (1 / (1 + (f / hi) ** 4)) * (1 - 1 / (1 + (f / lo) ** 4))
    return np.fft.irfft(X, len(x))


def loopable(x, fade=0.5):
    # Crossfade the tail into the head so the file loops without a click.
    n = int(SR * fade)
    head, tail = x[:n].copy(), x[-n:].copy()
    w = np.linspace(0, 1, n)
    x = x[:-n].copy()
    x[:n] = head * w + tail * (1 - w)
    return x


def env(n, a, d, s, r, sl=0.7):
    e = np.ones(n) * sl
    A, D, R = int(a * SR), int(d * SR), int(r * SR)
    e[:A] = np.linspace(0, 1, A)
    e[A:A + D] = np.linspace(1, sl, D)
    e[-R:] = np.linspace(sl, 0, R)
    return e


def reverb(x, sec=2.5, mix=0.35):
    # Exponentially decaying noise impulse response convolution.
    n = int(SR * sec)
    ir = rng.standard_normal(n) * np.exp(-np.linspace(0, 7, n))
    ir = lowpass_fast(ir, 5000)
    wet = np.convolve(x, ir)[: len(x) + n]
    dry = np.concatenate([x, np.zeros(len(wet) - len(x))])
    wet /= np.max(np.abs(wet)) or 1
    return dry * (1 - mix) + wet * mix * np.max(np.abs(x))


# ---------- beds and drones ----------
def drone(name, base, sec=24.0, detune=0.6, color=900, cluster=(1, 1.5, 2.0, 2.997)):
    tt = t(sec)
    x = np.zeros_like(tt)
    for k, ratio in enumerate(cluster):
        f = base * ratio
        lfo = 1 + 0.002 * np.sin(2 * np.pi * (0.05 + 0.02 * k) * tt)
        x += np.sin(2 * np.pi * f * lfo * tt) / (k + 1)
        x += np.sin(2 * np.pi * (f + detune) * tt) / (k + 1.5)
    noise = lowpass_fast(rng.standard_normal(len(tt)), color) * 0.25
    swell = 0.75 + 0.25 * np.sin(2 * np.pi * tt / sec)
    write(name, loopable((x * 0.6 + noise) * swell))


def aircon():
    tt = t(20)
    noise = lowpass_fast(rng.standard_normal(len(tt)), 700)
    hum = 0.15 * np.sin(2 * np.pi * 60 * tt) + 0.08 * np.sin(2 * np.pi * 120 * tt)
    write("hum_aircon", loopable(noise + hum))


def fluorescent():
    tt = t(10)
    x = sum(np.sin(2 * np.pi * 120 * h * tt) / h ** 1.3 for h in range(1, 12))
    x += 0.15 * bandpass_fast(rng.standard_normal(len(tt)), 3000, 8000)
    write("buzz_fluorescent", loopable(x))


def vending():
    tt = t(12)
    x = 0.5 * np.sin(2 * np.pi * 50 * tt) + 0.3 * np.sin(2 * np.pi * 100 * tt)
    x += 0.3 * lowpass_fast(rng.standard_normal(len(tt)), 300)
    x *= 0.8 + 0.2 * np.sin(2 * np.pi * 0.3 * tt)
    write("hum_vending", loopable(x))


def elevator_motor():
    tt = t(10)
    x = 0.6 * np.sin(2 * np.pi * 85 * tt) + 0.4 * lowpass_fast(rng.standard_normal(len(tt)), 400)
    x += 0.2 * np.sin(2 * np.pi * 340 * tt) * (0.5 + 0.5 * np.sin(2 * np.pi * 2.0 * tt))
    write("elevator_motor", loopable(x))


# ---------- one-shots ----------
def tick():
    tt = t(0.25)
    click = np.exp(-tt * 300) * rng.standard_normal(len(tt))
    thunk = np.sin(2 * np.pi * 90 * tt) * np.exp(-tt * 30)
    write("tick_relay", click * 0.6 + thunk)


def lights_on():
    # Fluorescent "ting-ting" start-up flicker.
    tt = t(0.9)
    x = np.zeros_like(tt)
    for start in (0.0, 0.12, 0.3):
        s = int(start * SR)
        seg = tt[: len(tt) - s]
        x[s:] += np.sin(2 * np.pi * 2400 * seg) * np.exp(-seg * 40) * 0.5
        x[s:] += rng.standard_normal(len(seg)) * np.exp(-seg * 80) * 0.3
    write("lights_on", x)


def vibrate():
    tt = t(1.4)
    buzz = np.sign(np.sin(2 * np.pi * 165 * tt)) * 0.5 + np.sin(2 * np.pi * 330 * tt) * 0.3
    gate = ((tt % 0.7) < 0.45).astype(float)
    gate = lowpass_fast(gate, 40)
    write("phone_vibrate", lowpass_fast(buzz, 1800) * gate)


def chime(name, notes, dur=0.18):
    out = []
    for f in notes:
        tt = t(dur * 2)
        s = (np.sin(2 * np.pi * f * tt) + 0.3 * np.sin(2 * np.pi * f * 2 * tt)) * np.exp(-tt * 9)
        out.append(s)
    x = np.zeros(int(SR * dur * (len(notes) + 1)))
    for i, s in enumerate(out):
        st = int(i * dur * SR)
        x[st:st + len(s)] += s[: len(x) - st]
    write(name, x)


def ringtone():
    seq = [659, 784, 988, 784, 659, 523, 659, 784]
    x = np.zeros(int(SR * 2.4))
    for i, f in enumerate(seq):
        tt = t(0.6)
        s = np.sin(2 * np.pi * f * tt) * np.exp(-tt * 7) + 0.5 * np.sin(2 * np.pi * f * 4 * tt) * np.exp(-tt * 20)
        st = int(i * 0.15 * SR)
        x[st:st + len(s)] += s[: len(x) - st]
    write("ringtone", x)


def shutter():
    tt = t(0.25)
    a = rng.standard_normal(len(tt)) * np.exp(-tt * 120)
    b = np.zeros_like(tt)
    b[int(0.07 * SR):] = rng.standard_normal(len(tt) - int(0.07 * SR)) * np.exp(-tt[: len(tt) - int(0.07 * SR)] * 90)
    write("camera_shutter", bandpass_fast(a + b * 0.8, 800, 9000))


def stinger():
    sec = 3.5
    tt = t(sec)
    boom = np.sin(2 * np.pi * 38 * tt * (1 - 0.3 * tt / sec)) * np.exp(-tt * 1.2)
    cluster = sum(np.sin(2 * np.pi * f * tt + rng.uniform(0, 6)) for f in (1244, 1318, 1396, 1480, 1567))
    screech = cluster * np.exp(-tt * 1.6) * (1 + 0.5 * np.sin(2 * np.pi * 7 * tt)) * 0.18
    hit = rng.standard_normal(len(tt)) * np.exp(-tt * 18) * 0.6
    write("stinger", reverb(boom + screech + lowpass_fast(hit, 2500), 3.0, 0.4))


def low_hit():
    tt = t(2.5)
    x = np.sin(2 * np.pi * 45 * tt * (1 - 0.25 * tt / 2.5)) * np.exp(-tt * 1.8)
    x += lowpass_fast(rng.standard_normal(len(tt)), 400) * np.exp(-tt * 6) * 0.5
    write("low_hit", reverb(x, 2.0, 0.3))


def riser():
    sec = 8.0
    tt = t(sec)
    f = 80 + 600 * (tt / sec) ** 2
    ph = 2 * np.pi * np.cumsum(f) / SR
    x = (np.sin(ph) + 0.6 * np.sin(ph * 1.06) + 0.4 * np.sin(ph * 1.5)) * (tt / sec) ** 1.5
    x += bandpass_fast(rng.standard_normal(len(tt)), 2000, 9000) * (tt / sec) ** 3 * 0.4
    write("riser", x)


def typing():
    x = np.zeros(int(SR * 3.0))
    pos = 0.05
    while pos < 2.9:
        st = int(pos * SR)
        n = int(0.04 * SR)
        k = rng.standard_normal(n) * np.exp(-np.arange(n) / SR * 160)
        k = bandpass_fast(k, 1500, 7000) * rng.uniform(0.5, 1.0)
        x[st:st + n] += k
        pos += rng.uniform(0.07, 0.2) + (0.35 if rng.random() < 0.08 else 0)
    write("typing", x)


def printer():
    sec = 6.0
    tt = t(sec)
    motor = np.sin(2 * np.pi * 220 * tt) * 0.3 + np.sin(2 * np.pi * 440 * tt) * 0.1
    motor *= (np.sin(2 * np.pi * 9 * tt) > 0) * 0.4 + 0.6
    paper = bandpass_fast(rng.standard_normal(len(tt)), 1500, 6000) * 0.35
    e = env(len(tt), 0.1, 0.1, 0, 0.3, 1.0)
    clunks = np.zeros_like(tt)
    for c in (0.3, 2.0, 3.7, 5.4):
        st = int(c * SR)
        n = int(0.12 * SR)
        clunks[st:st + n] += np.sin(2 * np.pi * 120 * np.arange(n) / SR) * np.exp(-np.arange(n) / SR * 40)
    write("printer", (motor + paper) * e + clunks)


def carpet_steps():
    for i in range(6):
        tt = t(0.35)
        x = lowpass_fast(rng.standard_normal(len(tt)), rng.uniform(350, 600)) * np.exp(-tt * rng.uniform(22, 30))
        x += np.sin(2 * np.pi * rng.uniform(70, 95) * tt) * np.exp(-tt * 40) * 0.6
        scuff = bandpass_fast(rng.standard_normal(len(tt)), 1200, 4000) * np.exp(-((tt - 0.05) ** 2) / 0.0006) * 0.15
        write(f"step_carpet_{i}", x + scuff)


def heels_hard():
    # Nora's work shoes on hard floors: a click plus body.
    for i in range(6):
        tt = t(0.4)
        click = bandpass_fast(rng.standard_normal(len(tt)), 2000, 9000) * np.exp(-tt * 90)
        body = np.sin(2 * np.pi * rng.uniform(140, 190) * tt) * np.exp(-tt * 35)
        write(f"step_hard_{i}", reverb(click * 0.9 + body * 0.6, 0.6, 0.25)[: len(tt) + int(0.3 * SR)])


def stalker_steps():
    # Heavy leather soles, slower decay.
    for i in range(6):
        tt = t(0.5)
        thud = np.sin(2 * np.pi * rng.uniform(60, 80) * tt) * np.exp(-tt * 18)
        slap = bandpass_fast(rng.standard_normal(len(tt)), 600, 3500) * np.exp(-tt * 45) * 0.7
        write(f"step_heavy_{i}", reverb(thud + slap, 0.8, 0.3)[: len(tt) + int(0.3 * SR)])


def music_box_bed(name, chords, sec_per=4.0, cutoff=1400, wobble=0.003):
    # Soft electric-piano pad, low-passed: elevator muzak / kitchenette radio.
    total = int(SR * sec_per * len(chords))
    x = np.zeros(total)
    for ci, chord in enumerate(chords):
        tt = t(sec_per + 1.0)
        st = int(ci * sec_per * SR)
        for f in chord:
            vib = 1 + wobble * np.sin(2 * np.pi * 0.7 * tt)
            s = np.sin(2 * np.pi * f * vib * tt) * np.exp(-tt * 0.6) + 0.25 * np.sin(2 * np.pi * 2 * f * tt) * np.exp(-tt * 2)
            end = min(total, st + len(s))
            x[st:end] += s[: end - st]
        # a gentle arpeggio on top
        for k, f in enumerate(chord):
            tt2 = t(0.8)
            s = np.sin(2 * np.pi * f * 2 * tt2) * np.exp(-tt2 * 5) * 0.35
            st2 = st + int((k + 0.5) * sec_per / (len(chord) + 1) * SR)
            end = min(total, st2 + len(s))
            x[st2:end] += s[: end - st2]
    x = lowpass_fast(x, cutoff)
    x += lowpass_fast(rng.standard_normal(total), 3000) * 0.015  # tape hiss
    write(name, loopable(x, 1.0))


# ---------- Chapter 2: the street ----------
def city_amb():
    # Distant traffic: low rumble with slow swells, plus a far-off hiss of wet tyres.
    sec = 30.0
    tt = t(sec)
    rumble = lowpass_fast(rng.standard_normal(len(tt)), 140) * (0.8 + 0.2 * np.sin(2 * np.pi * tt / 10.0))
    hiss = bandpass_fast(rng.standard_normal(len(tt)), 900, 4000) * 0.06
    swell = np.zeros_like(tt)
    for c in rng.uniform(1, sec - 4, 6):
        swell += np.exp(-((tt - c) / 1.6) ** 2)
    hiss *= 0.4 + swell
    write("city_amb", loopable(rumble + hiss, 1.5))


def car_pass(name="car_pass", sec=4.5, engine=70.0, hiss_amt=1.0, rumble_amt=0.6):
    # A car passes on a wet road: tyre hiss swells and falls, engine tone drops in pitch (Doppler).
    tt = t(sec)
    mid = sec * 0.45
    near = np.exp(-((tt - mid) / (sec * 0.18)) ** 2)
    hiss = bandpass_fast(rng.standard_normal(len(tt)), 700, 7000) * near * hiss_amt
    f = engine * (1.08 - 0.16 / (1 + np.exp(-(tt - mid) * 4)))
    ph = 2 * np.pi * np.cumsum(f) / SR
    eng = (np.sin(ph) + 0.5 * np.sin(2 * ph) + 0.3 * np.sin(3 * ph)) * near * rumble_amt
    write(name, lowpass_fast(hiss * 0.5 + eng * 0.35, 6000))


def siren_far():
    sec = 9.0
    tt = t(sec)
    f = 850 + 250 * np.sin(2 * np.pi * tt / 2.2)
    ph = 2 * np.pi * np.cumsum(f) / SR
    x = (np.sin(ph) + 0.3 * np.sin(2 * ph)) * env(len(tt), 1.5, 1.0, 1.0, 3.0, 1.0)
    write("siren_far", reverb(lowpass_fast(x, 1500) * 0.4, 3.5, 0.6)[: len(tt)])


def rain_roof():
    # Rain on corrugated metal: dense small ticks with a metallic ring.
    sec = 16.0
    n = int(SR * sec)
    x = np.zeros(n)
    for st in rng.integers(0, n - 2000, 9000):
        k = rng.uniform(0.2, 1.0)
        L = 600
        tt = np.arange(L) / SR
        x[st:st + L] += k * np.sin(2 * np.pi * rng.uniform(1800, 4200) * tt) * np.exp(-tt * 300)
    x = bandpass_fast(x, 800, 7000) + lowpass_fast(rng.standard_normal(n), 2500) * 0.08
    write("rain_roof", loopable(x, 1.0))


def shutter_roll():
    # A roller shutter comes down: fast rattle of slats, then a slam.
    sec = 2.6
    tt = t(sec)
    x = np.zeros_like(tt)
    rate = 38.0
    pos = 0.0
    while pos < 2.0:
        st = int(pos * SR)
        L = int(0.03 * SR)
        k = np.arange(L) / SR
        x[st:st + L] += np.sin(2 * np.pi * rng.uniform(900, 1600) * k) * np.exp(-k * 160) * rng.uniform(0.5, 1.0)
        pos += 1.0 / rate * rng.uniform(0.8, 1.2)
    st = int(2.05 * SR)
    k = np.arange(len(tt) - st) / SR
    x[st:] += (np.sin(2 * np.pi * 95 * k) * 1.5 + rng.standard_normal(len(k)) * 0.8) * np.exp(-k * 12)
    write("shutter_roll", reverb(bandpass_fast(x, 120, 6000), 0.8, 0.25)[: len(tt)])


def chain_rattle():
    sec = 1.2
    tt = t(sec)
    x = np.zeros_like(tt)
    for p in np.sort(rng.uniform(0, 0.8, 14)):
        st = int(p * SR)
        k = np.arange(len(tt) - st) / SR
        x[st:] += np.sin(2 * np.pi * rng.uniform(2500, 5200) * k) * np.exp(-k * 70) * rng.uniform(0.3, 1.0)
    write("chain_rattle", x)


def fence_rattle():
    sec = 1.6
    tt = t(sec)
    buzz = bandpass_fast(rng.standard_normal(len(tt)), 1200, 6000) * (0.5 + 0.5 * np.sin(2 * np.pi * 18 * tt)) ** 2
    write("fence_rattle", buzz * np.exp(-tt * 2.2))


def plank_fall():
    # A stack of scaffold planks topples: several hollow wooden knocks.
    sec = 2.0
    tt = t(sec)
    x = np.zeros_like(tt)
    for p in [0.0, 0.12, 0.2, 0.33, 0.41, 0.6, 0.78]:
        st = int(p * SR)
        k = np.arange(len(tt) - st) / SR
        f = rng.uniform(160, 320)
        x[st:] += (np.sin(2 * np.pi * f * k) + 0.6 * np.sin(2 * np.pi * f * 2.3 * k)) * np.exp(-k * 22) * rng.uniform(0.5, 1.0)
        x[st:] += lowpass_fast(rng.standard_normal(len(k)), 3000) * np.exp(-k * 60) * 0.5
    write("plank_fall", reverb(x, 1.0, 0.3)[: len(tt)])


def rat_squeak():
    sec = 0.9
    tt = t(sec)
    x = np.zeros_like(tt)
    for p in [0.05, 0.2, 0.31, 0.55]:
        st = int(p * SR)
        L = int(0.07 * SR)
        k = np.arange(L) / SR
        f = 3800 + 900 * np.sin(2 * np.pi * 30 * k)
        x[st:st + L] += np.sin(2 * np.pi * np.cumsum(f) / SR) * np.sin(np.pi * k / k[-1])
    write("rat_squeak", x)


def wet_steps():
    # Nora on wet pavement: heel click plus a small splash.
    for i in range(6):
        tt = t(0.45)
        click = bandpass_fast(rng.standard_normal(len(tt)), 1500, 8000) * np.exp(-tt * 80)
        body = np.sin(2 * np.pi * rng.uniform(120, 170) * tt) * np.exp(-tt * 35)
        splash = bandpass_fast(rng.standard_normal(len(tt)), 1500, 9000) * np.exp(-((tt - 0.03) / 0.04) ** 2) * 0.7
        write(f"step_wet_{i}", reverb(click * 0.8 + body * 0.5 + splash, 0.5, 0.2)[: len(tt) + int(0.25 * SR)])


def chase_pulse():
    # Chase music: a driving low pulse with a dissonant string ostinato, 132 bpm.
    beat = 60 / 132
    bars = 4
    sec = beat * 4 * bars
    tt = t(sec)
    x = np.zeros_like(tt)
    for b in range(int(4 * bars)):
        st = int(b * beat * SR)
        k = np.arange(int(0.5 * SR)) / SR
        kick = np.sin(2 * np.pi * 50 * k * (1 - 0.5 * k)) * np.exp(-k * 9)
        end = min(len(x), st + len(k))
        x[st:end] += kick[: end - st] * (1.0 if b % 4 == 0 else 0.7)
    notes = [hz(n) for n in (40, 41, 40, 43, 40, 41, 46, 45)]
    for i in range(int(8 * bars)):
        st = int(i * beat / 2 * SR)
        k = np.arange(int(beat / 2 * SR)) / SR
        f = notes[i % len(notes)] * 2
        saw = sum(np.sin(2 * np.pi * f * h * k) / h for h in range(1, 8))
        end = min(len(x), st + len(k))
        x[st:end] += (saw * np.exp(-k * 3) * 0.25)[: end - st]
    x += drone_layer(tt, 82.4) * 0.25
    write("chase_pulse", lowpass_fast(x, 4000))


def drone_layer(tt, base):
    return sum(np.sin(2 * np.pi * base * r * tt) / (i + 1) for i, r in enumerate((1, 1.059, 1.5)))


def engine_loop(name, engine, hiss_amt, rumble_amt):
    # A steady vehicle sound for a moving 3D source: wet tyre hiss plus engine harmonics.
    sec = 6.0
    tt = t(sec)
    hiss = bandpass_fast(rng.standard_normal(len(tt)), 600, 6500) * hiss_amt
    f = engine * (1 + 0.01 * np.sin(2 * np.pi * 0.5 * tt))
    ph = 2 * np.pi * np.cumsum(f) / SR
    eng = (np.sin(ph) + 0.5 * np.sin(2 * ph) + 0.3 * np.sin(3 * ph) + 0.15 * np.sin(5 * ph)) * rumble_amt
    write(name, loopable(hiss * 0.5 + eng * 0.35, 0.8))


def street():
    city_amb()
    car_pass()
    car_pass("bus_pass", 7.0, 45.0, 0.8, 1.2)
    engine_loop("car_loop", 70.0, 1.0, 0.5)
    engine_loop("bus_loop", 45.0, 0.8, 1.2)
    siren_far()
    rain_roof()
    shutter_roll()
    chain_rattle()
    fence_rattle()
    plank_fall()
    rat_squeak()
    wet_steps()
    chase_pulse()
    chime("shop_bell", [1318.5, 1046.5], 0.25)


def hz(n):
    return 440 * 2 ** ((n - 69) / 12)


def main():
    drone("drone_office", 55.0, color=700)
    drone("drone_dread", 41.2, detune=1.3, color=500, cluster=(1, 1.059, 1.5, 2.12))
    drone("drone_high", 220.0, detune=2.1, color=2500, cluster=(1, 1.059, 1.414, 1.888))
    aircon()
    fluorescent()
    vending()
    elevator_motor()
    tick()
    lights_on()
    vibrate()
    chime("msg_in", [1046.5, 1318.5])
    chime("msg_out", [880, 1174.7], 0.12)
    ringtone()
    shutter()
    stinger()
    low_hit()
    riser()
    typing()
    printer()
    carpet_steps()
    heels_hard()
    stalker_steps()
    # Elevator muzak: a cheerful I-vi-IV-V in C, slightly detuned.
    c = lambda *ns: [hz(n) for n in ns]
    music_box_bed("muzak", [c(60, 64, 67, 72), c(57, 60, 64, 69), c(53, 57, 60, 65), c(55, 59, 62, 67)], 3.0, 1800, 0.004)
    # Kitchenette radio: warm, slow jazz-ish chords, more muffled.
    music_box_bed("radio", [c(50, 57, 60, 65), c(55, 59, 62, 65), c(48, 55, 59, 64), c(45, 52, 55, 60)], 4.0, 1100, 0.006)
    # Home (Chapter 4) warm bed, used later.
    music_box_bed("home_warm", [c(48, 55, 64), c(53, 57, 64), c(45, 52, 60), c(43, 50, 59)], 6.0, 900, 0.002)


if __name__ == "__main__":
    import sys
    if "street" in sys.argv[1:]:
        street()
    else:
        main()
        street()
