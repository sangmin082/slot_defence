#!/usr/bin/env python3
"""Synthesize SlotDefense sound effects and BGM loops with numpy.

Usage:  python3 -I Tools/gen_sounds.py
Writes 16-bit mono WAV files to SlotDefense/Resources/Sounds/.
Effects: 44.1 kHz, peak about -3 dBFS.  BGM: 22.05 kHz seamless loops, peak about -10 dBFS.
Deterministic (fixed RNG seed).
"""
import os
import wave

import numpy as np

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, "SlotDefense", "Resources", "Sounds")
SR = 44100
BGM_SR = 22050
rng = np.random.default_rng(20261215)


# --------------------------------------------------------------------------
# primitives
# --------------------------------------------------------------------------

def t_axis(dur, sr=SR):
    return np.arange(int(dur * sr)) / sr


def env_adsr(n, a, d, s, r, sr=SR):
    a, d, r = int(a * sr), int(d * sr), int(r * sr)
    sus = max(0, n - a - d - r)
    e = np.concatenate([
        np.linspace(0, 1, a, endpoint=False) if a else np.zeros(0),
        np.linspace(1, s, d, endpoint=False) if d else np.zeros(0),
        np.full(sus, s),
        np.linspace(s, 0, r) if r else np.zeros(0),
    ])
    if len(e) < n:
        e = np.concatenate([e, np.zeros(n - len(e))])
    return e[:n]


def env_exp(n, decay, sr=SR):
    return np.exp(-np.arange(n) / (decay * sr))


def fade(x, fin=0.003, fout=0.01, sr=SR):
    x = x.copy()
    a, b = int(fin * sr), int(fout * sr)
    if a:
        x[:a] *= np.linspace(0, 1, a)
    if b:
        x[-b:] *= np.linspace(1, 0, b)
    return x


def osc(freq, t, kind="sine", sr=SR):
    """freq may be scalar or array (sweep)."""
    if np.isscalar(freq):
        ph = 2 * np.pi * freq * t
    else:
        ph = 2 * np.pi * np.cumsum(freq) / sr
    if kind == "sine":
        return np.sin(ph)
    if kind == "square":
        return np.sign(np.sin(ph)) * 0.6
    if kind == "pulse25":
        frac = (ph / (2 * np.pi)) % 1.0
        return np.where(frac < 0.25, 1.0, -1.0) * 0.5
    if kind == "tri":
        frac = (ph / (2 * np.pi)) % 1.0
        return 4 * np.abs(frac - 0.5) - 1
    if kind == "saw":
        frac = (ph / (2 * np.pi)) % 1.0
        return 2 * frac - 1
    raise ValueError(kind)


def noise(n):
    return rng.uniform(-1, 1, n)


def lowpass(x, cutoff, sr=SR):
    """One-pole low-pass (cutoff scalar or array)."""
    c = np.broadcast_to(np.asarray(cutoff, float), x.shape)
    alpha = 1 - np.exp(-2 * np.pi * c / sr)
    y = np.empty_like(x)
    acc = 0.0
    for i in range(len(x)):
        acc += alpha[i] * (x[i] - acc)
        y[i] = acc
    return y


def lowpass_fast(x, cutoff, sr=SR):
    """Constant-cutoff one-pole low-pass via scipy-free IIR (vectorised by blocks)."""
    alpha = 1 - np.exp(-2 * np.pi * cutoff / sr)
    y = np.empty_like(x)
    acc = 0.0
    a = alpha
    for i in range(len(x)):
        acc += a * (x[i] - acc)
        y[i] = acc
    return y


def highpass(x, cutoff, sr=SR):
    return x - lowpass_fast(x, cutoff, sr)


def note_hz(n):
    """MIDI note -> Hz."""
    return 440.0 * 2 ** ((n - 69) / 12)


def mix(*parts):
    n = max(len(p) for p in parts)
    out = np.zeros(n)
    for p in parts:
        out[:len(p)] += p
    return out


def place(buf, sig, start_s, sr=SR):
    i = int(start_s * sr)
    end = min(len(buf), i + len(sig))
    buf[i:end] += sig[:end - i]


def tone(freq, dur, kind="sine", a=0.005, d=0.05, s=0.6, r=0.05, sr=SR, vib=0.0):
    t = t_axis(dur, sr)
    f = freq * (1 + vib * np.sin(2 * np.pi * 5.5 * t)) if vib else freq
    return osc(f, t, kind, sr) * env_adsr(len(t), a, d, s, r, sr)


