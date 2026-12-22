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



# ---------- Chapter 3: the subway ----------
def _clacks(tt, period, strength=1.0, jitter=0.02):
    # Wheels over rail joints: a double knock per bogie, every `period` seconds.
    x = np.zeros_like(tt)
    k = 0.0
    while k < tt[-1]:
        for off in (0.0, 0.11):
            c = k + off + rng.uniform(-jitter, jitter)
            idx = (tt >= c) & (tt < c + 0.12)
            ts = tt[idx] - c
            x[idx] += np.sin(2 * np.pi * 90 * ts) * np.exp(-ts * 45) * strength
            x[idx] += rng.standard_normal(idx.sum()) * np.exp(-ts * 70) * 0.5 * strength
        k += period
    return x


def train_ride():
    # Inside a moving carriage: deep rumble, motor whine, rail joints, a faint flange squeal.
    sec = 12.0
    tt = t(sec)
    rumble = lowpass_fast(rng.standard_normal(len(tt)), 110) * 1.6
    body = bandpass_fast(rng.standard_normal(len(tt)), 150, 900) * 0.25 * (1 + 0.15 * np.sin(2 * np.pi * tt / 3.0))
    ph = 2 * np.pi * np.cumsum(340 + 6 * np.sin(2 * np.pi * tt / 5.0)) / SR
    whine = (np.sin(ph) + 0.3 * np.sin(2 * ph)) * 0.025
    squeal = np.sin(2 * np.pi * 2650 * tt) * 0.01 * np.clip(np.sin(2 * np.pi * tt / 6.0), 0, 1) ** 4
    clack = lowpass_fast(_clacks(tt, 1.5, 0.7), 2500)
    write("train_ride", loopable(rumble + body + whine + squeal + clack, 1.0))


def train_arrive():
    # A train pulls in: the roar grows out of the tunnel, brakes squeal, then a long air hiss.
    sec = 13.0
    tt = t(sec)
    near = np.clip(tt / 6.0, 0, 1) ** 2 * np.exp(-np.clip(tt - 8.5, 0, None) * 1.2)
    roar = (lowpass_fast(rng.standard_normal(len(tt)), 220) * 1.4 + bandpass_fast(rng.standard_normal(len(tt)), 300, 2500) * 0.35) * near
    slow = np.clip(1.0 - (tt - 4.0) / 5.0, 0.15, 1.0)
    clack = np.zeros_like(tt)
    c = 0.5
    while c < 9.0:
        sp = float(np.interp(c, tt, slow))
        idx = (tt >= c) & (tt < c + 0.1)
        ts = tt[idx] - c
        clack[idx] += np.sin(2 * np.pi * 85 * ts) * np.exp(-ts * 40) * float(np.interp(c, tt, near))
        c += 0.55 / sp
    sq_env = np.exp(-((tt - 7.2) / 1.3) ** 2)
    squeal = (np.sin(2 * np.pi * (2400 - 150 * (tt - 6)) * tt) + 0.4 * np.sin(2 * np.pi * 3870 * tt)) * sq_env * 0.12
    hiss = bandpass_fast(rng.standard_normal(len(tt)), 2500, 9000) * np.exp(-((tt - 10.3) / 0.8) ** 2) * 0.35
    write("train_arrive", reverb(roar + clack * 0.8 + squeal + hiss, 2.5, 0.3)[: len(tt)])


def train_depart():
    # Doors shut, motors spin up, the train slides away into the tunnel.
    sec = 11.0
    tt = t(sec)
    go = np.clip(tt / 4.0, 0, 1)
    away = np.exp(-np.clip(tt - 4.0, 0, None) * 0.45)
    f = 120 + 320 * go ** 1.5
    ph = 2 * np.pi * np.cumsum(f) / SR
    whine = (np.sin(ph) + 0.4 * np.sin(2 * ph)) * 0.08 * away
    roar = lowpass_fast(rng.standard_normal(len(tt)), 200) * (0.4 + go) * away
    clack = np.zeros_like(tt)
    c = 1.0
    while c < sec - 0.2:
        sp = 0.3 + 0.7 * float(np.interp(c, tt, go))
        idx = (tt >= c) & (tt < c + 0.1)
        ts = tt[idx] - c
        clack[idx] += np.sin(2 * np.pi * 85 * ts) * np.exp(-ts * 40) * float(np.interp(c, tt, away))
        c += 0.5 / sp
    write("train_depart", reverb(roar + whine + clack * 0.7, 2.5, 0.3)[: len(tt)])


