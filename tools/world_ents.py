import json, os
import numpy as np
from scipy.ndimage import binary_dilation, distance_transform_edt, label
from world_art import *
from world_layout import *

W, H = 512, 256
FRY, JELLY, URCHIN, MINE, CRAB, FANG, SHARK, ANGLER, MORAY, SQUID, BARRA, MANTA, TURTLE, PUFFER = range(1, 15)
LAMP, SHAFT, KELP, PLUME, BUBBLE, RELIC, HEART, SEARCH, PLACE = range(32, 41)
NAMES = {FRY: "fry", JELLY: "jelly", URCHIN: "urchin", MINE: "mine", CRAB: "crab", FANG: "fang", SHARK: "shark", ANGLER: "angler", MORAY: "moray",
         SQUID: "squid", BARRA: "barracuda", MANTA: "manta", TURTLE: "turtle", PUFFER: "puffer", LAMP: "lamp", SHAFT: "shaft", KELP: "kelp",
         PLUME: "plume", BUBBLE: "bubbles", RELIC: "relic", HEART: "heart", SEARCH: "searchlight", PLACE: "place"}
STATIC = set(range(32, 41))
HUNTERS = {FANG, SHARK, ANGLER, SQUID, BARRA}
BIG = HUNTERS - {FANG}
DANGER = HUNTERS | {JELLY, URCHIN, MINE, CRAB, MORAY, PUFFER}
RIDGE = {0: 1, 1: 2, 2: 1, 4: 4}
WIN_W, WIN_H, WIN_MAX = 560, 500, 20
HEARTS = 44

HOW = {FRY: "water", JELLY: "water", URCHIN: "floor", MINE: "chain", CRAB: "floor", FANG: "room", SHARK: "huge", ANGLER: "room", MORAY: "wall",
       SQUID: "wide", BARRA: "wide", MANTA: "wide", TURTLE: "wide", PUFFER: "water"}
SPREAD = {SHARK: 900, ANGLER: 420, SQUID: 420, FANG: 210, BARRA: 420, MORAY: 230, MINE: 170, JELLY: 220, URCHIN: 200, CRAB: 200, PUFFER: 400,
          MANTA: 520, TURTLE: 560, FRY: 260}
# region: list of (type, amount, art zones)
FAUNA = {
    "bright": [(SHARK, 3, (0, 2)), (BARRA, 10, (0, 1, 2)), (MINE, 5, (2,)), (MORAY, 11, (0, 1, 2, 3, 5)), (PUFFER, 16, (0, 1, 2, 3, 5)), (JELLY, 22, (1, 2, 3, 5)), (URCHIN, 17, (0, 1, 2, 3)),
               (CRAB, 19, (0, 1, 2, 4))],
    "twilight": [(SHARK, 4, (0, 1, 2, 3)), (SQUID, 3, (1, 2, 3)), (BARRA, 11, (0, 1, 2, 3)), (FANG, 14, (0, 1, 2, 3)), (MORAY, 15, (0, 1, 2, 3)), (MINE, 13, (2, 4)), (JELLY, 12, (0, 1, 3)),
                 (PUFFER, 4, (1, 3)), (CRAB, 8, (0, 2, 3)), (URCHIN, 7, (0, 1, 3))],
    "dark": [(SHARK, 7, (3, 7, 4)), (SQUID, 11, (3, 5, 6, 7)), (ANGLER, 14, (3, 6, 7)), (BARRA, 6, (3, 4)), (FANG, 46, (3, 4, 5, 6, 7)), (MORAY, 21, (3, 4, 5, 6)), (MINE, 17, (4, 7)),
             (JELLY, 11, (3, 5)), (CRAB, 9, (3, 6, 7)), (URCHIN, 7, (3, 5))]}
FRIENDS = {
    "bright": [(TURTLE, 13, (0, 1, 2, 3)), (MANTA, 11, (0, 1, 2)), (FRY, 66, (0, 1, 2, 3, 4, 5))],
    "twilight": [(TURTLE, 3, (0, 1, 2, 3)), (MANTA, 2, (0, 1, 2, 3)), (FRY, 16, (0, 1, 2, 3, 4))],
    "dark": [(FRY, 14, (3, 4, 5))]}


