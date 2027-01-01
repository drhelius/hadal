import glob, os, zlib
import numpy as np
from PIL import Image
from scipy.ndimage import label

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
ENV = os.path.join(ROOT, "assets/env")
BRIEF = [0x103050, 0x080810, 0x283828, 0x586848, 0xC0A870, 0xD86028, 0xE8E8D0, 0xA0FFE0]
RGB = np.array([[c >> 16, c >> 8 & 255, c & 255] for c in BRIEF], np.uint8)
NEAR = np.array([
    [0, 9, 9, 9, 9, 9, 9, 9],
    [9, 0, 1, 3, 5, 4, 7, 9],
    [9, 1, 0, 1, 3, 3, 5, 9],
    [9, 3, 1, 0, 1, 2, 3, 9],
    [9, 5, 3, 1, 0, 2, 1, 4],
    [9, 4, 3, 2, 2, 0, 3, 4],
    [9, 7, 5, 3, 1, 3, 0, 2],
    [9, 9, 9, 9, 4, 4, 2, 0]], float)


def rng_for(*key):
    return np.random.default_rng(zlib.crc32(repr(key).encode()))


def to_pens(im):
    a = np.array(im.convert("RGB")).astype(int)
    d = ((a[:, :, None] - RGB.astype(int)) ** 2).sum(-1)
    p = d.argmin(-1).astype(np.uint8)
    if im.mode == "RGBA":
        p[np.array(im)[:, :, 3] < 128] = 0
    return p


def load(name):
    return to_pens(Image.open(os.path.join(ENV, name + ".png")))


def names(pattern):
    return sorted(os.path.basename(p)[:-4] for p in glob.glob(os.path.join(ENV, pattern + ".png")))


def repair(t, limit=4):
    t = t.copy()
    while True:
        cnt = np.bincount(t.ravel(), minlength=8)
        used = np.flatnonzero(cnt)
        if len(used) <= limit:
            return t
        best = None
        for a in used:
            if a == 0:
                continue
            for b in used:
                if a != b and b != 0:
                    w = 6 if a == 7 else 1
                    c = cnt[a] * NEAR[a][b] * w
                    if best is None or c < best[0]:
                        best = (c, a, b)
        t[t == best[1]] = best[2]


def vcut(a, b, w):
    """blend left strip b over a with a minimal vertical seam inside the first w columns"""
    h = a.shape[0]
    e = NEAR[a[:, :w], b[:, :w]] + np.random.default_rng(1).random((h, w)) * .2
    e[:, 0] += 1.5
    c = e.copy()
    for y in range(1, h):
        p = np.pad(c[y - 1], 1, constant_values=1e9)
        c[y] += np.minimum(np.minimum(p[:-2], p[1:-1]), p[2:])
    out = a.copy()
    x = int(c[-1].argmin())
    for y in range(h - 1, -1, -1):
        out[y, :x + 1] = b[y, :x + 1]
        if y:
            lo = max(0, x - 1)
            x = lo + int(c[y - 1, lo:min(w, x + 2)].argmin())
    return out


def frame(a, p, w=6):
    for _ in range(4):
        a, p = vcut(a, p, w), p
        a, p = np.rot90(a), np.rot90(p)
    return a


def wrap(tex, y, x, n=32, o=10):
    big = np.take(np.take(tex, range(y, y + n + o), 0, mode="wrap"), range(x, x + n + o), 1, mode="wrap")
    big = vcut(big[:, :n], big[:, n:], o).T
    return vcut(big[:, :n], big[:, n:], o).T


def blobs(deep):
    """keep only the specks of the deep texture that do not touch a cell border, so cells can be mixed freely"""
    out = []
    for y in (0, 16):
        for x in (0, 16):
            t = deep[y:y + 16, x:x + 16].copy()
            bg = np.bincount(t.ravel()).argmax()
            l, n = label(t != bg, np.ones((3, 3)))
            edge = set(np.concatenate([l[0], l[-1], l[:, 0], l[:, -1]]))
            for k in edge - {0}:
                t[l == k] = bg
            out.append(t)
    return out


class ZoneArt:
    def __init__(self, z):
        self.z = z
        self.tex = load(f"tex_{z}")
        self.deep = load(f"deep_{z}")
        self.top = load(f"top_{z}")
        self.bot = load(f"bot_{z}")
        self.tex32 = self.shrink(self.tex)
        self.dpatches = blobs(self.deep)
        self.dbg = int(np.bincount(self.deep.ravel()).argmax())
        self.decos = {n: load(n) for n in names(f"deco_{z}_*")}
        self.hangs = {n: load(n) for n in names(f"hang_{z}_*")}

    def shrink(self, tex):
        best = None
        want = np.bincount(tex.ravel(), minlength=8) / tex.size
        for y in range(0, 64, 8):
            for x in range(0, 64, 8):
                p = wrap(tex, y, x)
                seam = NEAR[p[0], p[-1]].sum() + NEAR[p[:, 0], p[:, -1]].sum()
                c = seam + np.abs(np.bincount(p.ravel(), minlength=8) / p.size - want).sum() * 150
                if best is None or c < best[0]:
                    best = (c, p)
        return best[1]

    def base(self, y, x):
        return self.tex32[(y & 1) * 16:(y & 1) * 16 + 16, (x & 1) * 16:(x & 1) * 16 + 16]
