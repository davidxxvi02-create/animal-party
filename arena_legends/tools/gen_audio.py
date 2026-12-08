"""Sintetiza los efectos de sonido (WAV) y las músicas en bucle (OGG) del juego.
Todo es audio original generado por código (sin licencias de terceros).
Uso: python3 gen_audio.py <dir_assets>"""
import sys, os, subprocess, wave
import numpy as np

SR = 44100
rng = np.random.default_rng(7)

def t(d): return np.arange(int(SR * d)) / SR
def env(n, a=0.005, d=0.2, curve=4.0):
    x = np.arange(n) / SR
    e = np.minimum(1, x / max(a, 1e-4)) * np.exp(-np.maximum(0, x - a) * curve / max(d, 1e-4))
    return e
def noise(d): return rng.uniform(-1, 1, int(SR * d))
def lp(x, cut):  # filtro paso bajo de un polo (cut puede ser array)
    if np.isscalar(cut):
        from scipy.signal import lfilter
        k = 1 - np.exp(-2 * np.pi * cut / SR)
        return lfilter([k], [1, k - 1], x)
    y = np.zeros_like(x); a = 0.0
    c = np.broadcast_to(np.asarray(cut, float), x.shape)
    k = 1 - np.exp(-2 * np.pi * c / SR)
    for i in range(len(x)):
        a += k[i] * (x[i] - a); y[i] = a
    return y
def hp(x, cut): return x - lp(x, cut)
def sweep(f0, f1, d, kind="sin"):
    f = np.geomspace(f0, f1, int(SR * d)); ph = 2 * np.pi * np.cumsum(f) / SR
    if kind == "sq": return np.sign(np.sin(ph))
    if kind == "saw": return 2 * ((ph / (2 * np.pi)) % 1) - 1
    return np.sin(ph)
def norm(x, peak=0.9): return x / (np.abs(x).max() + 1e-9) * peak
def pad(x, d): return np.concatenate([x, np.zeros(int(SR * d))])
def mix(*xs):
    n = max(len(x) for x in xs); o = np.zeros(n)
    for x in xs: o[:len(x)] += x
    return o
def reverb(x, amt=0.25, d=0.35):
    out = pad(x, d)
    for i, (dl, g) in enumerate([(0.031, .5), (0.047, .42), (0.071, .33), (0.097, .25), (0.13, .17)]):
        s = int(dl * SR); out[s:s + len(x)] += x * g * amt
    return out
def save_wav(path, x):
    x = np.clip(x, -1, 1); d = (x * 32767).astype(np.int16)
    with wave.open(path, "wb") as w:
        w.setnchannels(1); w.setsampwidth(2); w.setframerate(SR); w.writeframes(d.tobytes())