def meet(a, b, c):
    """radius of the smallest circle around three points"""
    p, q, s = sorted((np.hypot(a[0] - b[0], a[1] - b[1]), np.hypot(b[0] - c[0], b[1] - c[1]), np.hypot(a[0] - c[0], a[1] - c[1])))
    if p * p + q * q <= s * s:
        return s / 2
    area = abs((b[0] - a[0]) * (c[1] - a[1]) - (c[0] - a[0]) * (b[1] - a[1])) / 2
    return p * q * s / (4 * area)


class Ents:
    def add(self, t, x, y, p=0, cap=WIN_MAX, chunk_cap=7, gap=0):
        x, y = int(x), int(y)
        if not (0 <= x < W * 16 and 0 <= y < H * 16):
            return False
        c = (y // 128, x // 128)
        here = self.by_chunk.setdefault(c, [])
        if len(here) >= chunk_cap:
            return False
        if t in DANGER and sum(e[0] in DANGER for e in here) >= 2:
            return False
        near = [e for e in self.near(x, y)]
        if t in DANGER:
            keep = 255 if t in HUNTERS else 185
            if any(e[0] == PLACE and np.hypot(e[1] - x, e[2] - y) < keep for e in near):
                return False
        if t in BIG:
            pack = [(e[1], e[2]) for es in self.by_chunk.values() for e in es if e[0] in BIG and np.hypot(e[1] - x, e[2] - y) < 820] + [(x, y)]
            if any(meet((x, y), pack[i], pack[j]) < 405 for i in range(len(pack) - 1) for j in range(i)):
                return False
        if t == TURTLE and any(e[0] in BIG | {MANTA, TURTLE, MORAY, MINE} and np.hypot(e[1] - x, e[2] - y) < 330 for e in near):
            return False
        if t == KELP:
            row = [e[1] for e in near if e[0] == KELP and abs(e[2] - y) < 230] + [x]
            if any(sum(a <= v < a + 176 for v in row) > 3 for a in row):
                return False
        if gap and any(e[0] == t and abs(e[1] - x) < gap and abs(e[2] - y) < gap for e in near):
            return False
        pts = [(e[1], e[2]) for e in near] + [(x, y)]
        for ax in {q[0] for q in pts if q[0] <= x}:
            for ay in {q[1] for q in pts if q[1] <= y}:
                if sum(ax <= q[0] < ax + WIN_W and ay <= q[1] < ay + WIN_H for q in pts) > cap:
                    return False
        here.append((t, x, y, int(p)))
        return True

    def near(self, x, y):
        cy, cx = y // 128, x // 128
        for a in range(cy - 4, cy + 5):
            for b in range(cx - 5, cx + 6):
                for e in self.by_chunk.get((a, b), ()):
                    if abs(e[1] - x) < WIN_W and abs(e[2] - y) < WIN_H:
                        yield e

    def analyse(self):
        self.by_chunk = {}
        self.reach = self.reachable(self.sub)
        self.free = distance_transform_edt(~self.sub) * 8
        flat = []
        for y, x in np.argwhere(self.shape == 12):
            if self.used[y, x] or self.used[y - 1, x] or not self.reach[y * 2 - 1, x * 2]:
                continue
            col = self.rock[y * 16:y * 16 + 16, x * 16 + 8]
            flat.append((x * 16 + 8, y * 16 + int(col.argmax()), int(self.t.zone_soft[y, x])))
        self.floors = flat
        self.floor_by = {}
        for f in flat:
            self.floor_by.setdefault((f[1] // 128, f[0] // 128), []).append(f)

    def head(self, x, y):
        """free height in px above a point"""
        c = self.sub[:max(1, y // 8), x // 8][::-1]
        return (int(c.argmax()) if c.any() else len(c)) * 8

    def surface(self, x, y):
        """first solid quadrant below a point, exact on rock pixels"""
        c = self.sub[y // 8:, x // 8]
        q = (y // 8 + int(c.argmax())) * 8
        r = self.rock[q - 8:q + 9, x]
        return q - 8 + int(r.argmax()) if r.any() else q

    def region(self, x, y):
        p = int(self.chunk_pal[min(int(y) // 128, 31), min(int(x) // 128, 63)])
        return "bright" if p >= 8 else "twilight" if p < 3 else "dark"

    def entities(self):
        self.analyse()
        r = self.er = np.random.default_rng(2024)
        self.places, self.relics, self.hearts, self.short = [], [], [], []
        open_q = np.argwhere(self.reach & (self.free >= 27))
        for i, (n, x, y) in enumerate(PLACES):
            q = open_q[np.abs(open_q - (y * 2 + 1, x * 2 + 1)).sum(1).argmin()]
            x, y = int(q[1]) * 8 + 4, int(q[0]) * 8 + 4
            self.add(PLACE, x, y, i)
            self.places.append({"id": i, "name": n, "x": x, "y": y})
        self.find_sky()
        self.place_relics(r)
        self.structures(r)
        self.light_shafts()
        self.vents(r)
        self.populate(r, FAUNA, 17)
        self.place_hearts(r)
        self.kelp(r)
        self.populate(r, FRIENDS, 20)
        for x, y, z in r.permutation(self.floors):
            if r.random() < (.08 if z < 3 else .03):
                self.add(BUBBLE, x, y, 0, 17, 5, 300)
        self.number()
        return self.records()

    def number(self):
        """persistent ids: hearts 32-79, creatures 80-255 in each half of the world with even eels facing right and odd ones facing left"""
        free = [{0: list(range(80, 256, 2)), 1: list(range(81, 256, 2))} for half in range(2)]
        heart = 32
        for c in sorted(self.by_chunk):
            out = []
            for t, x, y, p in self.by_chunk[c]:
                if t == HEART:
                    p, heart = heart, heart + 1
                elif t == MORAY:
                    p = free[y >= 2048][p & 1].pop(0)
                out.append((t, x, y, p))
            self.by_chunk[c] = out
        rest = [sorted(f[0] + f[1]) for f in free]
        for c in sorted(self.by_chunk):
            self.by_chunk[c] = [(t, x, y, rest[y >= 2048].pop(0)) if t in DANGER and t != MORAY else (t, x, y, p) for t, x, y, p in self.by_chunk[c]]

    def find_sky(self):
        roof = self.sub.copy()
        for n in ("land_buoy", "land_galleon"):
            c, r0, art, sol = self.marks[n]
            roof[r0 * 2:r0 * 2 + sol.shape[0] - 2, c * 2:c * 2 + sol.shape[1]] = False
        roof = np.maximum.accumulate(roof, 0)
        self.sunny = ~roof & ~self.sub
        self.sky = np.zeros((32, 64), bool)
        self.chunk_pal = np.zeros((32, 64), int)
        for cy in range(32):
            for cx in range(64):
                o = ~self.sub[cy * 16:cy * 16 + 16, cx * 16:cx * 16 + 16]
                q = self.t.pal[cy * 8:cy * 8 + 8, cx * 8:cx * 8 + 8]
                k = o.reshape(8, 2, 8, 2).all((1, 3))
                self.chunk_pal[cy, cx] = np.bincount((q[k] if k.sum() > 4 else q).ravel(), minlength=16).argmax()
        room = (~self.sub).reshape(32, 16, 64, 16).sum((1, 3))
        for _ in range(4):
            old = self.chunk_pal.copy()
            for cy in range(32):
                for cx in range(64):
                    if not room[cy, cx]:
                        continue
                    ns = [old[a, b] for a, b in ((cy - 1, cx), (cy + 1, cx), (cy, cx - 1), (cy, cx + 1)) if 0 <= a < 32 and 0 <= b < 64 and room[a, b] > 12]
                    if len(ns) > 1 and old[cy, cx] not in ns:
                        self.chunk_pal[cy, cx] = max(sorted(set(ns)), key=ns.count)
        for _ in range(3):
            for p in range(16):
                lab, n = label((self.chunk_pal == p) & (room > 0))
                for k in range(1, n + 1):
                    m = lab == k
                    around = self.chunk_pal[binary_dilation(m) & ~m & (room > 0)]
                    if m.sum() <= 3 and len(around):
                        self.chunk_pal[m] = np.bincount(around).argmax()
        share = self.sunny.reshape(32, 16, 64, 16).sum((1, 3)) / np.maximum(room, 1)
        self.sky = (self.chunk_pal >= 8) & (room > 8) & (share >= .7)

    def light_shafts(self):
        """a beam starts at the lower lip of a hole in a grotto ceiling"""
        for x, y0, y1, q in SKYLIGHTS:
            col = int(x * 2)
            runs = []
            for y in range(int(y0 * 2), int(y1 * 2) + 4):
                if self.sub[y, col]:
                    runs.append((y, 0, col))
                    continue
                a = b = col
                while not self.sub[y, a - 1] and col - a < 40:
                    a -= 1
                while not self.sub[y, b + 1] and b - col < 40:
                    b += 1
                runs.append((y, b - a + 1, (a + b + 1) / 2))
            necks = [(w, y) for y, w, c in runs if w and y > y0 * 2 + 4]
            if not necks:
                continue
            neck = min(necks)
            for y, w, c in runs:
                if y > neck[1] and w >= neck[0] + 8:
                    x0 = [c for q0, w0, c in runs if q0 == y - 1][0]
                    if self.sky[y // 16, int(x0) // 16]:
                        break
                    self.add(SHAFT, x0 * 8, y * 8, min(4, max(1, neck[0])), 20, 7)
                    break

    def place_hearts(self, r):
        near = [(SPAWN[0] * 16, SPAWN[1] * 16)]
        self.add_heart(4120, 340)
        side = [(x * 16, y * 16) for x, y, rx, ry, k in self.t.side]
        danger = np.array([(e[1], e[2]) for es in self.by_chunk.values() for e in es if e[0] in DANGER])
        cand = []
        for x, y, z in self.floors:
            if self.head(x, y - 8) < 30:
                continue
            bonus = 1 + .12 * min(3, (np.hypot(*(danger - (x, y)).T) < 420).sum())
            bonus += .35 * any(abs(a - x) + abs(b - y) < 120 for a, b in side) + (.12 if self.region(x, y) != "bright" else 0)
            cand.append((x, y, bonus))
        c = np.array(cand)
        while len(self.hearts) < HEARTS and len(c):
            h = np.array(self.hearts or near, float)
            d = np.hypot(c[:, None, 0] - h[None, :, 0], (c[:, None, 1] - h[None, :, 1]) * 1.25).min(1) * c[:, 2]
            for k in np.argsort(-d)[:60]:
                if self.add_heart(int(c[k, 0]), int(c[k, 1]) - 14):
                    break
            c = np.delete(c, k, 0)

    def add_heart(self, x, y):
        if self.add(HEART, x, y, 0, 19, 7):
            self.hearts.append((x, y))
            return True
        return False

    def place_relics(self, r):
        spots = []
        inside = {"land_ship": (28, 8), "land_galleon": (8, 6), "land_station": (18, 5), "land_whale": (9, 4), "land_submarine": (10, 3), "land_temple": (12, 8),
                  "land_idol": (5, 6), "land_skull": (6, 5), "land_plane": (7, 1), "land_rig": (8, 3), "land_buoy": (3, 9), "land_smoker": (0, 12)}
        for n, (cx, cy) in inside.items():
            c, row = LANDMARKS[n]
            h = LAND_SIZE[n][1]
            q = self.snap(c * 16 + cx * 16, (row - h + cy) * 16, 7)
            if q:
                spots.append(q)
        for x, y, rx, ry, links in sorted(self.t.side, key=lambda s: (s[4], -s[1])):
            q = self.snap(x * 16, y * 16, 5)
            if q:
                spots.append(q)
        for n in ("H8", "H12", "H7", "A7", "K6", "S6", "A5", "T4", "T9", "T11", "T16", "B4", "B11", "G7", "W7", "V6", "G3", "A3", "W6", "K4", "S3", "T15", "B5", "G9", "K1", "A4"):
            x, y, rx, ry, fl = HALLS[n]
            q = self.snap((x + rx * .6 * (1 if x > 256 else -1)) * 16, y * 16, 9)
            if q:
                spots.append(q)
        for x, y in spots:
            if len(self.relics) == 32:
                break
            if all(abs(x - a) + abs(y - b) > 330 for a, b in self.relics):
                if self.add(RELIC, x, y, len(self.relics)):
                    self.relics.append((x, y))

    def snap(self, x, y, rad):
        """closest reachable floor position, 8 px above the ground"""
        best = None
        for dx in range(-rad * 2, rad * 2 + 1):
            for dy in range(-rad * 2, rad * 2 + 1):
                a, b = int(x // 8) + dx, int(y // 8) + dy
                if not (0 < a < W * 2 - 1 and 0 < b < H * 2 - 1):
                    continue
                if self.reach[b, a] and self.reach[b - 1, a] and self.sub[b + 1, a]:
                    d = dx * dx + dy * dy * 1.5
                    if best is None or d < best[0]:
                        best = (d, a, b)
        if best is None:
            return None
        px = best[1] * 8 + 4
        return px, self.surface(px, best[2] * 8 + 4) - 8

    def glows(self, art):
        l, n = label(art == 7, np.ones((3, 3)))
        for i in range(1, n + 1):
            ys, xs = np.nonzero(l == i)
            yield int(xs.mean()), int(ys.mean()), len(ys)

    def structures(self, r):
        kinds = {"land_station": [0, 1, 0, 2], "land_ship": [1, 1, 2], "land_rig": [1, 2, 1], "land_submarine": [1], "land_plane": [2], "land_buoy": [2]}
        beams = {"land_station": (316, 18, 0), "land_ship": (86, 6, 60), "land_rig": (None, 0, 130)}
        for n, (c, r0, art, sol) in self.marks.items():
            if n in beams:
                bx, by, a = beams[n]
                if bx is None:
                    ys, xs = np.nonzero(art)
                    bx, by = int(xs[ys == ys.min()].mean()), int(ys.min()) + 2
                self.add(SEARCH, c * 16 + bx, r0 * 16 + by, a)
            if n in kinds:
                k = 0
                for x, y, m in sorted(self.glows(art), key=lambda g: -g[2]):
                    k += self.add(LAMP, c * 16 + x, r0 * 16 + y, kinds[n][k % len(kinds[n])], gap=100)
                    if k >= 4:
                        break
                extra = {"land_ship": [(9, 8), (24, 8), (4, 4)], "land_station": [(4, 5), (12, 4), (19, 5)], "land_rig": [(4, 12), (12, 12)], "land_submarine": [(10, 3)]}
                for i, (x, y) in enumerate(extra.get(n, ())):
                    if k < 4:
                        k += self.add(LAMP, (c + x) * 16 + 8, (r0 + y) * 16 + 8, 1 if i & 1 else 0, gap=70)
        for n, x, y, art, z, hang in self.decos:
            g = list(self.glows(art))
            if not g or z not in (4, 5, 6):
                continue
            gx, gy = int(np.mean([q[0] for q in g])), int(np.mean([q[1] for q in g]))
            if z == 4 and "lamp" in n and r.random() < .75:
                self.add(LAMP, x * 16 + gx, y * 16 + gy, int(r.choice([0, 1, 1])), 14, gap=170)
            elif z == 5 and r.random() < .92:
                self.add(LAMP, x * 16 + gx, y * 16 + gy, 4, 14, gap=130)
            elif z == 6 and r.random() < .5:
                self.add(LAMP, x * 16 + gx, y * 16 + gy, 3, 14, gap=200)

        for x, y in self.pipe_cells:
            if r.random() < .16 and self.shape[y, x] == 0 and self.reach[y * 2 - 1, x * 2]:
                self.add(LAMP, x * 16 + 8, y * 16 - 2, int(r.choice([1, 1, 2, 0])), 13, gap=260)

    def vents(self, r):
        if "land_smoker" in self.marks:
            c, r0, art, sol = self.marks["land_smoker"]
            ys, xs = np.nonzero(art)
            top = xs[ys < ys.min() + 6]
            self.add(PLUME, c * 16 + int(top.mean()), r0 * 16 + int(ys.min()))
            self.add(LAMP, c * 16 + int(top.mean()), r0 * 16 + int(ys.min()) + 4, 3)
        for n, x, y, art, z, hang in self.decos:
            if ("smoker" in n or "flue" in n) and r.random() < .7:
                ys, xs = np.nonzero(art)
                if self.head(x * 16 + 8, y * 16) > 64:
                    self.add(PLUME, x * 16 + int(xs[ys < ys.min() + 5].mean()), y * 16 + int(ys.min()), 0, 13, 5, 120)
        for x, y, z in r.permutation(self.floors):
            if z == 6 and self.head(x, y) > 72 and r.random() < .16:
                if self.add(PLUME, x, y, 0, 13, 4, 190):
                    self.add(LAMP, x, y - 4, 3, 14, 5, 100)

    def kelp(self, r):
        for x, y, z in r.permutation(self.floors):
            p, sky = int(self.chunk_pal[(y - 8) // 128, x // 128]), self.sky[(y - 8) // 128, x // 128]
            chance = {9: .8, 8: .22, 1: .25}.get(p, 0) * (1 if sky or p == 1 else .5)
            if r.random() > chance:
                continue
            n = int(r.integers(2, 4)) if p != 8 else 2
            px = x - n * 9
            for i in range(n):
                fl = [f for f in self.floor_by.get((y // 128, px // 128), ()) if abs(f[0] - px) <= 8]
                if fl:
                    fy = self.surface(px, fl[0][1] - 20)
                    seg = min(7, (self.head(px, fy - 8) - 4) // 16)
                    if seg >= 2 and self.reach[fy // 8 - 2, px // 8]:
                        want = int(r.choice([2, 3, 4, 5, 6, 7], p=[.05, .2, .3, .33, .08, .04] if p == 9 else [.2, .4, .3, .1, 0, 0]))
                        self.add(KELP, px, fy + 2, min(seg, want), 17, 6)
                px += int(r.integers(11, 30))

    def spot(self, how, cy, cx, r):
        s = np.s_[cy * 16:cy * 16 + 16, cx * 16:cx * 16 + 16]
        need = {"water": 20, "room": 38, "wide": 44, "huge": 62, "chain": 24}
        if how in need:
            ok = np.argwhere(self.reach[s] & (self.free[s] >= need[how]))
            if len(ok) == 0:
                return None
            y, x = ok[int(r.integers(len(ok)))]
            x, y = (cx * 16 + x) * 8 + 4, (cy * 16 + y) * 8 + 4
            if how == "huge":
                row = self.sub[y // 8 - 3:y // 8 + 4, max(0, x // 8 - 10):x // 8 + 11]
                if row.any():
                    return None
            if how == "chain":
                f = self.surface(x, y)
                y = f - int(r.integers(3, 7)) * 12
                if self.sub[y // 8 - 2:y // 8 + 2, x // 8 - 2:x // 8 + 3].any():
                    return None
            return x, y, 0
        if how == "floor":
            f = self.floor_by.get((cy, cx))
            if not f:
                return None
            x, y, z = f[int(r.integers(len(f)))]
            return x, y, 0
        opts = []
        for y in range(cy * 8, cy * 8 + 8):
            for x in range(cx * 8, cx * 8 + 8):
                k = int(self.shape[y, x])
                if k not in (5, 10) or self.used[y, x] or self.shape[y - 1, x] != k:
                    continue
                d = 1 if k == 5 else -1
                row = self.sub[y * 2, x * 2 + 2:x * 2 + 10] if d == 1 else self.sub[y * 2, max(0, x * 2 - 8):x * 2]
                if not row.any() and self.reach[y * 2, x * 2 + (3 if d == 1 else -2)]:
                    c = self.rock[y * 16, x * 16:x * 16 + 16]
                    opts.append((x * 16 + int(c.sum() if d == 1 else 16 - c.sum()), y * 16, 0 if d == 1 else 1))
        return opts[int(r.integers(len(opts)))] if opts else None

    def populate(self, r, table, cap):
        sx, sy = SPAWN[0] * 16, SPAWN[1] * 16
        areas = {}
        for cy in range(32):
            for cx in range(64):
                if self.reach[cy * 16:cy * 16 + 16, cx * 16:cx * 16 + 16].any():
                    areas.setdefault(self.region(cx * 128 + 64, cy * 128 + 64), []).append((cy, cx))
        for name, rows in table.items():
            for t, amount, zones in rows:
                left, best = amount, []
                chunks = [areas[name][i] for i in r.permutation(len(areas[name]))]
                for tries in range(5):
                    for cy, cx in chunks:
                        if not left:
                            break
                        q = self.spot(HOW[t], cy, cx, r)
                        if q is None or self.region(q[0], q[1] - 4) != name or int(self.t.zone[q[1] // 16, q[0] // 16]) not in zones:
                            continue
                        if t in DANGER and np.hypot(q[0] - sx, (q[1] - sy) * 1.3) < (1500 if t == SHARK else 700 if t in (PUFFER, JELLY, MINE) else 420):
                            continue
                        if t in (FRY, TURTLE, MANTA) and q[1] < 210:
                            continue
                        if t == MANTA and name == "bright" and not self.sky[q[1] // 128, q[0] // 128]:
                            continue
                        gap = SPREAD[t] * (1 if tries < 3 else .7)
                        if any(e[0] in DANGER and np.hypot(e[1] - q[0], e[2] - q[1]) < (190 if name == "bright" else 110) for e in self.near(q[0], q[1])) and t in DANGER:
                            continue
                        left -= self.add(t, q[0], q[1], q[2], cap, 6, gap)
                if left:
                    self.short.append((name, NAMES[t], left))

    def records(self):
        cz = self.chunk_pal
        surf = self.t.surf
        want = np.array([np.percentile(surf[c * 8:c * 8 + 9], 60) for c in range(64)])
        rows = np.arange(20, 62)
        d = rows[None] - want[:, None]
        cost = np.where(d < -3, (-3 - d) ** 2.0, np.where(d > 5, (d - 5) * 1.6, 0)) + .02 * np.abs(d - 1)
        cost[[0, 1, 62, 63]] = 0
        cost[28:34] *= 60
        back = np.zeros((64, len(rows)), int)
        acc = cost[0].copy()
        for c in range(1, 64):
            q = np.pad(acc, 1, constant_values=1e9)
            o = np.stack([q[1:-1], q[:-2] + .3, q[2:] + .3])
            back[c] = np.array([0, -1, 1])[o.argmin(0)]
            acc = o.min(0) + cost[c]
        k, base = int(acc.argmin()), np.zeros(64, int)
        for c in range(63, -1, -1):
            base[c] = rows[k]
            k += back[c, k]
        self.baseline = np.repeat(base[None], 32, 0)
        style = np.array([RIDGE.get(z & 7, 0) for z in range(16)])[cz]
        deep = np.arange(32)[:, None] * 8 >= self.baseline
        self.ridge = np.where((self.sky | (np.arange(32)[:, None] < 3)) & ~deep, style, 0)
        recs = np.zeros((2048, 30), np.uint8)
        order = {PLACE: 0, RELIC: 1, HEART: 2, SEARCH: 3, LAMP: 4}
        for cy in range(32):
            for cx in range(64):
                k = cy * 64 + cx
                recs[k, 0] = int(cz[cy, cx]) | int(self.ridge[cy, cx]) << 4 | int(self.sky[cy, cx]) << 7
                recs[k, 1] = self.baseline[cy, cx]
                es = sorted(self.by_chunk.get((cy, cx), ()), key=lambda e: (e[0] not in STATIC, order.get(e[0], 5)))
                for i, (t, x, y, p) in enumerate(es[:7]):
                    recs[k, 2 + i * 4:6 + i * 4] = t, x - cx * 128, y - cy * 128, p
        return recs

    def save_places(self):
        d = {"spawn": [int(SPAWN[0] * 16), int(SPAWN[1] * 16)], "places": self.places, "relics": [{"id": i, "x": int(x), "y": int(y)} for i, (x, y) in enumerate(self.relics)],
             "hearts": [{"id": e[3], "x": e[1], "y": e[2]} for c in sorted(self.by_chunk) for e in self.by_chunk[c] if e[0] == HEART]}
        with open(os.path.join(ROOT, "build/world_places.json"), "w") as f:
            json.dump(d, f, indent=1)
