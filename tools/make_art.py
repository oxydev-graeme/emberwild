"""Draws the leaf, grass and noise textures. Run: python tools/make_art.py"""
import math, random
import numpy as np
from PIL import Image, ImageDraw, ImageFilter
from scipy.ndimage import gaussian_filter, distance_transform_edt
from pathlib import Path
OUT = Path(__file__).resolve().parent.parent / "art"
SS = 3

def leaf(d, x, y, ang, L, W, col):
    pts = []
    for i in range(13):
        t = i / 12
        w = W * math.sin(math.pi * t ** 0.8)
        pts.append((t * L, w))
    pts += [(p[0], -p[1]) for p in reversed(pts)]
    c, s = math.cos(ang), math.sin(ang)
    P = [((x + px * c - py * s) * SS, (y + px * s + py * c) * SS) for px, py in pts]
    d.polygon(P, fill=col)
    v = tuple(min(255, int(k * 1.18)) for k in col[:3]) + (255,)
    d.line([(x * SS, y * SS), ((x + L * .9 * c) * SS, (y + L * .9 * s) * SS)], fill=v, width=SS)

def bleed(img):
    a = np.array(img).astype(np.float32)
    mask = a[..., 3] > 40
    idx = distance_transform_edt(~mask, return_distances=False, return_indices=True)
    a[..., :3] = a[..., :3][idx[0], idx[1]]
    return Image.fromarray(a.astype(np.uint8), "RGBA")

def save(img, name, size):
    img = img.resize(size, Image.LANCZOS)
    bleed(img).save(OUT / name)

def new(w, h):
    im = Image.new("RGBA", (w * SS, h * SS), (0, 0, 0, 0))
    return im, ImageDraw.Draw(im)

def grey(v, r): 
    k = int(max(60, min(255, v + r.uniform(-18, 18))))
    return (k, k, k, 255)

def broad():
    r = random.Random(1); im, d = new(256, 256)
    for i in range(260):
        q = i / 260
        rad = 108 * math.sqrt(r.random()) * (1.05 - .25 * q)
        a = r.uniform(0, math.tau)
        x, y = 128 + rad * math.cos(a), 128 + rad * math.sin(a)
        leaf(d, x, y, a + r.uniform(-1, 1), r.uniform(17, 27), r.uniform(5, 8), grey(105 + 120 * q, r))
    save(im, "leaf_broad.png", (256, 256))

def pine():
    r = random.Random(2); im, d = new(256, 256)
    def twig(x, y, ang, L, depth):
        n = int(L / 2.1)
        for i in range(n):
            t = i / n
            px, py = x + math.cos(ang) * L * t, y + math.sin(ang) * L * t
            for s in (-1, 1):
                a = ang + s * r.uniform(.6, 1.0)
                l = r.uniform(9, 14) * (1.1 - .6 * t)
                g = grey(110 + 90 * t + r.uniform(0, 40), r)
                d.line([(px * SS, py * SS), ((px + math.cos(a) * l) * SS, (py + math.sin(a) * l) * SS)], fill=g, width=int(1.9 * SS))
        if depth:
            for i in range(9):
                t = .06 + i * .1
                for s in (-1, 1):
                    twig(x + math.cos(ang) * L * t, y + math.sin(ang) * L * t, ang + s * r.uniform(.75, .95), (1 - t) * L * .48 + 12, 0)
        d.line([(x * SS, y * SS), ((x + math.cos(ang) * L * .9) * SS, (y + math.sin(ang) * L * .9) * SS)], fill=(88, 70, 58, 255), width=int((2.4 if depth else 1.4) * SS))
    twig(128, 4, math.pi / 2, 238, 1)
    save(im, "leaf_pine.png", (256, 256))

def willow():
    r = random.Random(3); im, d = new(256, 256)
    for i in range(17):
        x = 14 + i * 14.2 + r.uniform(-4, 4); L = r.uniform(170, 248)
        ph = r.uniform(0, 6); y = 0
        while y < L:
            px = x + math.sin(y * .018 + ph) * 6
            for s in (-1, 1):
                leaf(d, px, y, math.pi / 2 + s * r.uniform(.3, .75), r.uniform(12, 19), 2.8, grey(120 + 90 * y / L, r))
            y += 6.5
    save(im, "leaf_willow.png", (256, 256))

def palm():
    r = random.Random(4); im, d = new(128, 256)
    for i in range(64):
        t = i / 64
        y = 6 + 240 * t
        l = 58 * math.sin(math.pi * min(1, .16 + t * .86)) + 6
        for s in (-1, 1):
            a = math.pi / 2 - s * (1.12 - .5 * t)
            leaf(d, 64, y, a, l, 3.4, grey(150 + 60 * t, r))
    d.line([(64 * SS, 0), (64 * SS, 246 * SS)], fill=(200, 200, 170, 255), width=3 * SS)
    save(im, "leaf_palm.png", (128, 256))