def tunnel_wind():
    # Air pushed ahead of a train, or just the draught of a deep station.
    sec = 16.0
    tt = t(sec)
    x = lowpass_fast(rng.standard_normal(len(tt)), 400) * (0.6 + 0.4 * np.sin(2 * np.pi * tt / 8.0) ** 2)
    x += bandpass_fast(rng.standard_normal(len(tt)), 500, 1600) * 0.05
    write("tunnel_wind", loopable(x, 2.0))


def station_amb():
    # A deep, empty station: long reverberant room tone, the odd distant rumble.
    sec = 30.0
    tt = t(sec)
    x = lowpass_fast(rng.standard_normal(len(tt)), 90) * 0.7
    for c in rng.uniform(2, sec - 6, 3):
        x += lowpass_fast(rng.standard_normal(len(tt)), 160) * np.exp(-((tt - c) / 2.2) ** 2) * 1.2
    x += bandpass_fast(rng.standard_normal(len(tt)), 2000, 6000) * 0.01
    write("station_amb", loopable(x, 2.0))


def escalator_hum():
    sec = 6.0
    tt = t(sec)
    x = np.sin(2 * np.pi * 100 * tt) * 0.15 + np.sin(2 * np.pi * 200 * tt) * 0.05
    x += lowpass_fast(rng.standard_normal(len(tt)), 300) * 0.4
    tick = np.zeros_like(tt)
    for c in np.arange(0.2, sec, 0.75):
        idx = (tt >= c) & (tt < c + 0.04)
        tick[idx] = rng.standard_normal(idx.sum()) * np.exp(-(tt[idx] - c) * 120)
    write("escalator_hum", loopable(x + bandpass_fast(tick, 1500, 6000) * 0.4, 0.5))


def door_chime():
    # Three falling notes before the doors close (an original pattern).
    out = np.zeros(int(SR * 1.4))
    for i, f in enumerate((hz(76), hz(72), hz(67))):
        tt = t(0.9)
        s = (np.sin(2 * np.pi * f * tt) + 0.25 * np.sin(2 * np.pi * f * 3 * tt)) * np.exp(-tt * 4.5)
        st = int(i * 0.28 * SR)
        out[st:st + len(s)] += s[: len(out) - st]
    write("door_chime", reverb(out, 1.4, 0.25)[: len(out)])


def door_slide():
    # Pneumatic hiss, the doors run, a rubber thump.
    tt = t(1.6)
    hiss = bandpass_fast(rng.standard_normal(len(tt)), 1800, 8000) * np.exp(-tt * 3.5) * 0.5
    run = lowpass_fast(rng.standard_normal(len(tt)), 500) * np.exp(-((tt - 0.5) / 0.3) ** 2)
    thump_t = np.clip(tt - 0.95, 0, None)
    thump = np.sin(2 * np.pi * 70 * thump_t) * np.exp(-thump_t * 25) * (tt > 0.95) * 1.5
    write("door_slide", hiss + run + thump)


def pa_crackle():
    # The broken announcement system: a voice-shaped murmur drowned in crackle. Unreadable on purpose.
    sec = 4.0
    tt = t(sec)
    syl = np.clip(np.sin(2 * np.pi * 3.3 * tt + 2 * np.sin(2 * np.pi * 0.7 * tt)), 0, 1)
    f0 = 140 + 25 * np.sin(2 * np.pi * 0.9 * tt)
    ph = 2 * np.pi * np.cumsum(f0) / SR
    voice = sum(np.sin(k * ph) / k for k in range(1, 12))
    voice = bandpass_fast(voice * syl, 400, 2500)
    crack = (rng.random(len(tt)) < 0.004) * rng.standard_normal(len(tt)) * 6.0
    hiss = bandpass_fast(rng.standard_normal(len(tt)), 1000, 5000) * 0.3
    x = np.clip((voice * 0.8 + hiss + crack) * 2.5, -1, 1)
    x *= env(len(tt), 0.05, 0.1, 3.7, 0.15, 1.0)
    write("pa_crackle", bandpass_fast(x, 350, 3500))


