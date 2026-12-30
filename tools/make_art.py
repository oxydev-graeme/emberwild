"""Draws the leaf, grass and noise textures. Run: python tools/make_art.py [function names]"""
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

def pack(name, h, rough, depth, blur=0.0):
    """Surface map from a height field: RG normal, B roughness (0.5 is neutral), A ambient occlusion."""
    if blur: h = gaussian_filter(h, blur, mode="wrap")
    gx = (np.roll(h, -1, 1) - np.roll(h, 1, 1)) * depth; gy = (np.roll(h, -1, 0) - np.roll(h, 1, 0)) * depth
    l = np.sqrt(gx * gx + gy * gy + 1)
    ao = np.ones_like(h)
    for r, k in ((3, 1.2), (9, 1.6), (22, 1.2)): ao -= np.clip(gaussian_filter(h, r, mode="wrap") - h, 0, 1) * k
    out = np.dstack([-gx / l * .5 + .5, -gy / l * .5 + .5, np.clip(rough, 0, 1), np.clip(ao, .15, 1)])
    Image.fromarray((out * 255).round().astype(np.uint8), "RGBA").save(OUT / (name + ".png"))

def cells(n, count, seed):
    """Tileable distances to the nearest and second nearest of `count` points."""
    from scipy.spatial import cKDTree
    p = np.random.RandomState(seed).rand(count, 2) * n
    y, x = np.mgrid[0:n, 0:n]
    d, i = cKDTree(p, boxsize=n).query(np.stack([x.ravel(), y.ravel()], 1), k=2)
    return d[:, 0].reshape(n, n), d[:, 1].reshape(n, n), i[:, 0].reshape(n, n)

def surfaces():
    n = 512; fine = tileable(n, [(2, 1), (1, .6)], 21); mid = tileable(n, [(12, 1), (5, .5)], 22); big = tileable(n, [(46, 1), (20, .5)], 23)
    # soil: crumbs and small stones
    a, b, i = cells(n, 420, 24); keep = np.random.RandomState(25).rand(420)[i]
    peb = np.clip(1 - (a / 11) ** 2, 0, 1) ** .5 * (keep > .62)
    pack("map_soil", mid * .55 + fine * .22 + peb * .42, .62 + fine * .2 - peb * .4, 7)
    # rock: broken plates with cracks between them
    a, b, i = cells(n, 46, 26); a2, b2, _ = cells(n, 260, 27); tone = np.random.RandomState(28).rand(46)[i]
    crack = np.clip((b - a) / 7, 0, 1) * .7 + np.clip((b2 - a2) / 4, 0, 1) * .3
    h = crack * .35 + big * .5 + mid * .3 + fine * .13 + tone * .12
    pack("map_rock", h, .3 + (1 - crack) * .4 + fine * .3, 9, .7)
    # sand: wind ripples
    y, x = np.mgrid[0:n, 0:n] / n
    w = np.sin((y * 14 + (big - .5) * 3.2) * math.tau) * .5 + .5
    pack("map_sand", w ** 1.5 * .3 + fine * .12 + mid * .12, .45 + fine * .4, 8)
    # bark and wood: fissures along the grain
    rs = np.random.RandomState(29)
    def grain(sy, sx):
        g = gaussian_filter(rs.randn(n, n), (sy, sx), mode="wrap"); return (g - g.mean()) / g.std()
    fis = np.clip(np.abs(grain(46, 5)) * 1.3, 0, 1); h = fis * .55 + grain(30, 1.6) * .05 + mid * .2 + fine * .05
    pack("map_bark", h, .35 + (1 - fis) * .4 + fine * .2, 7, .6)
    # hide: soft pores and creases
    a, b, i = cells(n, 2600, 30)
    pack("map_hide", np.clip((b - a) / 5, 0, 1) * .16 + mid * .2 + fine * .08, .4 + mid * .3, 5, .7)

