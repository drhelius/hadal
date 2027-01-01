import numpy as np
from scipy.ndimage import gaussian_filter, gaussian_filter1d, label, distance_transform_edt, binary_dilation
from world_layout import *

W, H = 512, 256
CW, CH = W + 1, H + 1


def noise(shape, s, seed):
    n = gaussian_filter(np.random.default_rng(seed).normal(size=shape), s, mode="reflect")
    return n / n.std()


class Terrain:
    def __init__(self, seed=11):
        self.rng = np.random.default_rng(seed)
        self.yy, self.xx = np.mgrid[0:CH, 0:CW].astype(float)
        self.cav = np.full((CH, CW), 99.0)
        self.core = np.zeros((CH, CW), bool)
        self.floor = np.full((CH, CW), 999.0)
        self.paths = []
        self.zone_corner()
        self.build()

    def zone_corner(self):
        wx, wy = noise((CH, CW), 9, 5) * 7, noise((CH, CW), 9, 6) * 5
        best, bs = np.full((CH, CW), 1e9), np.full((CH, CW), 1e9)
        self.zone, self.pal, self.zone_soft = (np.zeros((CH, CW), int) for _ in range(3))
        for i, (z, p, pts) in enumerate(ZONES):
            jit = np.random.default_rng(100 + i).random((CH, CW)) * 3.5
            for x, y in pts:
                d = np.hypot((self.xx + wx - x) * .7, self.yy + wy - y)
                k = d < best
                best[k], self.zone[k], self.pal[k] = d[k], z, p
                d = d + jit
                k = d < bs
                bs[k], self.zone_soft[k] = d[k], z

    def disc(self, x, y, r, square=False, core=0):
        x0, x1, y0, y1 = int(max(0, x - r - 6)), int(min(CW, x + r + 7)), int(max(0, y - r - 6)), int(min(CH, y + r + 7))
        s = np.s_[y0:y1, x0:x1]
        dx, dy = np.abs(self.xx[s] - x), np.abs(self.yy[s] - y)
        d = np.maximum(dx, dy) if square else np.hypot(dx, dy * 1.08)
        self.cav[s] = np.minimum(self.cav[s], d - r)
        if core:
            self.core[s] |= np.hypot(dx, dy) < core

    def tunnel(self, a, b, r, core=1.62, wig=1.0, square=False, label_of=None, dig=True):
        a, b = np.array(a, float), np.array(b, float)
        ln = max(1, np.hypot(*(b - a)))
        n = int(ln * 2) + 2
        t = np.linspace(0, 1, n)
        p = a + (b - a) * t[:, None]
        if not square:
            nrm = np.array([-(b - a)[1], (b - a)[0]]) / ln
            amp = min(7, ln * .16) * wig
            s = sum(np.sin(np.pi * k * t) * self.rng.normal() / k for k in (1, 2, 3, 4))
            p = p + nrm * (np.clip(s, -1.6, 1.6) * amp)[:, None]
            rr = r * (1 + .3 * gaussian_filter1d(self.rng.normal(size=n), 5, mode="nearest") * 3)
            rr = np.clip(rr, r * .72, r * 1.6)
        else:
            rr = np.full(n, r)
        if not dig:
            return p, rr
        for (x, y), q in zip(p, rr):
            self.disc(np.clip(x, 5, W - 5), min(y, H - 6), q, square, core)
        self.paths.append((label_of or (tuple(a), tuple(b)), p))

    def dead_end(self, p, rr, r):
        """digs a link up to the point that is farthest from every other cave and leaves a chamber there"""
        d = distance_transform_edt(self.cav > 0)
        gap = np.array([d[int(np.clip(y, 0, H)), int(np.clip(x, 0, W))] for x, y in p])
        k = int(gap.argmax())
        if gap[k] < 7.5:
            self.blind.append(p[k])
            return
        for (x, y), q in zip(p[:k + 1], rr):
            self.disc(np.clip(x, 5, W - 5), min(y, H - 6), q, core=1.62)
        x, y = p[k]
        rx, ry = min(5.5, gap[k] - 4), min(3.6, gap[k] - 5)
        self.hall(x, y, rx, ry, .7)
        self.paths.append(("dead end", p[:k + 1]))
        self.side.append((int(x), int(y), rx, ry, 1))

    def hall(self, x, y, rx, ry, fl):
        d = np.hypot((self.xx - x) / rx, (self.yy - y) / ry)
        ang = np.arctan2(self.yy - y, self.xx - x)
        lob = sum(np.sin(ang * k + self.rng.random() * 6.28) * self.rng.random() * .07 for k in (2, 3, 5))
        self.cav = np.minimum(self.cav, (d - 1 + lob) * min(rx, ry))
        fy = y + ry * fl
        line = fy + gaussian_filter1d(self.rng.normal(size=CW), 5) * 3.2
        line = line + np.clip(np.abs(np.arange(CW) - x) - (rx - 3.5), 0, 9) * 1.1
        k = (np.abs(self.xx - x) < rx + 2) & (np.abs(self.yy - y) < ry + 2) & (d < 1.25)
        self.floor = np.where(k, np.minimum(self.floor, line[None, :]), self.floor)

    def pt(self, p):
        return HALLS[p][:2] if isinstance(p, str) else p

    def attach(self, p, other):
        """tunnel ends spread along the hall instead of all meeting in its center"""
        if not isinstance(p, str):
            return np.array(p, float)
        x, y, rx, ry, fl = HALLS[p]
        o = np.array(self.pt(other), float)
        v = (o - (x, y)) / (rx, ry)
        v = v / (np.hypot(*v) + 1e-6) * .62
        return np.array([x + v[0] * rx, y + np.clip(v[1], -.7, .3) * ry])

    def build(self):
        for h in HALLS.values():
            self.hall(*h)
        self.side, self.blind, dead = [], [], []
        for a, b, r in MAIN:
            q = self.tunnel(self.attach(a, b), self.attach(b, a), r, label_of=(a, b), dig=(a, b) not in DEAD)
            if q and DEAD[a, b] is not None:
                dead.append((q[0][::-1], q[1][::-1], r) if DEAD[a, b] else (*q, r))
        for pts, r in GALLERIES:
            for a, b in zip(pts, pts[1:]):
                self.tunnel(self.pt(a), self.pt(b), r, square=True, core=1.62)
        for a, b in zip(DROP, DROP[1:]):
            self.tunnel(a, b, DROP_R, core=2.6, wig=.5)
        for x, y0, y1, q in SKYLIGHTS:
            self.tunnel((x, y0), (x, y1), q, core=min(q, 1.8), wig=0)
        for q in dead:
            self.dead_end(*q)
        for x0, x1, y in OPENINGS:
            for x in range(x0, x1 + 1):
                self.disc(x, y, 2, core=1.62)
        print("dead ends", len(self.side), "too short", len(self.blind))
        self.fillers()
        amp = np.select([self.zone == 3, self.zone == 4, self.zone == 7, self.zone == 6], [1.15, .55, .9, .9], 1.0)
        amp = gaussian_filter(amp, 3)
        shp = (CH, CW)
        nz = noise(shp, 1.5, 21) * .55 + noise(shp, 3.5, 22) * .9
        nz += np.where(self.zone == 3, noise((CH, CW), (4, .9), 23) * .6, 0)
        nz += np.where(self.zone == 6, noise((CH, CW), (.8, 3), 24) * .7, 0)
        nz += noise(shp, (.9, 4), 25) * .35
        f = self.cav + nz * amp
        xs = np.arange(CW)
        sp = np.array(SURFACE)
        s = np.interp(xs, sp[:, 0], sp[:, 1])
        s = gaussian_filter1d(s, 2) + noise((CW,), 4, 31) * .9 + noise((CW,), 1.6, 32) * .4
        ground = self.yy - s[None, :]
        for x, y, r in PINNACLES:
            w = r * (.45 + .75 * np.clip((self.yy - y) / 14, 0, 1.3)) + noise(shp, 1.6, int(x)) * .5
            ground = np.maximum(ground, np.where(self.yy > y, np.minimum(w - np.abs(self.xx - x - (self.yy - y) * .08), self.yy - y), -9))
        for cx, by, rx, ry, th, *gap in ARCHES:
            d = np.hypot((self.xx - cx) / rx, (self.yy - by) / ry)
            w = th + noise(shp, 1.8, 900 + int(cx)) * .6 + np.clip((self.yy - by) / ry + .5, 0, 1) * 1.2
            ring = np.where(self.yy < by + 3, w - np.abs(d - 1) * min(rx, ry), -9)
            if gap:
                ring = np.minimum(ring, np.maximum(gap[0] - self.xx, self.xx - gap[1]) * .7)
            else:
                short = self.xx > cx if int(cx) & 1 else self.xx < cx
                ring = np.where(short, np.minimum(ring, by - 8.5 - self.yy), ring)
            ground = np.maximum(ground, ring)
        ground = ground + noise(shp, 2.4, 33) * .7 * np.clip((ground + 3) / 6, 0, 1)
        f = np.minimum(f, ground)
        hallfloor = self.yy - self.floor
        f = np.maximum(f, np.where((self.floor < 900) & (hallfloor > -1.5), hallfloor, -99))
        f = np.maximum(f, self.features(f))
        f = np.where(self.core, np.minimum(f, -.6), f)
        f = np.where(ground < 0, np.minimum(f, ground), f)
        self.surf = s
        self.f = f
        self.sites()
        self.border()
        self.solid = self.f > 0
        self.clean()
        self.snug()
        self.clean()

    def snug(self, most=32):
        """fill chunks that a room only grazes, so they become plain deep rock"""
        keep = self.core | (self.yy < self.surf[None, :] + 5)
        for c, y, w, h in self.site_boxes.values():
            keep[y - 1:y + h + 1, c - 2:c + w + 3] = True
        n = 0
        done = np.zeros((CH, CW), bool)
        for cy in range(32):
            for cx in range(64):
                b = np.s_[cy * 8:cy * 8 + 9, cx * 8:cx * 8 + 9]
                o = ~self.solid[b]
                if 0 < o.sum() <= most and not (o & keep[b]).any():
                    self.solid[b] = done[b] = True
                    n += 1
        rough = noise((CH, CW), 1.4, 71)
        ring = binary_dilation(done) & ~done & (rough > -.1)
        ring |= binary_dilation(ring) & ~done & (rough > .7)
        self.solid |= ring & ~keep
        self.snugged = n

    def border(self):
        d = np.minimum(np.minimum(self.xx, W - self.xx), H - self.yy)
        self.f = np.maximum(self.f, 3.2 - d + noise((CH, CW), 1.5, 41) * .3 * (d > 3))
        self.f = np.where(d <= 3, np.maximum(self.f, .8), self.f)

    def fillers(self):
        """dead ends grown into whatever solid rock is left"""
        r = np.random.default_rng(77)
        s = np.interp(np.arange(CW), *np.array(SURFACE).T)
        for i in range(400):
            d = distance_transform_edt(self.cav > 0)
            lim = np.minimum(np.minimum(self.xx - 3, W - 3 - self.xx), np.minimum(H - 3 - self.yy, self.yy - s[None, :] + 0))
            q = np.minimum(d, lim * 1.2)
            thr = np.where(self.zone == 7, 20, 17)
            q = q - thr + r.random(q.shape) * 1.5
            y, x = np.unravel_index(q.argmax(), q.shape)
            if q[y, x] < 0:
                break
            rx, ry = r.uniform(3.2, 6.5), r.uniform(2.4, 4.2)
            near = self.cav[y, x]
            pts = np.argwhere(self.cav < -.8)
            dist = np.hypot(pts[:, 0] - y, (pts[:, 1] - x))
            order = np.argsort(dist)
            links = [pts[order[0]]]
            for k in order[1:]:
                if dist[k] > dist[order[0]] * 1.7 or len(links) >= 3:
                    break
                v = pts[k] - (y, x)
                if all(np.dot(v, u - (y, x)) / (np.hypot(*v) * np.hypot(*(u - (y, x)))) < .2 for u in links):
                    links.append(pts[k])
            links = links[:1]
            self.hall(x, y, rx, ry, .7)
            for u in links:
                self.tunnel((x, y), (u[1], u[0]), r.uniform(1.4, 2.1), core=1.12 if len(links) > 1 else 1.3, wig=1.6)
            self.side.append((int(x), int(y), rx, ry, len(links)))

    def features(self, f):
        """pillars, hanging masses and ledges that keep big rooms from being empty"""
        out = np.full_like(f, -99)
        r = np.random.default_rng(55)
        for name, (x, y, rx, ry, fl) in HALLS.items():
            if rx * ry < 60:
                continue
            busy = [(c, c + LAND_SIZE[l][0]) for l, (c, row) in LANDMARKS.items() if abs(row - y) < 12]
            n = int(rx // 6.5)
            for k in range(n):
                px = x + rx * (-.7 + 1.4 * (k + r.uniform(.2, .8)) / n)
                if any(a - 3 < px < b + 3 for a, b in busy):
                    continue
                kind = r.integers(3)
                w = r.uniform(1.2, 2.2)
                if kind == 0:
                    lim = y + ry * fl - r.uniform(2.5, 5.5)
                    v = np.minimum(w + (self.yy - lim) * .25 - np.abs(self.xx - px), self.yy - lim)
                    out = np.maximum(out, np.where(self.yy < y + ry + 2, v, -99))
                elif kind == 1:
                    lim = y - ry + r.uniform(3.5, 6.5)
                    v = np.minimum(w + (lim - self.yy) * .3 - np.abs(self.xx - px), lim - self.yy)
                    out = np.maximum(out, np.where(self.yy > y - ry - 2, v, -99))
                else:
                    ly = y + r.uniform(-.35, .1) * ry
                    out = np.maximum(out, 1 - np.hypot((self.xx - px) / (w * 1.9), (self.yy - ly) / 1.3))
        r = np.random.default_rng(56)
        for i, (a, b) in enumerate(zip(DROP, DROP[1:])):
            for k in range(2):
                t = r.random()
                cx, cy = a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t
                if cy < 26:
                    continue
                side = 1 if (i + k) & 1 else -1
                out = np.maximum(out, 1 - np.hypot((self.xx - cx - side * 6.5) / r.uniform(3.4, 5), (self.yy - cy) / r.uniform(1.2, 2)))
        return out

    def sites(self):
        self.site_boxes = {}
        for n, (c, row) in LANDMARKS.items():
            w, h = LAND_SIZE[n]
            s = np.s_[row - h - 1:row, c - 1:c + w + 2]
            self.f[s] = np.minimum(self.f[s], -1)
            s = np.s_[row:row + 3, c - 1:c + w + 2]
            self.f[s] = np.maximum(self.f[s], 1)
            self.site_boxes[n] = (c, row - h, w, h)

    def clean(self):
        s = self.solid
        for _ in range(12):
            tl, tr, bl, br = s[:-1, :-1], s[:-1, 1:], s[1:, :-1], s[1:, 1:]
            sad = (tl == br) & (tr == bl) & (tl != tr)
            n = s[1:-1].astype(int)
            thin_open = np.zeros_like(s)
            thin_sol = np.zeros_like(s)
            thin_sol[1:-1] |= s[1:-1] & ~s[:-2] & ~s[2:]
            thin_sol[:, 1:-1] |= s[:, 1:-1] & ~s[:, :-2] & ~s[:, 2:]
            if not sad.any() and not thin_sol.any():
                break
            ys, xs = np.nonzero(sad)
            for y, x in zip(ys, xs):
                s[y:y + 2, x:x + 2] = False
            s[thin_sol] = False
            self.solid = s = s | ((self.xx <= 3) | (self.xx >= W - 3) | (self.yy >= H - 3))
        l, n = label(s)
        cnt = np.bincount(l.ravel())
        s[(cnt[l] < 7) & s] = False
        self.solid = s

    def flood(self, sub_solid, start):
        """reachable 8 px quadrants for a 24x16 body; start in px"""
        o = ~sub_solid
        k = o.copy()
        k[:, :-2] = o[:, :-2] & o[:, 1:-1] & o[:, 2:]
        k[:, -2:] = False
        k[:-1] &= k[1:]
        k[-1] = False
        l, n = label(k)
        c = l[int(start[1] // 8), int(start[0] // 8)]
        m = l == c if c else np.zeros_like(k)
        r = m.copy()
        for dy in (0, 1):
            for dx in (0, 1, 2):
                r[dy:, dx:] |= m[:m.shape[0] - dy, :m.shape[1] - dx]
        return r