def bell(freq, dur, decay=0.25, sr=SR):
    t = t_axis(dur, sr)
    x = (np.sin(2 * np.pi * freq * t) + 0.45 * np.sin(2 * np.pi * freq * 2.01 * t)
         + 0.25 * np.sin(2 * np.pi * freq * 3.02 * t) * np.exp(-t / (decay * 0.4)))
    return x * env_exp(len(t), decay, sr) * env_adsr(len(t), 0.002, 0, 1, 0.01, sr)


def normalize(x, db):
    peak = np.max(np.abs(x)) or 1.0
    return x / peak * (10 ** (db / 20))


def write(name, x, sr=SR, db=-3.0):
    x = normalize(np.asarray(x, float), db)
    data = np.clip(np.round(x * 32767), -32768, 32767).astype("<i2")
    path = os.path.join(OUT, name)
    with wave.open(path, "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(sr)
        w.writeframes(data.tobytes())
    print("%-16s %6.2fs %8d bytes" % (name, len(x) / sr, os.path.getsize(path)))


# --------------------------------------------------------------------------
# effects
# --------------------------------------------------------------------------

def sfx_spin():
    dur = 0.6
    t = t_axis(dur)
    n = len(t)
    # rapid ratchet clicks accelerating then steady
    rate = 18 + 14 * np.minimum(t / 0.25, 1)
    ph = np.cumsum(rate) / SR
    click_idx = np.nonzero(np.diff(np.floor(ph)) > 0)[0]
    clicks = np.zeros(n)
    c = noise(int(0.006 * SR)) * env_exp(int(0.006 * SR), 0.0015)
    for i in click_idx:
        place(clicks, c, i / SR)
    clicks = highpass(clicks, 1500)
    # whirr: filtered noise + rising hum
    whirr = lowpass_fast(noise(n), 900) * 2.0
    hum = osc(np.linspace(140, 260, n), t, "tri") * 0.25
    body = (whirr + hum) * env_adsr(n, 0.04, 0.1, 0.8, 0.12)
    return fade(clicks * 0.8 + body * 0.7)


def sfx_reel_stop():
    dur = 0.16
    t = t_axis(dur)
    n = len(t)
    thunk = osc(np.linspace(180, 70, n), t) * env_exp(n, 0.035)
    click = highpass(noise(n), 2500) * env_exp(n, 0.004)
    return fade(thunk * 0.9 + click * 0.6, 0.0005, 0.02)


def sfx_summon():
    dur = 0.28
    t = t_axis(dur)
    n = len(t)
    f = 420 * np.exp(np.linspace(0, np.log(3.0), n) * np.minimum(1, t / 0.08 + 0.2))
    pop = osc(f, t, "sine") * env_exp(n, 0.07)
    sh = bell(1568, dur, 0.09) * 0.35
    air = highpass(noise(n), 4000) * env_exp(n, 0.02) * 0.25
    return fade(pop + sh + air, 0.001, 0.03)


def sfx_merge():
    dur = 0.75
    n = int(dur * SR)
    out = np.zeros(n)
    notes = [72, 76, 79, 84, 88]
    for i, m in enumerate(notes):
        place(out, bell(note_hz(m), 0.45, 0.18) * (0.6 + 0.1 * i), i * 0.07)
    t = t_axis(dur)
    sweep = osc(np.linspace(400, 1800, n), t, "tri") * env_adsr(n, 0.05, 0.2, 0.3, 0.3) * 0.18
    sparkle = highpass(noise(n), 6000) * env_adsr(n, 0.2, 0.2, 0.4, 0.3) * 0.15
    return fade(out + sweep + sparkle)


def sfx_jackpot():
    dur = 1.5
    n = int(dur * SR)
    out = np.zeros(n)
    seq = [60, 64, 67, 72, 64, 67, 72, 76, 67, 72, 76, 79]
    for i, m in enumerate(seq):
        place(out, tone(note_hz(m), 0.16, "pulse25", 0.003, 0.05, 0.5, 0.05) * 0.5, i * 0.065)
        place(out, bell(note_hz(m + 12), 0.3, 0.12) * 0.25, i * 0.065)
    chord_start = len(seq) * 0.065
    for m in (72, 76, 79, 84):
        place(out, tone(note_hz(m), dur - chord_start, "square", 0.01, 0.1, 0.5, 0.35, vib=0.006) * 0.22, chord_start)
    place(out, tone(note_hz(48), dur - chord_start, "tri", 0.01, 0.1, 0.7, 0.35) * 0.5, chord_start)
    return fade(out, 0.002, 0.05)


def sfx_coin():
    # light two-note reward chime (not a casino coin clink)
    dur = 0.45
    n = int(dur * SR)
    out = np.zeros(n)
    place(out, bell(note_hz(88), 0.4, 0.12), 0.0)
    place(out, bell(note_hz(95), 0.38, 0.15), 0.06)
    return fade(out, 0.001, 0.03)


def sfx_hit():
    dur = 0.06
    t = t_axis(dur)
    n = len(t)
    body = osc(np.linspace(260, 120, n), t) * env_exp(n, 0.012)
    tick = lowpass_fast(noise(n), 3000) * env_exp(n, 0.006) * 0.6
    return fade(body + tick, 0.0005, 0.01)


def sfx_explosion():
    dur = 0.7
    t = t_axis(dur)
    n = len(t)
    nz = noise(n)
    cutoff = 2500 * np.exp(-t / 0.12) + 120
    rumble = lowpass(nz, cutoff) * 2.5
    boom = osc(np.linspace(90, 35, n), t) * env_exp(n, 0.18)
    crack = highpass(nz, 2000) * env_exp(n, 0.015) * 0.4
    return fade((rumble * env_exp(n, 0.2) + boom * 0.9 + crack), 0.001, 0.08)


def sfx_enemy_die():
    dur = 0.12
    t = t_axis(dur)
    n = len(t)
    pop = osc(np.linspace(900, 300, n), t, "tri") * env_exp(n, 0.03)
    puff = lowpass_fast(noise(n), 2500) * env_exp(n, 0.02) * 0.4
    return fade(pop + puff, 0.0005, 0.02)


def sfx_boss():
    dur = 1.6
    t = t_axis(dur)
    n = len(t)
    f = 73.4 * (1 + 0.004 * np.sin(2 * np.pi * 4.5 * t))  # D2
    horn = (osc(f, t, "saw") * 0.6 + osc(f * 1.5, t, "saw") * 0.3 + osc(f * 0.5, t, "sine") * 0.6)
    cutoff = 300 + 900 * env_adsr(n, 0.35, 0.4, 0.5, 0.6)
    horn = lowpass(horn, cutoff)
    drum = osc(np.linspace(80, 40, int(0.5 * SR)), t_axis(0.5)) * env_exp(int(0.5 * SR), 0.15)
    out = horn * env_adsr(n, 0.25, 0.3, 0.8, 0.6)
    place(out, drum * 0.8, 0.0)
    place(out, drum * 0.6, 0.55)
    return fade(out, 0.005, 0.1)


def sfx_win():
    dur = 2.0
    n = int(dur * SR)
    out = np.zeros(n)
    # G C E G ... C(high) hold
    seq = [(67, 0.0, 0.13), (72, 0.14, 0.13), (76, 0.28, 0.13), (79, 0.42, 0.25),
           (76, 0.70, 0.12), (79, 0.84, 1.1)]
    for m, st, d in seq:
        place(out, tone(note_hz(m), d, "pulse25", 0.005, 0.05, 0.7, 0.08, vib=0.004 if d > 0.5 else 0) * 0.5, st)
        place(out, tone(note_hz(m - 12), d, "square", 0.005, 0.05, 0.5, 0.08) * 0.2, st)
    for m in (60, 64, 67, 72):
        place(out, tone(note_hz(m), 1.1, "tri", 0.02, 0.2, 0.6, 0.5) * 0.25, 0.84)
    place(out, tone(note_hz(48), 1.1, "tri", 0.01, 0.2, 0.7, 0.5) * 0.5, 0.84)
    for k in range(4):
        place(out, bell(note_hz(96 + (k % 2) * 3), 0.3, 0.1) * 0.15, 0.9 + k * 0.12)
    return fade(out, 0.002, 0.08)


def sfx_lose():
    dur = 1.6
    n = int(dur * SR)
    out = np.zeros(n)
    seq = [(67, 0.0), (66, 0.28), (65, 0.56)]
    for m, st in seq:
        place(out, tone(note_hz(m), 0.26, "square", 0.005, 0.05, 0.6, 0.06) * 0.4, st)
    t = t_axis(0.8)
    f = note_hz(64) * np.exp(np.linspace(0, np.log(0.5), len(t)))
    slide = osc(f * (1 + 0.02 * np.sin(2 * np.pi * 6 * t)), t, "square") * env_adsr(len(t), 0.01, 0.1, 0.6, 0.3) * 0.4
    place(out, slide, 0.84)
    place(out, tone(note_hz(40), 0.75, "tri", 0.01, 0.1, 0.7, 0.3) * 0.5, 0.84)
    return fade(out, 0.002, 0.08)


def sfx_button():
    dur = 0.05
    t = t_axis(dur)
    n = len(t)
    x = osc(1800, t, "sine") * env_exp(n, 0.008) + osc(900, t, "tri") * env_exp(n, 0.012) * 0.5
    return fade(x, 0.0005, 0.005)


def sfx_error():
    dur = 0.3
    n = int(dur * SR)
    out = np.zeros(n)
    for st in (0.0, 0.15):
        t = t_axis(0.12)
        b = (osc(150, t, "square") + osc(157, t, "square")) * env_adsr(len(t), 0.003, 0.02, 0.8, 0.02)
        place(out, lowpass_fast(b, 2000), st)
    return fade(out, 0.001, 0.01)


# --------------------------------------------------------------------------
# BGM (seamless loops: integer number of bars, tails wrapped to the start)
# --------------------------------------------------------------------------

def render_song(bpm, bars, chords, melody, lead_kind, bass_pattern, drums, sr=BGM_SR, swing=0.0):
    beat = 60.0 / bpm
    total = bars * 4 * beat
    n = int(round(total * sr))
    out = np.zeros(n + sr * 2)  # extra room for tails, folded later

    def put(sig, start):
        place(out, sig, start, sr)

    # pads / arpeggio
    for bar, chord in enumerate(chords):
        for step in range(8):
            m = chord[step % len(chord)] + (12 if step >= 4 and step % 2 else 0)
            put(tone(note_hz(m), beat * 0.45, "tri", 0.005, 0.08, 0.35, 0.1, sr) * 0.13, (bar * 4 + step * 0.5) * beat)
        # soft sustained pad
        for m in chord[:3]:
            put(tone(note_hz(m - 12), 4 * beat, "sine", 0.3, 0.5, 0.6, 0.6, sr) * 0.06, bar * 4 * beat)
        # bass
        root = chord[0] - 24
        for b, (off, interval, length) in enumerate(bass_pattern):
            put(tone(note_hz(root + interval), length * beat, "tri", 0.005, 0.05, 0.8, 0.05, sr) * 0.42,
                (bar * 4 + off) * beat)
    # melody: list of (midi or None, start_beat, length_beats)
    for m, st, ln in melody:
        if m is None:
            continue
        put(tone(note_hz(m), ln * beat * 0.92, lead_kind, 0.01, 0.06, 0.6, 0.06, sr, vib=0.004) * 0.24, st * beat)
        put(tone(note_hz(m + 12), ln * beat * 0.9, "sine", 0.01, 0.06, 0.4, 0.06, sr) * 0.04, st * beat)
    # drums
    kick = osc(np.linspace(120, 45, int(0.15 * sr)), t_axis(0.15, sr), "sine", sr) * env_exp(int(0.15 * sr), 0.05, sr)
    hatn = int(0.04 * sr)
    hat = highpass(rng.uniform(-1, 1, hatn), 5000, sr) * env_exp(hatn, 0.01, sr)
    snn = int(0.14 * sr)
    snare = (lowpass_fast(rng.uniform(-1, 1, snn), 4000, sr) * env_exp(snn, 0.04, sr) * 0.7
             + osc(200, t_axis(0.14, sr), "tri", sr) * env_exp(snn, 0.03, sr) * 0.4)
    for bar in range(bars):
        for kind, beats in drums.items():
            for bb in beats:
                st = (bar * 4 + bb) * beat
                if kind == "kick":
                    put(kick * 0.5, st)
                elif kind == "hat":
                    put(hat * 0.12, st)
                elif kind == "snare":
                    put(snare * 0.28, st)
    # fold tail back to the start so the loop is seamless
    tail = out[n:]
    loop = out[:n].copy()
    loop[:len(tail)] += tail[:n]
    return loop


def bgm_battle():
    # A minor, heroic, 132 bpm, 12 bars (~21.8 s)
    chords = [
        [57, 60, 64], [53, 57, 60], [48, 52, 55], [55, 59, 62],
        [57, 60, 64], [53, 57, 60], [50, 53, 57], [52, 56, 59],
        [53, 57, 60], [55, 59, 62], [57, 60, 64], [52, 56, 59],
    ]
    mel = []
    phrases = [
        [(76, 0, 1), (74, 1, 0.5), (72, 1.5, 0.5), (71, 2, 1), (72, 3, 1)],
        [(69, 0, 1.5), (72, 1.5, 0.5), (77, 2, 1), (76, 3, 1)],
        [(76, 0, 0.5), (79, 0.5, 0.5), (76, 1, 1), (72, 2, 1), (67, 3, 1)],
        [(71, 0, 1), (74, 1, 1), (79, 2, 1.5), (77, 3.5, 0.5)],
        [(76, 0, 1), (74, 1, 0.5), (72, 1.5, 0.5), (71, 2, 1), (72, 3, 1)],
        [(69, 0, 1.5), (72, 1.5, 0.5), (77, 2, 1), (81, 3, 1)],
        [(77, 0, 1), (76, 1, 0.5), (74, 1.5, 0.5), (72, 2, 1), (74, 3, 1)],
        [(76, 0, 2), (71, 2, 1), (68, 3, 1)],
        [(72, 0, 1), (77, 1, 1), (81, 2, 1), (77, 3, 1)],
        [(74, 0, 1), (79, 1, 1), (83, 2, 1), (79, 3, 1)],
        [(81, 0, 1.5), (79, 1.5, 0.5), (76, 2, 1), (72, 3, 1)],
        [(71, 0, 1), (74, 1, 1), (76, 2, 2)],
    ]
    for bar, ph in enumerate(phrases):
        for m, st, ln in ph:
            mel.append((m, bar * 4 + st, ln))
    bass = [(0, 0, 0.5), (0.5, 12, 0.5), (1, 0, 0.5), (1.5, 12, 0.5),
            (2, 0, 0.5), (2.5, 12, 0.5), (3, 7, 0.5), (3.5, 12, 0.5)]
    drums = {"kick": [0, 1.5, 2], "snare": [1, 3], "hat": [0, 0.5, 1, 1.5, 2, 2.5, 3, 3.5]}
    return render_song(132, 12, chords, mel, "pulse25", bass, drums)


def bgm_lobby():
    # C major / gentle, 96 bpm, 8 bars (20 s)
    chords = [
        [60, 64, 67], [57, 60, 64], [53, 57, 60], [55, 59, 62],
        [60, 64, 67], [52, 55, 59], [53, 57, 60], [55, 59, 62],
    ]
    phrases = [
        [(72, 0, 1.5), (74, 1.5, 0.5), (76, 2, 2)],
        [(72, 0, 1), (69, 1, 1), (72, 2, 2)],
        [(77, 0, 1.5), (76, 1.5, 0.5), (74, 2, 1), (72, 3, 1)],
        [(74, 0, 3), (None, 3, 1)],
        [(76, 0, 1.5), (77, 1.5, 0.5), (79, 2, 2)],
        [(76, 0, 1), (71, 1, 1), (74, 2, 2)],
        [(72, 0, 1), (74, 1, 1), (76, 2, 1), (77, 3, 1)],
        [(74, 0, 2), (71, 2, 1), (67, 3, 1)],
    ]
    mel = []
    for bar, ph in enumerate(phrases):
        for m, st, ln in ph:
            mel.append((m, bar * 4 + st, ln))
    bass = [(0, 0, 1.5), (1.5, 7, 0.5), (2, 12, 1), (3, 7, 1)]
    drums = {"kick": [0, 2], "hat": [1, 3], "snare": []}
    return render_song(96, 8, chords, mel, "tri", bass, drums)


def main():
    os.makedirs(OUT, exist_ok=True)
    effects = {
        "spin.wav": sfx_spin, "reel_stop.wav": sfx_reel_stop, "summon.wav": sfx_summon,
        "merge.wav": sfx_merge, "jackpot.wav": sfx_jackpot, "coin.wav": sfx_coin,
        "hit.wav": sfx_hit, "explosion.wav": sfx_explosion, "enemy_die.wav": sfx_enemy_die,
        "boss.wav": sfx_boss, "win.wav": sfx_win, "lose.wav": sfx_lose,
        "button.wav": sfx_button, "error.wav": sfx_error,
    }
    quiet = {"hit.wav": -12.0, "enemy_die.wav": -8.0, "button.wav": -6.0}
    for name, fn in effects.items():
        write(name, fn(), SR, quiet.get(name, -3.0))
    write("bgm_battle.wav", bgm_battle(), BGM_SR, -10.0)
    write("bgm_lobby.wav", bgm_lobby(), BGM_SR, -10.0)
    total = sum(os.path.getsize(os.path.join(OUT, f)) for f in os.listdir(OUT) if f.endswith(".wav"))
    print("total %.2f MB" % (total / 1e6))


if __name__ == "__main__":
    main()
