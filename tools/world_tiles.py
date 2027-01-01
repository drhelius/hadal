import numpy as np
from PIL import Image, ImageDraw
from scipy.ndimage import gaussian_filter1d
from world_art import *

PERIM = ["TL", "T", "TR", "R", "BR", "B", "BL", "L"]
CPOS = {"TL": (0, 0), "TR": (16, 0), "BR": (16, 16), "BL": (0, 16)}
BIT = {"TL": 0, "TR": 1, "BL": 2, "BR": 3}
BUMP = {0: 1.3, 1: 1.5, 2: 1.3, 3: 1.6, 4: .9, 5: 1.7, 6: 1.5, 7: 1.1}
ROUND = {0: .5, 1: .5, 2: .45, 3: .35, 4: .6, 5: .55, 6: .6, 7: .45}


def edge_pos(name, lv):
    return {"T": (lv, 0), "B": (lv, 16), "L": (0, lv), "R": (16, lv)}[name]


def curve(shape, levels, z, var):
    """shape: 4 corner bits (TL TR BL BR), levels: crossing per edge; returns polygon and curve oriented solid->open"""
    solid = {c: shape >> BIT[c] & 1 for c in CPOS}
    n = len(PERIM)
    a = b = None
    for i in range(0, n, 2):
        c0, e, c1 = PERIM[i], PERIM[i + 1], PERIM[(i + 2) % n]
        if solid[c0] and not solid[c1]:
            a = i + 1
        if solid[c1] and not solid[c0]:
            b = i + 1
    pa = np.array(edge_pos(PERIM[a], levels[PERIM[a]]), float)
    pb = np.array(edge_pos(PERIM[b], levels[PERIM[b]]), float)
    ks = bin(shape).count("1")
    mid = (pa + pb) / 2
    ctrl = mid
    if ks in (1, 3):
        x = pa[0] if PERIM[a] in "TB" else pb[0]
        y = pa[1] if PERIM[a] in "LR" else pb[1]
        cor = np.array([x, y])
        ctrl = mid + (cor - mid) * ROUND[z] * (1 if ks == 1 else .7)
    t = np.linspace(0, 1, 49)[:, None]
    c = (1 - t) ** 2 * pa + 2 * t * (1 - t) * ctrl + t * t * pb
    d = np.gradient(c, axis=0)
    ln = np.hypot(d[:, 0], d[:, 1])[:, None] + 1e-6
    nrm = np.stack([d[:, 1], -d[:, 0]], 1) / ln
    r = rng_for("curve", shape, tuple(sorted(levels.items())), z, var)
    s = sum(np.sin(np.pi * k * t[:, 0] + r.random() * 6.28) * r.normal() / k ** .6 for k in (2, 3, 5, 7))
    if z in (4, 6):
        s = np.sign(s) * np.minimum(np.abs(s) * 1.6, 1.1)
    env = np.sin(np.pi * t[:, 0]) ** .6
    length = min(1, np.hypot(*(pa - pb)) / 12)
    c = c + nrm * (s * env * BUMP[z] * length * (1.25 if shape in (5, 10) else .75))[:, None]
    c = np.clip(c, 0, 16)
    poly = []
    i = b
    while i != a:
        i = (i + 1) % n
        if i == a:
            break
        if i % 2 == 0:
            poly.append(CPOS[PERIM[i]])
    return poly + [tuple(p) for p in c], c


def terrain_mask(shape, levels, z, var):
    if shape == 15 or shape == 0:
        return np.full((16, 16), shape == 15), None
    poly, c = curve(shape, levels, z, var)
    im = Image.new("L", (128, 128))
    ImageDraw.Draw(im).polygon([(x * 8, y * 8) for x, y in poly], fill=255)
    m = np.array(im)[4::8, 4::8] > 0
    return m, c