def leaf_maps():
    for name in ("leaf_broad", "leaf_pine", "leaf_willow", "leaf_palm", "fern"):
        im = np.array(Image.open(OUT / (name + ".png"))).astype(np.float32) / 255
        al = im[..., 3]; h = gaussian_filter(im[..., :3].mean(-1), .8) + gaussian_filter(al, 2.0) * .5
        gy, gx = np.gradient(h); gx *= 5; gy *= 5; l = np.sqrt(gx * gx + gy * gy + 1)
        thick = np.clip(gaussian_filter(al, 7), 0, 1)
        ao = np.clip(.45 + (h - gaussian_filter(h, 9)) * 2 + .4, .3, 1)
        Image.fromarray((np.dstack([-gx / l * .5 + .5, -gy / l * .5 + .5, 1 - thick * .8, ao]) * 255).astype(np.uint8), "RGBA").save(OUT / f"map_{name}.png")

def sky():
    """HDR cloud panorama, upper half of the sky. R sunlight that reaches the eye, G sky light, B cover.
    The sky shader tints it with the live sun and sky and turns it to follow the sun (baked at azimuth 0)."""
    import cv2
    from scipy.ndimage import map_coordinates
    nx, nz = 320, 40; P, B0, H = 13000.0, 1300.0, 1500.0
    rs = np.random.RandomState(41); vol = np.zeros((nx, nx, nz), np.float32)
    for s, amp in ((20, 1), (9, .62), (4, .36), (1.8, .17)):
        g = gaussian_filter(rs.randn(nx, nx, nz).astype(np.float32), (s, s, min(s, 8) * .8), mode="wrap"); vol += amp * (g - g.mean()) / g.std()
    vol /= vol.std(); z = np.linspace(0, 1, nz)
    prof = np.clip(z / .12, 0, 1) * np.clip((1 - z) / .75, 0, 1) ** .6
    den = np.clip(vol - (.35 + 1.1 * (1 - prof)), 0, 1.3) * .0075
    # sunlight reaching each cell, walking towards a sun 36 degrees up
    el = math.radians(36); tau = np.zeros_like(den); ds = 95.0
    g = np.meshgrid(np.arange(nx), np.arange(nx), np.arange(nz), indexing="ij")
    for k in range(1, 11):
        q = [g[0] + math.cos(el) * ds * k / P * nx, g[1], g[2] + math.sin(el) * ds * k / H * (nz - 1)]
        q[0] = q[0] % nx; tau += np.where(q[2] < nz - 1, map_coordinates(den, q, order=1, mode="grid-wrap"), 0) * ds
    lit = np.exp(-tau) * .72 + np.exp(-tau * .22) * .28
    W, Hh = 2048, 512
    phi = (np.arange(W) + .5) / W * math.tau; e = (np.arange(Hh)[::-1] + .5) / Hh * math.pi / 2
    E, PH = np.meshgrid(e, phi, indexing="ij"); se = np.sin(E) + .035
    T = np.ones((Hh, W), np.float32); R = np.zeros_like(T); G = np.zeros_like(T); N = 44
    jit = rs.rand(Hh, W)
    for k in range(N):
        zz = (k + jit) / N; d = (B0 + zz * H) / se
        x = (np.cos(PH) * np.cos(E) * d / P * nx) % nx; y = (np.sin(PH) * np.cos(E) * d / P * nx) % nx
        c = [x, y, zz * (nz - 1)]
        dd = map_coordinates(den, c, order=1, mode="grid-wrap"); a = 1 - np.exp(-dd * np.minimum(H / N / se, 260))
        R += T * a * map_coordinates(lit, c, order=1, mode="grid-wrap"); G += T * a * (.35 + .65 * zz); T *= 1 - a
    cov = 1 - T; inv = 1 / np.maximum(cov, .02)
    im = np.dstack([R * inv * 2.2, G * inv, cov]).astype(np.float32)
    for i in range(3): im[..., i] = gaussian_filter(im[..., i], .7, mode=("nearest", "wrap"))
    cv2.imwrite(str(OUT / "sky.hdr"), im[..., ::-1])

ALL = (broad, pine, willow, palm, fern, flower, noise, soft, icon, surfaces, leaf_maps, sky)
if __name__ == "__main__":
    import sys
    for f in ALL:   # python tools/make_art.py [name ...]
        if len(sys.argv) < 2 or f.__name__ in sys.argv[1:]: f()