def flicker_pop():
    # Car lights cutting out: an electrical snap and a dying buzz.
    tt = t(0.9)
    snap = rng.standard_normal(len(tt)) * np.exp(-tt * 60)
    buzz = np.sign(np.sin(2 * np.pi * 100 * tt)) * 0.25 * np.exp(-tt * 4) * (rng.random(len(tt)) < 0.6)
    write("flicker_pop", bandpass_fast(snap + buzz, 200, 7000))


def turnstile():
    tt = t(0.6)
    beep = np.sin(2 * np.pi * 1760 * tt) * (tt < 0.12) * 0.5
    ct = np.clip(tt - 0.18, 0, None)
    clunk = (np.sin(2 * np.pi * 120 * ct) + rng.standard_normal(len(tt)) * 0.4) * np.exp(-ct * 30) * (tt > 0.18)
    write("turnstile", beep + lowpass_fast(clunk, 3000))


def turnstile_deny():
    tt = t(0.5)
    write("turnstile_deny", np.sign(np.sin(2 * np.pi * 330 * tt)) * 0.3 * (((tt < 0.15) | ((tt > 0.22) & (tt < 0.37)))))


def subway():
    train_ride()
    train_arrive()
    train_depart()
    tunnel_wind()
    station_amb()
    escalator_hum()
    door_chime()
    door_slide()
    pa_crackle()
    flicker_pop()
    turnstile()
    turnstile_deny()


# ---------- Chapter 4: home ----------
def _ring(tt, start, freqs, decay, amp=1.0):
    # A struck metal object: a few inharmonic partials from `start`.
    k = np.clip(tt - start, 0, None)
    on = tt >= start
    return sum(np.sin(2 * np.pi * f * k) * np.exp(-k * decay * (1 + i * 0.4)) for i, f in enumerate(freqs)) * on * amp


def fuse_thunk():
    # The power dies: a heavy breaker clunk, then the fridge/mains hum sagging away to nothing.
    tt = t(2.6)
    ct = tt
    clunk = (np.sin(2 * np.pi * 75 * ct) * 1.4 + lowpass_fast(rng.standard_normal(len(tt)), 2500) * 0.8) * np.exp(-ct * 28)
    click = bandpass_fast(rng.standard_normal(len(tt)), 2000, 9000) * np.exp(-tt * 300) * 0.8
    f = 50 * (1 - 0.55 * np.clip(tt / 2.2, 0, 1))
    ph = 2 * np.pi * np.cumsum(f) / SR
    hum = (np.sin(ph) + 0.5 * np.sin(2 * ph) + 0.25 * np.sin(3 * ph)) * 0.35 * np.clip(1 - tt / 2.3, 0, 1) ** 1.5
    write("fuse_thunk", reverb(clunk + click + hum, 0.6, 0.2)[: len(tt)])


def kettle_tick():
    # A kettle cooling: small dry metallic ticks, irregular.
    tt = t(4.0)
    x = np.zeros_like(tt)
    for p in np.sort(rng.uniform(0.05, 3.6, 9)):
        x += _ring(tt, p, [rng.uniform(3000, 4800), rng.uniform(6200, 7900)], 260, rng.uniform(0.3, 1.0))
    write("kettle_tick", x)


def shower_drip():
    # Slow drips into a wet tub, with the bathroom's short reverb. Loops.
    sec = 9.0
    tt = t(sec)
    x = np.zeros_like(tt)
    for p in np.sort(rng.uniform(0.1, sec - 0.6, 14)):
        k = np.clip(tt - p, 0, None)
        f = rng.uniform(900, 1600) * (1 + 0.8 * np.exp(-k * 40))
        ph = 2 * np.pi * np.cumsum(f) / SR
        x += np.sin(ph) * np.exp(-k * 55) * (tt >= p) * rng.uniform(0.4, 1.0)
    write("shower_drip", loopable(reverb(x, 0.9, 0.35)[: len(tt)], 0.3))


def _babble(tt, f0, rate, seed_shift):
    syl = np.clip(np.sin(2 * np.pi * rate * tt + 2.4 * np.sin(2 * np.pi * (0.5 + seed_shift) * tt)), 0, 1) ** 0.7
    f = f0 * (1 + 0.18 * np.sin(2 * np.pi * (0.8 + seed_shift) * tt) + 0.06 * np.sin(2 * np.pi * 5.1 * tt))
    ph = 2 * np.pi * np.cumsum(f) / SR
    v = sum(np.sin(k * ph) / k for k in range(1, 14))
    return bandpass_fast(v * syl, 250, 3000)