def sfx():
    S = {}
    n = noise(0.22); S["swing_light"] = norm(lp(hp(n, 900), np.geomspace(5000, 1200, len(n))) * env(len(n), 0.05, 0.12, 3), 0.6)
    n = noise(0.36); S["swing_heavy"] = norm(lp(hp(n, 300), np.geomspace(3500, 500, len(n))) * env(len(n), 0.09, 0.2, 3), 0.75)
    th = sweep(180, 50, 0.16) * env(int(SR * .16), 0.001, 0.08, 4)
    ck = lp(noise(0.05), 4000) * env(int(SR * .05), 0.0005, 0.02, 5)
    S["hit_light"] = norm(mix(th, ck * 0.7), 0.85)
    th = sweep(140, 35, 0.35) * env(int(SR * .35), 0.001, 0.18, 4)
    cr = lp(noise(0.25), 2500) * env(int(SR * .25), 0.0005, 0.08, 4)
    S["hit_heavy"] = norm(reverb(mix(th * 1.2, cr * 0.8), 0.3), 0.95)
    tt = t(0.6); m = sum(np.sin(2 * np.pi * f * tt) * np.exp(-tt * k) for f, k in [(1210, 7), (1873, 9), (2690, 12), (3420, 15), (615, 6)])
    S["sword_clang"] = norm(reverb(mix(m * 0.5, th[:len(tt)] * 0.6, ck * 0.5), 0.2), 0.8)
    bo = sweep(120, 40, 0.3) * env(int(SR * .3), 0.001, 0.12, 4)
    cr = lp(noise(0.3), np.geomspace(9000, 800, int(SR * .3))) * env(int(SR * .3), 0.0005, 0.07, 4)
    S["gunshot"] = norm(reverb(mix(cr, bo * 0.9), 0.35, 0.5), 0.95)
    tt = t(0.45); sh = sum(np.sin(2 * np.pi * f * tt * (1 + 0.6 * tt)) for f in (660, 990, 1320)) / 3
    S["magic_cast"] = norm(reverb(sh * env(len(tt), 0.08, 0.25, 3) + sweep(300, 1400, 0.45) * env(len(tt), 0.02, 0.2, 3) * 0.4, 0.4), 0.6)
    tt = t(0.5); sp = sum(np.sin(2 * np.pi * f * tt) * np.exp(-tt * (6 + i * 3)) for i, f in enumerate((880, 1318, 1760, 2637)))
    S["magic_hit"] = norm(reverb(mix(sp * 0.6, th[:int(SR * .16)] * 0.8, lp(noise(0.2), 6000) * env(int(SR * .2), 0.001, 0.06, 4) * 0.4), 0.35), 0.85)
    S["jump"] = norm(sweep(260, 620, 0.12, "sq") * env(int(SR * .12), 0.002, 0.08, 3) * 0.3 + lp(noise(0.12), 3000) * env(int(SR * .12), 0.01, 0.05, 3) * 0.5, 0.45)
    S["double_jump"] = norm(mix(sweep(400, 1000, 0.14, "sq") * env(int(SR * .14), 0.002, 0.09, 3) * 0.3, lp(hp(noise(0.16), 1500), 6000) * env(int(SR * .16), 0.02, 0.06, 3) * 0.6), 0.45)
    S["land"] = norm(mix(lp(noise(0.12), 600) * env(int(SR * .12), 0.001, 0.04, 4), sweep(90, 50, 0.1) * env(int(SR * .1), 0.001, 0.04, 4)), 0.5)
    n = noise(0.3); S["dodge"] = norm(lp(hp(n, 1500), np.geomspace(2500, 9000, len(n))) * env(len(n), 0.1, 0.12, 3), 0.5)
    tt = t(1.6); boom = sweep(90, 25, 1.6) * np.exp(-tt * 3)
    rumble = lp(noise(1.6), np.geomspace(5000, 200, len(tt))) * np.exp(-tt * 2.2)
    S["ko"] = norm(reverb(mix(boom * 1.2, rumble, sweep(1800, 200, 0.5, "saw")[:len(tt)] * np.exp(-tt[:int(SR*.5)] * 6) * 0.2), 0.4, 0.6), 0.95)
    S["ui_move"] = norm(np.sin(2 * np.pi * 1200 * t(0.05)) * env(int(SR * .05), 0.001, 0.02, 4), 0.35)
    tt = t(0.3); S["ui_confirm"] = norm(np.concatenate([np.sin(2 * np.pi * 880 * t(0.08)) * env(int(SR * .08), 0.002, 0.05, 3), np.sin(2 * np.pi * 1320 * tt) * env(len(tt), 0.002, 0.12, 3)]), 0.45)
    S["ui_back"] = norm(np.concatenate([np.sin(2 * np.pi * 900 * t(0.07)) * env(int(SR * .07), 0.002, 0.04, 3), np.sin(2 * np.pi * 600 * t(0.15)) * env(int(SR * .15), 0.002, 0.07, 3)]), 0.4)
    tt = t(0.25); S["countdown"] = norm(np.sign(np.sin(2 * np.pi * 660 * tt)) * env(len(tt), 0.002, 0.1, 3) * 0.5, 0.5)
    tt = t(0.9); S["go"] = norm(reverb(sum(np.sign(np.sin(2 * np.pi * f * tt)) * 0.3 + np.sin(2 * np.pi * f * tt) for f in (523, 659, 784, 1046)) * env(len(tt), 0.005, 0.4, 3), 0.3), 0.6)
    notes = [(523, .14), (659, .14), (784, .14), (1046, .3), (784, .14), (1046, .7)]
    seg = []
    for f, d in notes:
        x = t(d); seg.append((np.sign(np.sin(2 * np.pi * f * x)) * 0.35 + np.sin(2 * np.pi * f / 2 * x) * 0.5) * env(len(x), 0.005, d * 0.8, 2))
    S["victory"] = norm(reverb(np.concatenate(seg), 0.35, 0.6), 0.6)
    return S

