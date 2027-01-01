import os, sys, time
import numpy as np
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from world_art import *
from world_tiles import *
from world_terrain import *
from world_dress import Dress
from world_pack import *
from world_ents import Ents

BUILD = os.path.join(ROOT, "build")
DEEP = np.random.default_rng(3).choice(5, (8, 8), p=[.07, .07, .07, .07, .72])


def pick(t, cuts, levels):
    return levels[int(np.searchsorted(cuts, t * 16))]


class World(Dress, Ents):
    def __init__(self):
        self.t = Terrain()
        self.zones = [ZoneArt(z) for z in range(8)]
        self.px = np.zeros((H * 16, W * 16), np.uint8)
        self.sub = np.zeros((H * 2, W * 2), bool)
        self.rock = np.zeros((H * 16, W * 16), bool)
        self.used = np.zeros((H, W), bool)
        self.cache = {}
        self.ents = []

    def close_pockets(self):
        t = self.t
        for _ in range(3):
            s = t.solid
            sub = np.zeros((H * 2, W * 2), bool)
            c = [s[:-1, :-1], s[:-1, 1:], s[1:, :-1], s[1:, 1:]]
            for q in range(4):
                sub[q >> 1::2, q & 1::2] = c[q]
            r = t.flood(sub, (SPAWN[0] * 16, SPAWN[1] * 16))
            rc = np.zeros((H * 2 + 2, W * 2 + 2), bool)
            rc[1:-1, 1:-1] = r
            near = rc[0::2, 0::2] | rc[1::2, 0::2] | rc[0::2, 1::2] | rc[1::2, 1::2]
            fill = ~s & ~near
            t.solid = s | fill
            t.clean()
            if not fill.any():
                break
        self.reach_cell = near[:-1, :-1] & near[1:, 1:]
        s = t.solid
        t.f = np.where(s & (t.f <= .05), .3, np.where(~s & (t.f >= -.05), -.3, t.f))

    def edges(self):
        f, s = self.t.f, self.t.solid
        sh = np.zeros((H + 2, W + 2), int)
        sh[1:-1, 1:-1] = self.shape = s[:-1, :-1] + 2 * s[:-1, 1:] + 4 * s[1:, :-1] + 8 * s[1:, 1:]
        self.LV = np.full((H, W + 1), -1)
        self.LH = np.full((H + 1, W), -1)
        for y, x in np.argwhere(s[:-1] != s[1:]):
            v = f[y, x] / (f[y, x] - f[y + 1, x])
            if sh[y + 1, x] != sh[y + 1, x + 1]:
                v = .5
            self.LV[y, x] = pick(v, [5.5, 10], [3, 8, 12]) if s[y + 1, x] else pick(v, [6, 10.5], [4, 8, 13])
        for y, x in np.argwhere(s[:, :-1] != s[:, 1:]):
            v = f[y, x] / (f[y, x] - f[y, x + 1])
            if sh[y, x + 1] != sh[y + 1, x + 1]:
                self.LH[y, x] = 8
                continue
            self.LH[y, x] = pick(v, [8], [4, 9]) if s[y, x + 1] else pick(v, [8], [7, 12])

    def group(self):
        g = self.t.zone_soft[:-1, :-1] + 10 * (self.shape == 15)
        g = np.where(self.used, g % 10 + 20, g)
        for i, (c, r0, art, sol) in enumerate(self.marks.values()):
            g[r0:r0 + sol.shape[0] // 2, c:c + sol.shape[1] // 2] = 40 + i
        return g

    def worth(self):
        v = np.where(self.shape == 15, np.where(self.light == 15, 4, 3), 1.0)
        v[self.used] = 11
        for c, r0, art, sol in self.marks.values():
            v[r0:r0 + sol.shape[0] // 2, c:c + sol.shape[1] // 2] = 14
        return v

    def terrain(self):
        s, z = self.t.solid, self.t.zone_soft
        depth = distance_transform_edt(np.pad(s, 1, mode="edge"))[1:-1, 1:-1]
        lt = depth <= 2 + np.clip(noise((CH, CW), 3, 61) * .8 - .1, -.4, 1.5)
        for c, r0, art, sol in self.marks.values():
            row = r0 + sol.shape[0] // 2
            lt[row + 1:row + 4, c:c + sol.shape[1] // 2 + 1] &= depth[row + 1:row + 4, c:c + sol.shape[1] // 2 + 1] == 1
        for cy in range(32):
            for cx in range(64):
                c = np.s_[cy * 8:cy * 8 + 9, cx * 8:cx * 8 + 9]
                if s[c].all():
                    d = depth[c] == 1
                    k = np.zeros((9, 9), bool)
                    for side in (np.s_[0], np.s_[8], np.s_[:, 0], np.s_[:, 8]):
                        on = np.flatnonzero(d[side])
                        if len(on) > 5:
                            k[side][1:8] = True
                            k[side][[0, 8]] |= d[side][[0, 8]]
                        elif len(on) > 1:
                            k[side][on] = True
                    lt[c] = k
        self.light = lt[:-1, :-1] + 2 * lt[:-1, 1:] + 4 * lt[1:, :-1] + 8 * lt[1:, 1:]
        for y in range(H):
            for x in range(W):
                k = int(self.shape[y, x])
                if k:
                    self.cell(y, x, k, int(z[y, x]))

    def cell(self, y, x, k, z):
        art = self.zones[z]
        if k == 15:
            l = int(self.light[y, x])
            if l == 0:
                z = int(self.t.zone[y // 8 * 8 + 4, x // 8 * 8 + 4])
                n = DEEP[y & 7, x & 7]
                key = ("d", z, n)
                fn = lambda: (self.zones[z].dpatches[n] if n < 4 else np.full((16, 16), self.zones[z].dbg, np.uint8), None)
            elif l == 15:
                key = ("t", z, y & 1, x & 1)
                fn = lambda: (art.base(y, x), None)
            else:
                key = ("m", z, l)
                fn = lambda: (render_deepmix(art, l, 0, 0), None)
        else:
            lv = {}
            for e, v in (("L", self.LV[y, x]), ("R", self.LV[y, x + 1]), ("T", self.LH[y, x]), ("B", self.LH[y + 1, x])):
                if v >= 0:
                    lv[e] = int(v)
            cx = x & 3 if k == 12 else x & 1
            key = (z, k, tuple(sorted(lv.items())), y & 1, cx)
            fn = lambda: render_terrain(art, k, lv, y & 1, cx)
        if key not in self.cache:
            self.cache[key] = fn()
        t, m = self.cache[key]
        s = np.s_[y * 16:y * 16 + 16, x * 16:x * 16 + 16]
        self.px[s] = t
        if m is None:
            self.rock[s] = True
            self.sub[y * 2:y * 2 + 2, x * 2:x * 2 + 2] = True
        else:
            self.rock[s] = m
            for q in range(4):
                self.sub[y * 2 + (q >> 1), x * 2 + (q & 1)] = m[(q >> 1) * 8:(q >> 1) * 8 + 8, (q & 1) * 8:(q & 1) * 8 + 8].mean() >= .45


def main(limit, win, budget):
    t0 = time.time()
    w = World()
    w.close_pockets()
    w.edges()
    w.load_landmarks()
    w.deco_sites()
    w.terrain()
    w.stamp()
    w.pipes()
    print("composed", round(time.time() - t0, 1), "s")
    solid = sum(w.sub[q >> 1::2, q & 1::2].astype(int) << q for q in range(4))
    raw = cut(w.px)
    while True:
        ids, tiles = reduce_tiles(*raw, w.worth(), w.group(), limit, win)
        n, chunks = pages(ids, solid, len(tiles))
        print("pages", n, "chunks", chunks, "tiles", len(tiles))
        if n <= budget:
            break
        limit -= (n - budget) * 24
    w.px = tiles[ids].swapaxes(1, 2).reshape(H * 16, W * 16)
    print("reduced", round(time.time() - t0, 1), "s")
    ids, tiles = by_region(ids, tiles)
    recs = w.entities()
    w.save_places()
    np.savez_compressed(os.path.join(BUILD, "world.npz"), ids=ids, solid=solid, tiles=tiles, recs=recs)
    print("done", round(time.time() - t0, 1), "s")


if __name__ == "__main__":
    main(1726, 82, 187)
