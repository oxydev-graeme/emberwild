"""Synthesises every sound in the game. Run: python tools/make_audio.py"""
import numpy as np, subprocess, wave
from scipy.signal import butter, sosfilt, fftconvolve
from pathlib import Path
OUT = Path(__file__).resolve().parent.parent / "audio"; SR = 32000
R = np.random.RandomState(7)
def T(d): return np.arange(int(d * SR)) / SR
def N(d): return R.randn(int(d * SR))
def bp(x, lo, hi, o=2): return sosfilt(butter(o, [lo, hi], "band", fs=SR, output="sos"), x)
def lp(x, f, o=2): return sosfilt(butter(o, f, "low", fs=SR, output="sos"), x)
def hp(x, f, o=2): return sosfilt(butter(o, f, "high", fs=SR, output="sos"), x)
def env(d, a, k): t = T(d); return np.minimum(t / a, 1) * np.exp(-t * k)
def sweep(d, f0, f1, k=1.0): t = T(d); f = f1 + (f0 - f1) * np.exp(-t * k); return np.sin(2 * np.pi * np.cumsum(f) / SR)
def verb(x, d=1.5, wet=.3, dark=3000):
    ir = lp(N(d), dark) * np.exp(-T(d) * 5 / d); ir /= np.sqrt((ir ** 2).sum())
    w = fftconvolve(x, ir); y = np.zeros(len(w)); y[:len(x)] = x; return y + wet * w
def mix(d, *parts):
    y = np.zeros(int(d * SR))
    for at, x in parts:
        i = int(at * SR); n = min(len(x), len(y) - i)
        if n > 0: y[i:i + n] += x[:n]
    return y
def loop(x, f=1.0):
    n = int(f * SR); a = np.sqrt(np.linspace(0, 1, n)); y = x[n:].copy(); y[-n:] = y[-n:] * a[::-1] + x[:n] * a; return y
def save(name, x, peak=.8, ogg=False):
    x = x - x.mean(); x = x / (np.abs(x).max() + 1e-9) * peak
    if not ogg: x[-200:] *= np.linspace(1, 0, 200)
    p = OUT / (name + ".wav")
    with wave.open(str(p), "wb") as w:
        w.setnchannels(1); w.setsampwidth(2); w.setframerate(SR); w.writeframes((x * 32767).astype("<i2").tobytes())
    if ogg:
        subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-i", str(p), "-c:a", "libvorbis", "-q:a", "4", str(p.with_suffix(".ogg"))], check=True); p.unlink()

# footsteps
for i in range(3):
    save(f"step_grass{i}", bp(N(.22), 500, 3800) * env(.22, .02, 24) + .5 * lp(N(.22), 200) * env(.22, .005, 35), .5)
    g = (R.rand(int(.28 * SR)) > .985) * R.randn(int(.28 * SR))
    save(f"step_snow{i}", bp(g, 700, 4500) * 3 * env(.28, .05, 12) + .25 * bp(N(.28), 900, 2600) * env(.28, .04, 14), .5)
    save(f"step_stone{i}", bp(N(.14), 1200, 5000) * env(.14, .001, 60) + sweep(.14, 220, 90, 60) * env(.14, .001, 45), .5)
    save(f"step_wood{i}", sweep(.2, 210 + 25 * i, 120, 40) * env(.2, .002, 28) + .2 * bp(N(.2), 300, 1500) * env(.2, .002, 40), .55)
    save(f"step_water{i}", bp(N(.4), 400, 2400) * env(.4, .05, 10) + .4 * sweep(.4, 300, 800, 9) * env(.4, .06, 14), .5)
    save(f"chop{i}", sweep(.35, 420 - 30 * i, 130, 45) * env(.35, .001, 20) + .8 * bp(N(.35), 600, 3500) * env(.35, .001, 38), .8)
    save(f"mine{i}", sum(np.sin(2 * np.pi * f * T(.5)) * np.exp(-T(.5) * k) for f, k in ((2100 + 90 * i, 18), (3350, 25), (5230, 32))) * .4 + bp(N(.5), 800, 6000) * env(.5, .001, 45), .7)
    save(f"hit{i}", lp(N(.25), 900) * env(.25, .002, 24) * 2 + sweep(.25, 160, 60, 30) * env(.25, .002, 18), .8)