def tv_murmur():
    # A television heard through a flat door: two voices taking turns, a studio laugh, all muffled.
    sec = 14.0
    tt = t(sec)
    turn = (np.sin(2 * np.pi * tt / 7.0) > 0).astype(float)
    turn = lowpass_fast(turn, 3)
    a = _babble(tt, 120, 3.1, 0.13) * turn
    b = _babble(tt, 205, 3.7, 0.29) * (1 - turn)
    laugh_env = np.exp(-((tt - 9.6) / 0.6) ** 2)
    laugh = bandpass_fast(rng.standard_normal(len(tt)), 300, 2500) * laugh_env * (0.6 + 0.4 * np.sin(2 * np.pi * 7 * tt))
    x = lowpass_fast(a + b + laugh * 0.8, 650) + lowpass_fast(rng.standard_normal(len(tt)), 200) * 0.05
    write("tv_murmur", loopable(x, 0.6))


def police_radio():
    # Squelch, a clipped dispatcher voice you can't make out, squelch.
    tt = t(2.6)
    sq = bandpass_fast(rng.standard_normal(len(tt)), 1500, 6000)
    squelch = sq * ((tt < 0.12) | ((tt > 2.35) & (tt < 2.5))) * 0.8
    voice = _babble(tt, 150, 4.2, 0.41) * ((tt > 0.15) & (tt < 2.3))
    hiss = bandpass_fast(rng.standard_normal(len(tt)), 800, 4000) * 0.15 * ((tt > 0.12) & (tt < 2.35))
    x = np.clip((voice * 1.4 + hiss) * 3.0, -1, 1) + squelch
    write("police_radio", bandpass_fast(x, 300, 3200))


def door_chain():
    # A door chain slid out of its track and dropped: a short scrape, then the links clinking.
    tt = t(1.1)
    scrape = bandpass_fast(rng.standard_normal(len(tt)), 2500, 7000) * np.exp(-((tt - 0.18) / 0.12) ** 2) * 0.6
    x = scrape.copy()
    for p in np.sort(rng.uniform(0.3, 0.75, 10)):
        x += _ring(tt, p, [rng.uniform(2800, 5200)], 90, rng.uniform(0.3, 0.9))
    write("door_chain", x)


def deadbolt():
    # A heavy deadbolt turned: a click of the thumb-turn, the bolt sliding, a solid clack.
    tt = t(0.7)
    click = bandpass_fast(rng.standard_normal(len(tt)), 2000, 8000) * np.exp(-tt * 200) * 0.6
    slide = lowpass_fast(rng.standard_normal(len(tt)), 1800) * np.exp(-((tt - 0.2) / 0.07) ** 2) * 0.5
    clack = _ring(tt, 0.32, [420, 1130, 2650], 45, 1.2) + lowpass_fast(rng.standard_normal(len(tt)), 3000) * np.exp(-np.clip(tt - 0.32, 0, None) * 80) * (tt > 0.32)
    write("deadbolt", click + slide + clack)


def sliding_door():
    # A stiff balcony door dragged along a gritty track: stick-slip judder, then it frees and bumps.
    tt = t(2.2)
    judder = (0.5 + 0.5 * np.sign(np.sin(2 * np.pi * (14 + 6 * np.sin(2 * np.pi * 0.9 * tt)) * tt)))
    grit = lowpass_fast(rng.standard_normal(len(tt)), 1400) * judder
    body = np.exp(-((tt - 0.9) / 0.6) ** 2)
    thud_t = np.clip(tt - 1.75, 0, None)
    thud = (np.sin(2 * np.pi * 85 * thud_t) * 1.3 + lowpass_fast(rng.standard_normal(len(tt)), 900) * 0.6) * np.exp(-thud_t * 18) * (tt > 1.75)
    write("sliding_door", reverb(grit * body + thud, 0.4, 0.15)[: len(tt)])


def fire_escape_step():
    # A foot on an iron fire-escape grate: a dull clang that rings a little.
    tt = t(0.8)
    hit = lowpass_fast(rng.standard_normal(len(tt)), 2500) * np.exp(-tt * 60) * 0.8
    ring = _ring(tt, 0.0, [187, 433, 811, 1370], 14, 0.6)
    write("fire_escape_step", reverb(hit + ring, 0.8, 0.25)[: len(tt)])