def fern():
    r = random.Random(5); im, d = new(256, 256)
    for k in range(7):
        a0 = -math.pi / 2 + (k - 3) * .36
        L = 215 - abs(k - 3) * 14
        for i in range(34):
            t = i / 34
            a = a0 + (k - 3) * .22 * t
            x = 128 + math.cos(a) * L * t; y = 252 + math.sin(a) * L * t
            l = 34 * (1 - t) ** .7 * min(1, .3 + t * 4)
            for s in (-1, 1):
                leaf(d, x, y, a + s * 1.05, l, 3.3, grey(110 + 90 * t, r))
    save(im, "fern.png", (256, 256))

def flower():
    r = random.Random(6); im, d = new(128, 128)
    for k in range(6):
        x0 = 64 + r.uniform(-14, 14); x = 64 + (k - 2.5) * 19; y = r.uniform(16, 52)
        d.line([(x0 * SS, 127 * SS), ((x0 + x) / 2 * SS, 84 * SS), (x * SS, y * SS)], fill=(60, 105, 45, 255), width=2 * SS)
        for p in range(6):
            leaf(d, x, y, p * math.tau / 6 + k, 12, 4.6, (255, 255, 255, 255))
        d.ellipse([(x - 4) * SS, (y - 4) * SS, (x + 4) * SS, (y + 4) * SS], fill=(235, 180, 50, 255))
    save(im, "flower.png", (128, 128))

def tileable(n, octs, seed, pw=1.0):
    rs = np.random.RandomState(seed); out = np.zeros((n, n))
    for o, amp in octs:
        out += amp * (lambda z: (z - z.mean()) / z.std())(gaussian_filter(rs.randn(n, n), o, mode="wrap"))
    out = (out - out.min()) / (out.max() - out.min())
    return out ** pw

def noise():
    n = 256
    a = tileable(n, [(24, 1), (10, .6), (4, .35)], 1)
    b = tileable(n, [(3, 1), (1.3, .6), (.7, .4)], 2)
    c = np.abs(tileable(n, [(9, 1), (4, .5), (2, .2)], 3) - .5) * 2
    c = np.clip(c * 1.6, 0, 1)
    e = tileable(n, [(40, 1), (16, .5), (6, .25), (2.5, .12)], 4)
    Image.fromarray((np.dstack([a, b, c, e]) * 255).astype(np.uint8), "RGBA").save(OUT / "noise.png")

def soft():
    n = 64; y, x = np.mgrid[0:n, 0:n]; d = np.hypot(x - 31.5, y - 31.5) / 32
    a = np.clip(1 - d, 0, 1) ** 1.6
    Image.fromarray(np.dstack([np.full((n, n, 3), 255), a * 255]).astype(np.uint8), "RGBA").save(OUT / "soft.png")
    s = tileable(n, [(7, 1), (3, .5)], 9) * a * 1.5
    Image.fromarray(np.dstack([np.full((n, n, 3), 255), np.clip(s, 0, 1) * 255]).astype(np.uint8), "RGBA").save(OUT / "smoke.png")

def icon():
    n = 256; im, d = new(n, n)
    d.ellipse([8 * SS, 8 * SS, 248 * SS, 248 * SS], fill=(18, 28, 34, 255))
    for x, h in ((62, 110), (98, 140), (160, 146), (196, 112)):
        for k in range(4):
            w = 34 - k * 6; y = 206 - k * h / 5
            d.polygon([((x - w) * SS, y * SS), ((x + w) * SS, y * SS), (x * SS, (y - h * .42) * SS)], fill=(28, 62, 58, 255))
    for w, h, c in ((40, 120, (214, 84, 30)), (28, 88, (244, 146, 44)), (14, 50, (255, 226, 130))):
        P = []
        for i in range(41):
            t = i / 40 * math.tau
            r = (1 - math.cos(t)) / 2
            P.append(((128 + w * math.sin(t) * (r ** .7)) * SS, (212 - h * (1 - r)) * SS))
        d.polygon(P, fill=c + (255,))
    im = im.resize((n, n), Image.LANCZOS); im.save(OUT / "icon.png"); im.save(OUT / "icon.ico", sizes=[(16, 16), (32, 32), (48, 48), (128, 128), (256, 256)])

for f in (broad, pine, willow, palm, fern, flower, noise, soft, icon): f()