# ---------- música ----------
NOTE = {n: i for i, n in enumerate("C C# D D# E F F# G G# A A# B".split())}
def hz(n, o): return 440 * 2 ** ((NOTE[n] + 12 * (o + 1) - 69) / 12)

def kick(): x = t(0.25); return np.sin(2 * np.pi * np.cumsum(np.geomspace(150, 40, len(x))) / SR) * np.exp(-x * 14)
def snare(): x = t(0.2); return (lp(noise(0.2), 6000) * 0.8 + np.sin(2 * np.pi * 190 * x) * 0.5) * np.exp(-x * 18)
def hat(): x = t(0.06); return hp(noise(0.06), 7000) * np.exp(-x * 60) * 0.5

def music(bpm, chords, bars_per_chord, lead_pattern, mood):
    beat = 60 / bpm; total = len(chords) * bars_per_chord * 4 * beat
    out = np.zeros(int(SR * total) + SR)
    def put(x, at, g=1.0):
        s = int(at * SR); out[s:s + len(x)] += x[:len(out) - s] * g
    K, Sn, H = kick(), snare(), hat()
    for ci, (root, minor) in enumerate(chords):
        third = 3 if minor else 4
        for b in range(bars_per_chord):
            bar0 = (ci * bars_per_chord + b) * 4 * beat
            for q in range(4):
                put(K, bar0 + q * beat, 0.9 if mood == "battle" or q in (0, 2) else 0)
                if q in (1, 3): put(Sn, bar0 + q * beat, 0.55 if mood == "battle" else 0.3)
                for e in range(2 if mood == "menu" else 4):
                    put(H, bar0 + q * beat + e * beat / (2 if mood == "menu" else 4), 0.35)
            # bajo (saw filtrado) en corcheas
            for e in range(8):
                f = hz(root, 2) * (1.5 if e in (3, 7) and mood == "battle" else 1)
                d = beat / 2; x = t(d)
                saw = 2 * ((f * x) % 1) - 1
                put(lp(saw, 900) * env(len(x), 0.005, d * 0.7, 2), bar0 + e * d, 0.45)
            # arpegio / lead
            ivs = [0, third, 7, 12, 7, third, 0, 12] if mood == "battle" else [0, 7, 12, third + 12]
            step = beat / 2 if mood == "battle" else beat
            for i in range(int(4 * beat / step)):
                semis = NOTE[root] + ivs[i % len(ivs)] + lead_pattern[(ci + i) % len(lead_pattern)]
                f = 440 * 2 ** ((semis + 60 - 69) / 12); x = t(step)
                sq = np.sign(np.sin(2 * np.pi * f * x)) * 0.25 + np.sin(2 * np.pi * f * x) * 0.5
                put(sq * env(len(x), 0.004, step * 0.6, 2.5), bar0 + i * step, 0.22 if mood == "battle" else 0.28)
            # pad
            x = t(4 * beat)
            pad_ = sum(np.sin(2 * np.pi * hz(root, 3) * 2 ** (iv / 12) * x) for iv in (0, third, 7)) / 3
            put(pad_ * np.minimum(1, x / 0.3) * np.minimum(1, (4 * beat - x) / 0.3), bar0, 0.18)
    out = out[:int(SR * total)]
    return norm(reverb(out, 0.15, 0.2)[:len(out)], 0.8)

def save_ogg(path, x):
    tmp = path + ".wav"; save_wav(tmp, x)
    subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-i", tmp, "-c:a", "libvorbis", "-q:a", "4", path], check=True)
    os.remove(tmp)

if __name__ == "__main__":
    out = sys.argv[1]
    os.makedirs(f"{out}/sfx", exist_ok=True); os.makedirs(f"{out}/music", exist_ok=True)
    for k, v in sfx().items():
        save_wav(f"{out}/sfx/{k}.wav", v)
    battle = music(150, [("A", 1), ("F", 0), ("C", 0), ("G", 0), ("A", 1), ("F", 0), ("D", 1), ("E", 0)], 2, [0, 0, 12, 0, 0, 7, 0, 12], "battle")
    save_ogg(f"{out}/music/battle.ogg", battle)
    menu = music(96, [("D", 1), ("A#", 0), ("F", 0), ("C", 0)], 2, [0, 12, 0, 7], "menu")
    save_ogg(f"{out}/music/menu.ogg", menu)
    print("ok")