def home():
    fuse_thunk()
    kettle_tick()
    shower_drip()
    tv_murmur()
    police_radio()
    door_chain()
    deadbolt()
    sliding_door()
    fire_escape_step()


# ---------- Chapter 4: the scare pass ----------
# A separate generator (its own seed) so adding these never changes the sounds above.
_srng = np.random.default_rng(4404)


def bare_steps():
    # His bare feet on the oak floor: a soft heel thud, the pad, and a tacky peel as the sole lifts.
    for i in range(6):
        tt = t(0.5)
        thud = np.sin(2 * np.pi * _srng.uniform(52, 70) * tt) * np.exp(-tt * 26)
        pad = lowpass_fast(_srng.standard_normal(len(tt)), _srng.uniform(320, 480)) * np.exp(-tt * 34) * 0.9
        p0 = _srng.uniform(0.09, 0.14)
        k = np.clip(tt - p0, 0, None)
        clicks = (_srng.random(len(tt)) < 0.035).astype(float) * _srng.uniform(0.4, 1.0, len(tt))
        peel_env = np.clip(k / 0.025, 0, 1) * np.exp(-k * 38) * (tt >= p0)
        peel = bandpass_fast(clicks + _srng.standard_normal(len(tt)) * 0.15, 1400, 5500) * peel_env * 0.55
        wood = _ring(tt, 0.0, [_srng.uniform(210, 250), _srng.uniform(390, 430)], 30, 0.12)
        x = thud * 0.8 + pad + peel + wood
        write(f"bare_step_{i}", reverb(x, 0.4, 0.14)[: len(tt)])


def breath_slow():
    # Slow, calm breathing through the nose, right behind you: a long inhale, a held beat, out.
    sec = 4.4
    tt = t(sec)
    n = _srng.standard_normal(len(tt))
    inh = np.clip(np.sin(np.pi * np.clip(tt / 1.6, 0, 1)), 0, 1) ** 2 * (tt < 1.6)
    exh_t = np.clip((tt - 2.0) / 2.0, 0, 1)
    exh = np.clip(np.sin(np.pi * exh_t), 0, 1) ** 1.6 * ((tt > 2.0) & (tt < 4.0))
    x = bandpass_fast(n, 600, 2600) * inh * 0.55 + bandpass_fast(n, 260, 1500) * exh * 0.9
    x += lowpass_fast(n, 180) * exh * 0.25
    write("breath_slow", x)


def keys_drop():
    # A bunch of keys hitting a carpeted corridor floor: a jangle, a small bounce, a dull pat.
    tt = t(1.0)
    x = np.zeros_like(tt)
    for p in np.sort(_srng.uniform(0.0, 0.07, 9)):
        x += _ring(tt, p, [_srng.uniform(2400, 4200), _srng.uniform(5200, 7600)], 70, _srng.uniform(0.3, 0.9))
    for p in np.sort(_srng.uniform(0.15, 0.22, 4)):
        x += _ring(tt, p, [_srng.uniform(2600, 4600)], 90, _srng.uniform(0.15, 0.4))
    pat = lowpass_fast(_srng.standard_normal(len(tt)), 700) * np.exp(-tt * 40) * 1.2
    write("keys_drop", reverb(x + pat, 0.6, 0.2)[: len(tt)])


def door_knock():
    # Three unhurried knocks on a solid front door, heard from inside the flat.
    tt = t(1.6)
    x = np.zeros_like(tt)
    for p in [0.0, 0.34, 0.68]:
        k = np.clip(tt - p, 0, None)
        on = tt >= p
        x += lowpass_fast(_srng.standard_normal(len(tt)), 1800) * np.exp(-k * 70) * on * 0.9
        x += (np.sin(2 * np.pi * 118 * k) + 0.6 * np.sin(2 * np.pi * 236 * k + 0.4)) * np.exp(-k * 28) * on
    write("door_knock", lowpass_fast(reverb(x, 0.5, 0.22)[: len(tt)], 2600))


def peephole_slide():
    # The little brass cover of a door viewer slid aside.
    tt = t(0.32)
    scrape = bandpass_fast(_srng.standard_normal(len(tt)), 3000, 8000) * np.exp(-((tt - 0.08) / 0.05) ** 2) * 0.5
    write("peephole_slide", scrape + _ring(tt, 0.14, [4300, 7100], 120, 0.4))


