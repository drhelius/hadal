import numpy as np
from pack import TILES_PER_PAGE as TPP
from world_art import NEAR, repair

W, H = 512, 256
WW, WH = 13, 10


def cut(px):
    c = px.reshape(H, 16, W, 16).swapaxes(1, 2).reshape(H * W, 256)
    u, inv = np.unique(c, axis=0, return_inverse=True)
    if u[0].any():
        raise SystemExit("no empty tile")
    u = u.reshape(-1, 16, 16)
    bad = [i for i, t in enumerate(u) if len(np.unique(t)) > 4]
    if bad:
        for i in bad:
            u[i] = repair(u[i])
        return cut(u[inv.reshape(H, W)].swapaxes(1, 2).reshape(H * 16, W * 16))
    return inv.reshape(H, W), u


def window_counts(ids):
    counts = np.zeros((H - WH + 1, W - WW + 1), int)
    for y in range(H - WH + 1):
        rows = ids[y:y + WH].T.tolist()
        cnt = {}
        for x in range(W):
            for v in rows[x]:
                cnt[v] = cnt.get(v, 0) + 1
            if x >= WW:
                for v in rows[x - WW]:
                    cnt[v] -= 1
                    if not cnt[v]:
                        del cnt[v]
            if x >= WW - 1:
                counts[y, x - WW + 1] = len(cnt) - (0 in cnt)
    return counts


def tile_dist(a, bs, wt):
    return (NEAR[a[None], bs] * wt).sum((1, 2))


def reduce_tiles(ids, tiles, worth, group, limit, win):
    """merge rare tiles into their closest look-alikes until the global and per window budgets hold"""
    ids = ids.copy()
    n = len(tiles)
    cnt = np.bincount(ids.ravel(), minlength=n)
    art = np.zeros(n)
    np.maximum.at(art, ids.ravel(), worth.ravel())
    wt = np.ones((16, 16))
    wt[[0, -1]] += 1.2
    wt[:, [0, -1]] += 1.2
    lum = np.array([0, 1, 2, 3, 4, 3.5, 5, 6])[tiles]
    solid = tiles > 0
    cover = np.stack([solid[:, a:a + 4, b:b + 4].mean((1, 2)) for a in range(0, 16, 4) for b in range(0, 16, 4)], 1)
    tone = np.stack([lum[:, a:a + 4, b:b + 4].mean((1, 2)) for a in range(0, 16, 4) for b in range(0, 16, 4)], 1)
    feat = np.hstack([cover * 9, tone])
    grp = np.zeros(n, int)
    grp[ids.ravel()] = group.ravel()
    alive = cnt > 0
    alive[0] = False

    def nearest(i, pool):
        far = grp[pool] != grp[i]
        d = np.abs(feat[pool] - feat[i]).sum(1) + far * 25
        c = pool[np.argsort(d)[:24]]
        e = tile_dist(tiles[i], tiles[c], wt) + (grp[c] != grp[i]) * 260
        k = e.argmin()
        return e[k], c[k]
    pool = np.flatnonzero(alive)
    cost, to = np.full(n, 1e18), np.zeros(n, int)

    def refresh(i, pool):
        e, j = nearest(i, pool[pool != i])
        cost[i], to[i] = e * cnt[i] ** .8 * art[i] + 1e-6 * i, j
    for i in pool:
        refresh(i, pool)
    parent = np.arange(n)
    total = alive.sum()
    before = total
    while total > limit:
        i = int(cost.argmin())
        j = to[i]
        parent[i] = j
        cnt[j] += cnt[i]
        art[j] = max(art[i], art[j])
        alive[i] = False
        cost[i] = 1e18
        total -= 1
        pool = np.flatnonzero(alive)
        refresh(j, pool)
        for k in np.flatnonzero((to == i) & alive):
            refresh(k, pool)

    def root(i):
        while parent[i] != i:
            i = parent[i]
        return i
    lut = np.array([root(i) for i in range(n)])
    ids = lut[ids]
    worst = window_counts(ids)
    print("tiles", before + 1, "->", total + 1, "window max", worst.max(), "over", (worst > win).sum())
    guard = 0
    while worst.max() > win and guard < 4000:
        guard += 1
        y, x = np.unravel_index(worst.argmax(), worst.shape)
        s = np.s_[y:y + WH, x:x + WW]
        u, c = np.unique(ids[s], return_counts=True)
        c, u = c[u > 0], u[u > 0]
        best = None
        for i, m in zip(u, c):
            e, j = nearest(i, u[u != i])
            if best is None or e * m * art[i] < best[0]:
                best = (e * m * art[i], i, j)
        a, b = max(0, y - WH), max(0, x - WW)
        big = np.s_[a:y + 2 * WH, b:x + 2 * WW]
        ids[big] = np.where(ids[big] == best[1], best[2], ids[big])
        ys, xs = slice(max(0, a - WH), min(H, y + 3 * WH)), slice(max(0, b - WW), min(W, x + 3 * WW))
        sub = np.zeros((H, W), int)
        sub[ys, xs] = ids[ys, xs]
        loc = window_counts_local(ids, ys, xs)
        worst[ys.start:ys.start + loc.shape[0], xs.start:xs.start + loc.shape[1]] = loc
    u, inv = np.unique(ids, return_inverse=True)
    print("window merges", guard, "final tiles", len(u))
    return inv.reshape(H, W), tiles[u].astype(np.uint8)