# weapons
def gun(d, body, bright, tail):
    x = hp(N(d), 200) * env(d, .0004, bright) * 1.2 + lp(N(d), 1100) * env(d, .001, body) * 3 + sweep(d, 170, 38, 22) * env(d, .001, 12) * 1.4
    return np.tanh(verb(np.tanh(x * 1.5), tail, .55, 2200) * 1.3)
save("revolver", gun(.6, 16, 40, 1.4), .85); save("rifle", gun(.8, 10, 26, 2.4), .95); save("shotgun", gun(.8, 8, 20, 1.8), .95)
def click(f, k=90): return bp(N(.1), f, f * 2.2) * env(.1, .0005, k)
save("dry", click(2000), .4)
save("reload", mix(.55, (0, click(1500)), (.12, click(900, 50)), (.36, click(2200)), (.42, click(1100, 60))), .5)
save("bolt", mix(.6, (0, click(1400)), (.14, bp(N(.12), 1500, 4000) * env(.12, .05, 20) * .5), (.34, click(1000, 50))), .5)
save("bow_draw", bp((R.rand(int(.7 * SR)) > .99) * N(.7), 400, 1800) * np.linspace(.3, 1, int(.7 * SR)), .3)
save("bow", sweep(.4, 190, 110, 12) * env(.4, .001, 14) + bp(N(.4), 1000, 5000) * env(.4, .004, 22) * .5, .6)
save("swing", bp(N(.3), 500, 2200) * np.sin(np.pi * T(.3) / .3) ** 3, .4)
save("pickup", mix(.25, (0, sweep(.12, 500, 700, 20) * env(.12, .005, 26)), (.05, bp(N(.12), 1500, 4000) * env(.12, .01, 40) * .4)), .4)
save("craft", mix(.9, (0, sweep(.2, 300, 150, 30) * env(.2, .001, 25)), (.22, sweep(.2, 330, 160, 30) * env(.2, .001, 25)), (.48, sweep(.3, 260, 120, 30) * env(.3, .001, 16)), (.48, click(1800))), .6)
save("build", mix(.6, (0, sweep(.4, 180, 70, 24) * env(.4, .001, 13)), (0, bp(N(.3), 300, 2000) * env(.3, .001, 26)), (.2, click(700, 40))), .8)
save("break", verb(bp(N(.5), 250, 2600) * env(.5, .001, 11) + sweep(.5, 200, 50, 14) * env(.5, .001, 9), .6, .3), .8)
save("treefall", mix(2.6, (0, bp((R.rand(int(1.6 * SR)) > .996) * N(1.6), 250, 2000) * 4 * np.linspace(.4, 1, int(1.6 * SR))), (1.3, lp(N(1.2), 600) * env(1.2, .01, 4) * 3), (1.2, bp(N(1.3), 800, 4000) * env(1.3, .2, 3.5) * .7)), .8)
save("eat", mix(.8, *[(k * .2, bp(N(.12), 600, 2800) * env(.12, .01, 32)) for k in range(4)]), .5)
save("drink", mix(1., *[(k * .28, sweep(.2, 240, 520, 12) * env(.2, .03, 18)) for k in range(3)]), .5)
save("hurt", lp(sum(np.sin(2 * np.pi * np.cumsum((150 - 50 * T(.4)) * h) / SR) / h for h in range(1, 9)), 1100) * env(.4, .02, 9) + .3 * bp(N(.4), 300, 1500) * env(.4, .02, 12), .6)
save("heart", mix(1., (0, sweep(.2, 80, 45, 15) * env(.2, .01, 18)), (.26, sweep(.2, 70, 40, 15) * env(.2, .01, 20))), .7)
save("click", click(2600, 120), .25)
save("splash", bp(N(1.), 300, 3000) * env(1., .01, 5), .6)
save("ignite", bp(N(1.1), 150, 2200) * env(1.1, .12, 3.6), .6)
save("thunder", verb(lp(N(3.5), 260) * (env(3.5, .02, 1.2) + .6 * np.roll(env(3.5, .1, 1.6), int(.6 * SR))), 3, .6, 600), .95)
save("howl", verb(sum(np.sin(2 * np.pi * np.cumsum((330 + 210 * np.sin(np.pi * np.clip(T(2.8) / 2.6, 0, 1)) ** .5 + 5 * np.sin(33 * T(2.8))) * h) / SR) / h ** 1.8 for h in range(1, 5)) * np.sin(np.pi * T(2.8) / 2.8) ** .6, 2.5, .8, 2000), .6)
def growl(d, f, rough, br):
    t = T(d); ph = 2 * np.pi * np.cumsum(f * (1 + .06 * lp(N(d), 8) * 20)) / SR
    x = np.sign(np.sin(ph)) * .5 + np.sin(ph * 2.01) * .5
    return (bp(x, 90, br) * (1 + rough * np.sin(2 * np.pi * 27 * t)) + .25 * bp(N(d), 300, br)) * np.sin(np.pi * t / d) ** .7