def bolt_slip():
    # A deadbolt that wasn't turned far enough sliding back into the door: a scrape and a soft clack.
    tt = t(0.45)
    slide = lowpass_fast(_srng.standard_normal(len(tt)), 1600) * np.exp(-((tt - 0.06) / 0.04) ** 2) * 0.6
    write("bolt_slip", slide + _ring(tt, 0.13, [560, 1420, 2900], 55, 0.9))


def fridge_beep():
    # A fridge left ajar complaining: two soft high beeps.
    tt = t(0.6)
    x = np.zeros_like(tt)
    for p in [0.0, 0.2]:
        k = np.clip(tt - p, 0, None)
        e = np.clip(k / 0.004, 0, 1) * np.clip((0.09 - k) / 0.01, 0, 1) * (tt >= p)
        x += np.sin(2 * np.pi * 2730 * k) * e
    write("fridge_beep", x)


def tv_on():
    # A television switching itself on: a relay click, a low thump, a burst of static settling into hum.
    tt = t(1.8)
    click = bandpass_fast(_srng.standard_normal(len(tt)), 1800, 7000) * np.exp(-tt * 220) * 0.7
    thump = np.sin(2 * np.pi * 58 * tt) * np.exp(-tt * 7) * 0.7
    stat = bandpass_fast(_srng.standard_normal(len(tt)), 900, 7000) * np.clip((tt - 0.06) / 0.03, 0, 1) * np.exp(-np.clip(tt - 0.1, 0, None) * 4.5) * 0.45
    hum = (np.sin(2 * np.pi * 100 * tt) + 0.4 * np.sin(2 * np.pi * 200 * tt)) * 0.06 * np.clip(tt / 0.3, 0, 1)
    write("tv_on", click + thump + stat + hum)


def tv_off():
    # ...and off again: a click and a small pop as the picture collapses.
    tt = t(0.6)
    click = bandpass_fast(_srng.standard_normal(len(tt)), 1800, 7000) * np.exp(-tt * 220) * 0.7
    pop = np.sin(2 * np.pi * 80 * tt) * np.exp(-tt * 20) * 0.6
    stat = bandpass_fast(_srng.standard_normal(len(tt)), 1500, 8000) * np.exp(-tt * 30) * 0.3
    write("tv_off", click + pop + stat)


def scare_home():
    bare_steps()
    breath_slow()
    keys_drop()
    door_knock()
    peephole_slide()
    bolt_slip()
    fridge_beep()
    tv_on()
    tv_off()


# ---------- Scare pass (docs/SCARE-PASS.md) ----------
# Its own random stream, so running this section never changes the sounds above.
srng = np.random.default_rng(1309)


def unknown_alert():
    # His alert (item 2): the same soft two-note shape as msg_in, but lower, each note doubled
    # a few hertz apart so it beats, the second note sagging flat as it rings. Slightly wrong.
    sec = 1.6
    tt = t(sec)
    x = np.zeros_like(tt)
    for start, f0, sag in ((0.0, 932.3, 0.0), (0.2, 1174.7 * 0.968, 0.018)):
        k = np.clip(tt - start, 0, None)
        on = (tt >= start).astype(float)
        f = f0 * (1 - sag * np.clip(k / 0.9, 0, 1))
        ph = 2 * np.pi * np.cumsum(f) / SR
        attack = np.clip(k / 0.012, 0, 1)
        tone = (np.sin(ph) + 0.8 * np.sin(ph * 1.0065) + 0.18 * np.sin(ph * 2.003)) * np.exp(-k * 4.2)
        x += tone * attack * on
    x = lowpass_fast(x, 4200)
    write("unknown_alert", reverb(x, 1.4, 0.3)[: int(SR * 2.4)])


def _breath_cycle(n_in, n_out, lo_in, hi_in, lo_out, hi_out, amp_in, amp_out, shake=0.0):
    # One breath: an airy inhale and a lower, softer exhale (band-limited noise, shaped).
    ni, no = int(n_in * SR), int(n_out * SR)
    inh = bandpass_fast(srng.standard_normal(ni), lo_in, hi_in)
    ei = np.sin(np.linspace(0, np.pi, ni)) ** 1.5
    exh = bandpass_fast(srng.standard_normal(no), lo_out, hi_out)
    eo = np.sin(np.linspace(0, np.pi, no)) ** 2.2 * np.exp(-np.linspace(0, 1.2, no))
    if shake > 0:
        # A ragged, catching inhale: the breath of someone trying not to make a sound.
        tr = 1 + shake * np.sign(np.sin(2 * np.pi * srng.uniform(9, 13) * np.arange(ni) / SR))
        ei = ei * lowpass_fast(tr, 30)
    return np.concatenate([inh * ei * amp_in, exh * eo * amp_out])