def window_counts_local(ids, ys, xs):
    a = ids[ys, xs]
    h, w = a.shape
    out = np.zeros((h - WH + 1, w - WW + 1), int)
    for y in range(h - WH + 1):
        for x in range(w - WW + 1):
            v = set(a[y:y + WH, x:x + WW].ravel().tolist())
            out[y, x] = len(v) - (0 in v)
    return out


def pages(ids, solid, ntiles):
    """cartridge pages used by build.py for the directory, chunks and tiles"""
    from scipy.ndimage import distance_transform_edt
    sub = np.zeros((H * 2, W * 2), bool)
    for q in range(4):
        sub[q >> 1::2, q & 1::2] = (solid >> q) & 1
    d = distance_transform_edt(~sub).reshape(H, 2, W, 2).min((1, 3))
    skip = np.select([d >= 13, d >= 10, d >= 6, d >= 4], [11, 8, 4, 2], 1)
    seen = set()
    for cy in range(0, H, 8):
        for cx in range(0, W, 8):
            s = np.s_[cy:cy + 8, cx:cx + 8]
            i, o, k = ids[s], solid[s], skip[s]
            if not i.any() and not o.any():
                k = np.full((8, 8), k.min())
            seen.add(np.where((i == 0) & (o == 0), -k, i).tobytes() + o.tobytes())
    return 32 + (len(seen) + 15) // 16 + (ntiles + TPP - 1) // TPP, len(seen)


def by_region(ids, tiles):
    """renumber tiles so that the ones seen together share a cartridge page"""
    n = len(tiles)
    wins = [np.unique(ids[y:y + WH, x:x + WW]) for y in range(0, H - WH + 1, 3) for x in range(0, W - WW + 1, 3)]
    seen = np.zeros((len(wins), n), np.float32)
    for i, w in enumerate(wins):
        seen[i, w] = 1
    freq = seen.sum(0) + 1e-3
    co = seen.T @ seen / np.sqrt(np.outer(freq, freq))
    np.fill_diagonal(co, 0)
    ys, xs = np.nonzero(ids)
    pos = np.zeros((n, 2))
    cnt = np.bincount(ids.ravel(), minlength=n)
    np.add.at(pos, ids[ys, xs], np.stack([ys, xs], 1))
    pos /= np.maximum(cnt, 1)[:, None]
    left = np.ones(n, bool)
    left[0] = False
    order, page, last = [0], [0], None
    while left.any():
        if len(page) in (0, TPP):
            page = []
        if not [p for p in page if p]:
            k = np.flatnonzero(left)
            if last is None:
                t = k[pos[k].sum(1).argmin()]
            else:
                t = k[(co[last][:, k].sum(0) + 1e-4 / (1 + np.hypot(*(pos[k] - pos[last].mean(0)).T))).argmax()]
        else:
            t = np.where(left, co[page].mean(0) + .3 * co[page].max(0), -1).argmax()
        page.append(int(t))
        order.append(int(t))
        left[t] = False
        if len(page) == TPP:
            last = page
    lut = np.zeros(n, int)
    lut[order] = np.arange(n)
    print("cart pages per window", round(page_spread(ids), 2), "->", round(page_spread(lut[ids]), 2))
    return lut[ids], tiles[order]


def page_spread(ids):
    return np.mean([len(np.unique(ids[y:y + WH, x:x + WW] // TPP)) for y in range(0, H - WH + 1, 7) for x in range(0, W - WW + 1, 7)])