save("growl", growl(1.1, 75, .7, 900), .6); save("roar", verb(growl(1.7, 58, .8, 1300), 1.2, .4), .85); save("snort", growl(.45, 120, .4, 1600), .5)
save("yelp", sweep(.35, 900, 380, 8) * env(.35, .01, 9), .45)
def spook(d, f0, f1):
    t = T(d); y = 0
    for det in (1, 1.013, .749, 1.498): y = y + np.sin(2 * np.pi * np.cumsum((f0 + (f1 - f0) * t / d) * det * (1 + .02 * np.sin(39 * t))) / SR)
    return verb((y * .4 + bp(N(d), 700, 2600) * .7) * np.sin(np.pi * t / d) ** 1.2, 1.8, .8, 2600)
save("hollow_idle", spook(1.6, 150, 95), .5); save("hollow_scream", spook(1.1, 420, 900), .75); save("hollow_die", spook(1.5, 380, 60), .65)
save("boss", verb(spook(2.6, 120, 45) + 0, 2, .5), .9)
def chime(fs, gap, k=2.4):
    return verb(mix(3.2, *[(i * gap, sum(np.sin(2 * np.pi * f * h * T(2.4)) * np.exp(-T(2.4) * k * h) / h ** 1.6 for h in (1, 2, 3.01))) for i, f in enumerate(fs)]), 2.4, .5, 4000)
save("discover", chime([293.7, 440, 587.3, 740], .16), .6); save("relic", chime([329.6, 493.9, 659.3, 830.6, 987.8], .13), .6)
save("beacon", verb(mix(4., (0, lp(N(3.5), 900) * env(3.5, .3, 1.2) * 1.5), (.2, chime([146.8, 220, 293.7, 440, 587.3], .2, 1.2))), 3, .5), .85)
save("death", chime([220, 207.7, 164.8, 110], .38, 1.4), .6)
# ambience loops
t = T(21)
save("wind", loop(bp(N(21), 120, 700) * (1 + .7 * np.sin(2 * np.pi * t / 7) + .4 * np.sin(2 * np.pi * t / 3.1)) + .3 * bp(N(21), 500, 1300) * (1 + np.sin(2 * np.pi * t / 5)), 1), .5, True)
save("rain", loop(hp(N(9), 900) * .5 + bp(N(9), 300, 1200) * .5 + bp((R.rand(9 * SR) > .997) * N(9), 1000, 6000) * 2.5, 1), .5, True)
save("fire", loop(lp(N(9), 380) * 1.2 + bp((R.rand(9 * SR) > .9993) * N(9), 800, 7000) * 9 + .15 * bp(N(9), 500, 2500), 1), .6, True)
save("waves", loop(bp(N(21), 150, 1500) * (.12 + np.sin(np.pi * t / 7) ** 4) , 1), .5, True)
def bird(f, n, r2, k): return mix(n * r2 + .3, *[(i * r2, sweep(.12, f * (1 + .25 * R.rand()), f * (.8 + .4 * R.rand()), k) * env(.12, .015, 22)) for i in range(n)])
parts = [(R.uniform(0, 27), bird(R.uniform(2300, 5200), R.randint(2, 7), R.uniform(.09, .2), R.uniform(6, 25)) * R.uniform(.15, 1)) for _ in range(34)]
save("birds", loop(verb(mix(31, *parts), 1.6, .5, 6000)[:31 * SR], 1), .45, True)
t = T(17); cr = sum(np.sin(2 * np.pi * f * t) * np.clip(np.sin(2 * np.pi * r1 * t), 0, 1) ** 2 * (np.sin(2 * np.pi * t / p + i) > -.2) for i, (f, r1, p) in enumerate(((4200, 14, 1.9), (4650, 11, 2.6), (3900, 17, 3.3))))
owl = mix(17, *[(a, sweep(.4, 400, 340, 6) * env(.4, .06, 6) * 1.6) for a in (5, 5.5, 5.8, 13)])
save("night", loop(lp(cr, 6000) * .35 + verb(owl, 2, .7, 1500)[:17 * SR], 1), .3, True)
drone = sum(np.sin(2 * np.pi * f * T(21) + np.sin(2 * np.pi * T(21) / p)) for f, p in ((55, 7), (82.4, 10), (58.3, 5)))
drips = mix(21, *[(R.uniform(0, 19), sweep(.1, 1700, 900, 30) * env(.1, .002, 40)) for _ in range(9)])
save("cave", loop(verb(lp(drone, 300) * .25 + bp(N(21), 80, 260) * .3 + drips, 2.5, .8, 2500)[:21 * SR], 1), .5, True)
# music: slow generative pieces
def pad(f, d, br=5):
    t = T(d); y = sum(np.sin(2 * np.pi * f * dt * h * t + R.rand() * 6) / h ** 1.7 for dt in (.997, 1, 1.004) for h in range(1, br)); return y * np.sin(np.pi * t / d) ** .8