def _breath_loop(name, sec, rate, jitter, shake, gap):
    x = np.zeros(int(SR * sec))
    pos = 0.0
    while pos < sec - 0.2:
        cyc = 1.0 / rate * srng.uniform(1 - jitter, 1 + jitter)
        n_in = cyc * 0.42
        n_out = cyc * (0.58 - gap)
        b = _breath_cycle(n_in, n_out, 900, 3600, 350, 1500, srng.uniform(0.8, 1.0), srng.uniform(0.45, 0.6), shake)
        st = int(pos * SR)
        x[st:st + len(b)] += b[: len(x) - st]
        pos += cyc
    write(name, loopable(x, 0.4))


def breathing():
    # Her breath with menace (item 6): uneasy (shallow, quick) and panic (fast, ragged).
    _breath_loop("breath_uneasy", 12.0, 0.42, 0.12, 0.15, 0.08)
    _breath_loop("breath_panic", 10.0, 0.95, 0.15, 0.35, 0.04)


def gasp():
    # A stumble (item 10): a sharp catch of breath, mouth open.
    tt = t(0.7)
    k = np.clip(tt, 0, None)
    e = np.clip(k / 0.03, 0, 1) * np.exp(-np.clip(k - 0.03, 0, None) * 9)
    air = bandpass_fast(srng.standard_normal(len(tt)), 700, 4200) * e
    voice = np.sin(2 * np.pi * (330 + 90 * np.exp(-k * 12)) * k) * e * 0.15
    write("gasp", air + voice)


def stalker_run_steps():
    # His running feet (item 10): heavier and longer than his walk, a slap with wet grit on top.
    for i in range(6):
        tt = t(0.6)
        thud = np.sin(2 * np.pi * srng.uniform(48, 62) * tt) * np.exp(-tt * 13) * 1.3
        knock = np.sin(2 * np.pi * srng.uniform(110, 140) * tt) * np.exp(-tt * 30) * 0.5
        slap = bandpass_fast(srng.standard_normal(len(tt)), 500, 4500) * np.exp(-tt * 34) * 0.9
        grit = bandpass_fast(srng.standard_normal(len(tt)), 2500, 9000) * np.exp(-((tt - 0.04) ** 2) / 0.0012) * 0.25
        write(f"step_run_{i}", reverb(thud + knock + slap + grit, 0.9, 0.3)[: len(tt) + int(0.3 * SR)])


def lamp_off():
    # A tunnel lamp dying (item 7): a contactor clunk and the ballast hum sagging away.
    tt = t(1.4)
    clunk = (np.sin(2 * np.pi * 85 * tt) * 1.2 + lowpass_fast(srng.standard_normal(len(tt)), 2200) * 0.7) * np.exp(-tt * 32)
    click = bandpass_fast(srng.standard_normal(len(tt)), 2500, 9000) * np.exp(-tt * 260) * 0.6
    f = 100 * (1 - 0.35 * np.clip(tt / 1.2, 0, 1))
    hum = (np.sin(2 * np.pi * np.cumsum(f) / SR) + 0.4 * np.sin(4 * np.pi * np.cumsum(f) / SR)) * np.exp(-tt * 3.0) * 0.25
    write("lamp_off", reverb(clunk + click + hum, 1.6, 0.35)[: int(SR * 2.4)])


def scare():
    unknown_alert()
    breathing()
    gasp()
    stalker_run_steps()
    lamp_off()


if __name__ == "__main__":
    import sys
    if "street" in sys.argv[1:]:
        street()
    elif "subway" in sys.argv[1:]:
        subway()
    elif "scare_home" in sys.argv[1:]:
        scare_home()
    elif "home" in sys.argv[1:]:
        home()
    elif "scare" in sys.argv[1:]:
        scare()
    else:
        main()
        street()
        subway()
        home()
        scare()
        scare_home()
