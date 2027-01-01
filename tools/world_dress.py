import numpy as np
from world_art import *
from world_layout import *

W, H = 512, 256
FIELDS = [("land_ship", 26, "cargo barrels chain mast anchor"), ("land_galleon", 18, "cannon barrels anchor chain"), ("land_whale", 24, "ribs vertebrae skull"),
          ("land_skull", 24, "ribs vertebrae skull"), ("land_temple", 24, "pillar head amphora"), ("land_submarine", 20, "vertebrae amphora"),
          ("land_idol", 16, "bones column"), ("land_station", 20, "lamp panel drum coil"), ("land_rig", 20, "drum valve stubs lamp"), ("land_plane", 16, "canopy fronds log")]
DECO_ZONES = {0: .62, 1: .6, 2: .55, 3: .5, 4: .55, 5: .66, 6: .5, 7: .42}


class Dress:
    def load_landmarks(self):
        self.marks = {}
        for n, (c, row) in LANDMARKS.items():
            art = load(n)
            sol = np.array(Image.open(os.path.join(ENV, n + "_solid.png")).convert("L")) > 127
            h, w = art.shape
            self.marks[n] = (c, row - h // 16, art, sol)

    def flat(self, row, a, b, level):
        for x in range(a, b + 1):
            if self.shape[row - 1, max(0, x - 1)] == 12 and self.shape[row - 1, min(W - 1, x)] == 12:
                self.LV[row - 1, x] = level

    def deco_sites(self):
        self.decos = []
        busy = np.zeros((H, W), bool)
        for c, r0, art, sol in self.marks.values():
            h, w = sol.shape[0] // 2, sol.shape[1] // 2
            busy[max(0, r0 - 1):r0 + h + 1, max(0, c - 1):c + w + 1] = True
            self.flat(r0 + h, c, c + w, 8)
        for pts in PIPES:
            for (x0, y0), (x1, y1) in zip(pts, pts[1:]):
                busy[min(y0, y1):max(y0, y1) + 1, min(x0, x1):max(x0, x1) + 1] = True
        free = (self.shape == 0) & ~busy
        r = np.random.default_rng(404)
        last = {}
        for hang in (False, True):
            code = 3 if hang else 12
            for y in range(4, H - 3):
                x = 3
                while x < W - 4:
                    if self.shape[y, x] != code or not self.reach_cell[y + (1 if hang else -1), x]:
                        x += 1
                        continue
                    z = int(self.t.zone_soft[y, x])
                    pool = self.zones[z].hangs if hang else self.zones[z].decos
                    field = [f for n, d, f in FIELDS if abs(LANDMARKS[n][0] + LAND_SIZE[n][0] / 2 - x) < d and abs(LANDMARKS[n][1] - y) < 12]
                    if not pool or r.random() > (.55 * DECO_ZONES[z] if hang else .92 if field else .85 if self.t.pal[y, x] >= 8 else DECO_ZONES[z]):
                        x += int(r.integers(1, 5))
                        continue
                    ks = list(pool)
                    wt = np.array([(.35 if k in last.get(z, ()) else 1) / (pool[k].size / 512) ** .35 for k in ks])
                    if field:
                        wt *= [3 if k.split("_")[-1] in field[0] else .5 for k in ks]
                    done = False
                    for k in r.choice(len(ks), len(ks), replace=False, p=wt / wt.sum())[:3]:
                        art = pool[ks[k]]
                        dh, dw = art.shape[0] // 16, art.shape[1] // 16
                        if x - 1 < 0 or x + dw + 1 > W or not (self.shape[y, x - 1:x + dw + 1] == code).all():
                            continue
                        rows = np.s_[y + 1:y + 1 + dh] if hang else np.s_[y - dh:y]
                        if rows.start < 0 or not free[rows, x:x + dw].all():
                            continue
                        room = free[y + 1 + dh:y + 3 + dh, x:x + dw] if hang else free[max(0, y - dh - 2):y - dh, x:x + dw]
                        if dh > 1 and not room.all():
                            continue
                        lv = self.LV[y]
                        lv[x:x + dw + 1] = 16 if hang else 0
                        for e in (x - 1, x + dw + 1):
                            if (lv[e] != 8 or self.shape[y, max(0, e - 1)] == self.shape[y, min(W - 1, e)]) and lv[e] not in (0, 16):
                                lv[e] = 13 if hang else 3
                        free[rows, x:x + dw] = False
                        self.decos.append((ks[k], x, rows.start, art, z, hang))
                        last.setdefault(z, []).append(ks[k])
                        last[z] = last[z][-2:]
                        x += dw + int(r.choice([0, 1, 2, 4, 7]))
                        done = True
                        break
                    if not done:
                        x += 1

    def stamp(self):
        for n, (c, r0, art, sol) in self.marks.items():
            h, w = art.shape
            s = np.s_[r0 * 16:r0 * 16 + h, c * 16:c * 16 + w]
            under = self.px[s].copy()
            rock = self.rock[s]
            out = np.where(art > 0, art, under)
            out[-16:] = np.where(rock[-16:] | (under[-16:] > 0) & (np.arange(16)[:, None] >= 5), under[-16:], out[-16:])
            for y in range(0, h, 16):
                for x in range(0, w, 16):
                    out[y:y + 16, x:x + 16] = repair(out[y:y + 16, x:x + 16])
            self.px[s] = out
            self.sub[r0 * 2:r0 * 2 + sol.shape[0], c * 2:c * 2 + sol.shape[1]] |= sol
            self.used[r0:r0 + h // 16, c:c + w // 16] = True
        for n, x, y, art, z, hang in self.decos:
            h, w = art.shape
            s = np.s_[y * 16:y * 16 + h, x * 16:x * 16 + w]
            self.px[s] = np.where(art > 0, art, self.px[s])
            self.used[y:y + h // 16, x:x + w // 16] = True

    def pipe_kit(self):
        im = load("pipes")
        kit = [im[:, i:i + 16] for i in range(0, im.shape[1], 16)]
        self.kit = {}
        for i, p in enumerate(kit):
            m = p[5:11, 0].any(), p[5:11, 15].any(), p[0, 5:11].any(), p[15, 5:11].any()
            self.kit.setdefault(tuple(int(v) for v in m), []).append(repair(p))
        print("pipe kit", {k: len(v) for k, v in self.kit.items()})

    def pipes(self):
        self.pipe_kit()
        r = np.random.default_rng(5)
        links = {}
        order = []
        for pts in PIPES:
            run = []
            for (x0, y0), (x1, y1) in zip(pts, pts[1:]):
                n = max(abs(x1 - x0), abs(y1 - y0))
                for i in range(n + (pts[-1] == (x1, y1))):
                    run.append((x0 + (x1 - x0) * i // n, y0 + (y1 - y0) * i // n))
            order.append(run)
        ok = lambda x, y: self.shape[y, x] != 15 and not self.used[y, x]
        cells = {}
        for run in order:
            for a, b in zip(run, run[1:]):
                if ok(*a) or ok(*b):
                    dx, dy = b[0] - a[0], b[1] - a[1]
                    cells.setdefault(a, set()).add("R" if dx > 0 else "L" if dx < 0 else "B" if dy > 0 else "T")
                    cells.setdefault(b, set()).add("L" if dx > 0 else "R" if dx < 0 else "T" if dy > 0 else "B")
        base = self.reachable(self.sub).sum()
        gone = set()

        def solid_with(gone):
            s = self.sub.copy()
            for (x, y) in cells:
                if ok(x, y) and (x, y) not in gone:
                    s[y * 2:y * 2 + 2, x * 2:x * 2 + 2] = True
            return s
        for run in order:
            seg = []
            for c in run + [None]:
                if c is not None and ok(*c) and self.shape[c[1], c[0]] == 0:
                    seg.append(c)
                    continue
                if len(seg) >= 5:
                    k = len(seg) // 2 + int(r.integers(-1, 2))
                    gone |= set(seg[k - 2:k + 2])
                    if len(seg) > 16:
                        k = int(r.integers(3, len(seg) // 2 - 4))
                        gone |= set(seg[k:k + 3])
                elif seg:
                    gone |= set(seg)
                seg = []
        opp = {"L": (-1, 0, "R"), "R": (1, 0, "L"), "T": (0, -1, "B"), "B": (0, 1, "T")}
        for c in gone:
            for d in cells.pop(c, ()):
                dx, dy, o = opp[d]
                n = (c[0] + dx, c[1] + dy)
                if n in cells:
                    cells[n].discard(o)
        left, held = set(cells), set()
        while left:
            todo, comp = [left.pop()], set()
            while todo:
                c = todo.pop()
                comp.add(c)
                for d in cells[c]:
                    n = (c[0] + opp[d][0], c[1] + opp[d][1])
                    if n in left:
                        left.discard(n)
                        todo.append(n)
            if any(self.shape[y, x] for x, y in comp):
                held |= comp
        cells = {c: d for c, d in cells.items() if c in held}
        self.pipe_cells = []
        for (x, y), d in cells.items():
            if not ok(x, y) or not d:
                continue
            key = tuple(int(v in d) for v in "LRTB")
            opts = self.kit.get(key) or self.kit.get((1, 1, 0, 0) if key[0] or key[1] else (0, 0, 1, 1))
            p = opts[0]
            if len(opts) > 1 and (x * 7 + y * 3) % 6 == 0:
                p = opts[1 + (x // 6) % (len(opts) - 1)]
            s = np.s_[y * 16:y * 16 + 16, x * 16:x * 16 + 16]
            self.px[s] = repair(np.where(self.rock[s], self.px[s], np.where(p > 0, p, self.px[s])))
            self.sub[y * 2:y * 2 + 2, x * 2:x * 2 + 2] = True
            self.used[y, x] = True
            self.pipe_cells.append((x, y))
        now = self.reachable(self.sub).sum()
        print("pipes", len(self.pipe_cells), "cells, reach before", base, "after", now)

    def reachable(self, sub):
        return self.t.flood(sub, (SPAWN[0] * 16, SPAWN[1] * 16))