def pluck(f, d=3.0): t = T(d); return sum(np.sin(2 * np.pi * f * h * t) * np.exp(-t * (1.5 + h * 1.1)) / h ** 1.3 for h in range(1, 6))
def m(n): return 440 * 2 ** ((n - 69) / 12)
def piece(name, chords, scale, bar, dens, br, seed, perc=False):
    rr = np.random.RandomState(seed); L = bar * len(chords); ev = []
    for i, c in enumerate(chords):
        for n in c: ev.append((i * bar, pad(m(n), bar * 1.35, br) * .16))
        for b in range(8):
            if rr.rand() < dens: ev.append((i * bar + b * bar / 8, pluck(m(rr.choice(scale))) * rr.uniform(.14, .34)))
        if perc:
            for b in range(8): ev.append((i * bar + b * bar / 8, sweep(.35, 105, 42, 20) * env(.35, .002, 9) * (.9 if b % 4 == 0 else .4 if b % 2 == 0 or rr.rand() < .4 else 0)))
    y = verb(mix(L + 4, *ev), 3.2, .5, 3500)[:int((L + 4) * SR)]
    save(name, loop(y, 4), .6, True)
D = [62, 64, 66, 69, 71, 74, 76, 78, 81]
piece("music_day", [(38, 57, 62, 66), (43, 55, 62, 71), (35, 54, 62, 69), (45, 57, 61, 64), (38, 57, 66, 69), (40, 55, 59, 67), (43, 59, 62, 66), (45, 57, 62, 64)], D, 7, .42, 5, 3)
piece("music_night", [(38, 53, 57, 64), (34, 53, 58, 62), (43, 50, 58, 65), (33, 52, 57, 61), (38, 53, 60, 64), (41, 48, 57, 64)], [62, 64, 65, 69, 72, 74], 8.5, .22, 4, 5)
piece("music_deep", [(26, 50, 51, 57), (27, 51, 55, 58), (26, 50, 56, 57), (24, 48, 51, 55)], [62, 63, 69, 70, 74], 10, .14, 3, 6)
piece("music_fight", [(38, 50, 53), (38, 50, 56), (34, 46, 53), (33, 45, 52), (38, 50, 53), (41, 48, 53), (34, 46, 50), (33, 49, 52)], [62, 65, 68, 69, 74], 2.6, .5, 6, 8, True)
piece("music_title", [(38, 57, 62, 65), (34, 53, 58, 65), (41, 53, 60, 69), (36, 55, 60, 64), (38, 57, 62, 69), (43, 55, 58, 62), (34, 53, 62, 65), (45, 57, 61, 64)], [62, 65, 67, 69, 72, 74, 77], 6.5, .5, 5, 8)