def render_terrain(art, shape, levels, cy, cx):
    """art: ZoneArt; cy, cx: cell phase, 2 rows by 4 columns"""
    z = art.z
    r = rng_for("tile", z, shape, tuple(sorted(levels.items())), cy, cx)
    var, phase = cy * 4 + cx, cx
    base = art.base(cy, cx)
    top, bot = art.top[:, phase * 16:phase * 16 + 16], art.bot[:, phase * 16:phase * 16 + 16]
    if shape == 15:
        return base.copy(), np.ones((16, 16), bool)
    m, c = terrain_mask(shape, levels, z, var)
    out = np.where(m, base, 0).astype(np.uint8)
    yy, xx = np.mgrid[0:16, 0:16] + .5
    d2 = (xx[..., None] - c[:, 0]) ** 2 + (yy[..., None] - c[:, 1]) ** 2
    j = d2.argmin(-1)
    d = np.sqrt(d2.min(-1))
    t = np.gradient(c, axis=0)
    nn = np.stack([t[:, 1], -t[:, 0]], 1)
    nn = nn / (np.hypot(nn[:, 0], nn[:, 1])[:, None] + 1e-6)
    nn = gaussian_filter1d(nn, 3, axis=0, mode="nearest")
    probe = c[24] + nn[24] * 2.5
    inside = 0 <= probe[1] < 16 and 0 <= probe[0] < 16 and m[int(probe[1]), int(probe[0])]
    if inside:
        nn = -nn
    up = -nn[j, 1]
    for y in range(16):
        for x in range(16):
            if not m[y, x] or abs(up[y, x]) > .75:
                continue
            u, dd = up[y, x], d[y, x]
            if dd < 1.3:
                out[y, x] = 4 if u > .35 else 3 if u > -.2 else 1
            elif dd < 2.5:
                out[y, x] = 3 if u > .2 else 2 if u > -.2 else 1
            elif dd < 4 and u < -.3 and (x + y) & 1:
                out[y, x] = min(out[y, x], 2)
    for x in range(16):
        col = m[:, x]
        ys = np.flatnonzero(col)
        if not len(ys):
            continue
        cy = int(ys[0])
        if cy > 0 or shape == 12:
            if up[cy, x] > .62:
                k = 5 + int(r.integers(3))
                for dy in range(0, k):
                    if cy + dy < 16 and col[cy + dy]:
                        out[cy + dy, x] = top[8 + dy, x]
                n = min(cy, 8)
                for dy in range(1, (n if up[cy, x] > .86 else min(n, 1)) + 1):
                    src = 8 - int(np.ceil(dy * 8 / n))
                    out[cy - dy, x] = top[src if n < 8 else 8 - dy, x]
        cy = int(ys[-1])
        if (cy < 15 or shape == 3) and up[cy, x] < -.62:
            k = 4 + int(r.integers(3))
            for dy in range(0, k):
                if cy - dy >= 0 and col[cy - dy]:
                    out[cy - dy, x] = bot[7 - dy, x]
            n = min(15 - cy, 8)
            for dy in range(1, n + 1):
                src = 7 + int(np.ceil(dy * 8 / n))
                if out[cy + dy, x] == 0 or not m[cy + dy, x]:
                    out[cy + dy, x] = bot[min(15, src if n < 8 else 7 + dy), x]
    return repair(out), m


BAYER = np.array([[0, 8, 2, 10], [12, 4, 14, 6], [3, 11, 1, 9], [15, 7, 13, 5]])
BAYER = np.tile(BAYER, (4, 4)) / 16


def render_deepmix(art, shape, cy, cx):
    """solid cell where corner bits mark the lighter texture and the rest fades to the deep interior"""
    a = art.base(cy, cx).astype(int)
    w = np.array([shape >> i & 1 for i in range(4)], float).reshape(2, 2)
    v = (np.arange(16) + .5) / 16
    v = v * v * (3 - 2 * v)
    g = np.outer(1 - v, 1 - v) * w[0, 0] + np.outer(1 - v, v) * w[0, 1] + np.outer(v, 1 - v) * w[1, 0] + np.outer(v, v) * w[1, 1]
    drop = np.floor((1 - g) * 3.2 + BAYER * .9 - .25)
    out = np.maximum(a - np.maximum(drop, 0).astype(int), 1)
    return repair(np.where(g < .08, art.dbg, out).astype(np.uint8))
