import os
import numpy as np
from PIL import Image

PREVIEW = [(0x10, 0x30, 0x50), (0x08, 0x08, 0x10), (0x28, 0x38, 0x28), (0x58, 0x68, 0x48),
           (0xC0, 0xA8, 0x70), (0xD8, 0x60, 0x28), (0xE8, 0xE8, 0xD0), (0xA0, 0xFF, 0xE0)]
POOLS = {"S": 128, "D": 128, "L": 512}

SETS = [
    ("DIVER_SWIM", "diver_swim", 32, 32, "D"),
    ("DIVER_TURN", "diver_turn", 32, 32, "D"), ("DIVER_HURT", "diver_hurt", 32, 32, "D"),
    ("DIVER_DEAD", "diver_dead", 32, 32, "D"),
    ("FRY", "fry", 12, 8, "S"), ("JELLY", "jelly", 16, 20, "S"), ("URCHIN", "urchin", 16, 12, "S"),
    ("MINE", "mine", 16, 18, "S"), ("CHAIN", "chain", 8, 8, "S"), ("CRAB", "crab", 24, 14, "S"),
    ("FANG", "fang", 24, 16, "S"), ("HARPOON", "harpoon", 16, 16, "S"), ("BUBBLE", "bubbles", 8, 8, "S"),
    ("BLOOD", "blood", 16, 16, "S"), ("RELIC", "relic", 16, 16, "S"),
    ("HEART", "heart", 12, 12, "S"), ("PUFFER", "puffer", 20, 20, "S"),
    ("SHARK_SWIM", "shark_swim", 64, 28, "L"), ("SHARK_TURN", "shark_turn", 64, 28, "L"),
    ("SHARK_BITE", "shark_bite", 64, 28, "L"), ("ANGLER_SWIM", "angler_swim", 48, 36, "L"),
    ("ANGLER_BITE", "angler_bite", 48, 36, "L"), ("MORAY", "moray", 64, 16, "L"),
    ("SQUID", "squid", 40, 40, "L"), ("BARRACUDA", "barracuda", 48, 12, "L"),
    ("MANTA", "manta", 56, 28, "L"), ("BOOM", "boom", 32, 32, "L"),
    ("WHALE", "whale", 64, 28, "L"), ("TURTLE", "turtle", 48, 32, "L"),
]


def load_indexed(path):
    rgb = np.array(Image.open(path).convert("RGB")).astype(int)
    pal = np.array(PREVIEW)
    d = ((rgb[:, :, None, :] - pal[None, None]) ** 2).sum(-1)
    return d.argmin(-1).astype(np.uint8)


def pack_row(row, bpp):
    row = list(row)
    while row and row[-1] == 0:
        row.pop()
    n = len(row)
    best = [(0, None)] * (n + 1)
    for i in range(n - 1, -1, -1):
        cand = []
        run = 1
        while i + run < n and run < 16 and row[i + run] == row[i]:
            run += 1
        for r in range(2, run + 1):
            cand.append((5 + bpp + best[i + r][0], ("R", r)))
        for l in range(1, min(16, n - i) + 1):
            cand.append((5 + bpp * l + best[i + l][0], ("L", l)))
        best[i] = min(cand)
    assert max(row, default=0) < 1 << bpp
    bits, i = "", 0
    while i < n:
        kind, k = best[i][1]
        if kind == "R":
            bits += format(k - 1, "05b") + format(row[i], f"0{bpp}b")
        else:
            bits += format(16 + k - 1, "05b") + "".join(format(v, f"0{bpp}b") for v in row[i:i + k])
        i += k
    size = max(1, len(bits) // 8 + 1)
    bits = bits.ljust(size * 8, "0")
    return bytes([size + 1]) + int(bits, 2).to_bytes(size, "big")


def pack_frame(px, bpp):
    ys, xs = np.nonzero(px)
    if not len(ys):
        return bytes([2, 0, 0, 0])
    x0, y0, y1 = xs.min(), ys.min(), ys.max() + 1
    data = b"".join(pack_row(r[x0:], bpp) for r in px[y0:y1]) + b"\0"
    total = len(data) + 3
    total += total & 1
    ox, oy = int(x0) - px.shape[1] // 2, int(y0) - px.shape[0] // 2
    return (bytes([total // 2, ox & 255, oy & 255]) + data).ljust(total, b"\0")


def build_sprites(cart, root, build):
    pools = {k: [] for k in POOLS}
    consts, pens = [], []
    for name, file, w, h, pool in SETS:
        path = os.path.join(root, "assets/sprites", file + ".png")
        img = load_indexed(path)
        frames = [img[y:y + h, x:x + w] for y in range(0, img.shape[0], h) for x in range(0, img.shape[1], w)]
        consts.append(f"F_{name} = {len(pools[pool])}\nN_{name} = {len(frames)}")
        used = [int(v) for v in np.unique(img) if v]
        if pool == "D":
            lut, bpp = np.arange(8), 3
        else:
            if len(used) > 3:
                counts = {p: int((img == p).sum()) for p in used}
                keep = sorted(sorted(used, key=lambda p: -counts[p] - (10 ** 6 if p in (1, 7) else 0))[:3])
                print(f"  {name}: {len(used)} pens, keeping {keep}")
            else:
                keep = used
            lut = np.zeros(8, int)
            for p in range(1, 8):
                lut[p] = 1 + min(range(len(keep)), key=lambda i: abs(keep[i] - p)) if keep else 0
            keep = list(keep) + [0] * (3 - len(keep))
            bpp = 2
            consts.append(f"P_{name}0 = ${int(keep[0]):02X}\nP_{name}1 = ${int(keep[1]) << 4 | int(keep[2]):02X}")
        limit = POOLS[pool]
        for i, f in enumerate(frames):
            blob = pack_frame(lut[f], bpp)
            if len(blob) > limit or blob[0] * 2 > limit:
                raise SystemExit(f"{name} frame {i}: {len(blob)} bytes over {limit}")
            pools[pool].append(blob.ljust(limit, b"\0"))
    for k, frames in pools.items():
        size = max(max(f[0] * 2 for f in frames), 4)
        print(f"  slot {k}: {size} bytes")
        consts.append(f"SLOT_{k} = {size}")
        if len(frames) > 256:
            raise SystemExit("too many frames in pool " + k)
        cart.add(f"PAGE_SPR{k}", b"".join(frames))
    with open(os.path.join(build, "frames.inc"), "w") as f:
        f.write("\n".join(consts) + "\n")
