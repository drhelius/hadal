import os
import numpy as np

PAGE = 2048
CA65 = os.environ.get("CA65", "ca65")
LD65 = os.environ.get("LD65", "ld65")
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
BUILD = os.path.join(ROOT, "build")
TILES_PER_PAGE = 30
TILE_BYTES = 67


def tile_id(n):
    return (n // TILES_PER_PAGE) * 32 + n % TILES_PER_PAGE


# a literal row of 4 bytes only shows 15 pixels, so the scaler repeats the column that matches its neighbor best
STRETCH = {}
for f in range(9, 26):
    STRETCH.setdefault(-(-129 // f) - 1, f)


def encode_tile(px):
    """16x16 array of pens 0-7, at most 4 distinct; returns fraction of the width, 2 pen bytes, 64 bytes of rows"""
    pens = sorted(int(v) for v in np.unique(px))
    if len(pens) > 4:
        raise ValueError(f"tile uses {len(pens)} pens")
    pens += [0] * (4 - len(pens))
    lut = {p: i for i, p in reversed(list(enumerate(pens)))}
    lum = np.array([-6, 1, 2, 3, 4, 3.5, 5, 6])[px]
    cost = {c: np.abs(lum[:, c] - lum[:, c + 1]).sum() for c in STRETCH if c < 15}
    col = min(cost, key=cost.get)
    out = bytearray([STRETCH[col], pens[0] << 4 | pens[1], pens[2] << 4 | pens[3]])
    for row in np.delete(px, col + 1, 1):
        bits = "".join(format(lut[int(v)], "02b") for v in row) + "00"
        out += int(bits, 2).to_bytes(4, "big")
    return bytes(out)


class Cart:
    def __init__(self, pages=256):
        self.data = bytearray(b"\xff" * (pages * PAGE))
        self.next = 0
        self.symbols = []

    def reserve(self, nbytes):
        page = self.next
        self.next += (nbytes + PAGE - 1) // PAGE
        if self.next > len(self.data) // PAGE:
            raise SystemExit("cart overflow")
        return page

    def add(self, name, blob):
        page = self.reserve(len(blob))
        self.data[page * PAGE:page * PAGE + len(blob)] = blob
        self.symbols.append((name, page))
        print(f"{name:14s} page {page:3d} {len(blob):7d} bytes")
        return page


def paged(records, per_page):
    out = bytearray()
    for i in range(0, len(records), per_page):
        block = b"".join(records[i:i + per_page])
        out += block.ljust(PAGE, b"\xff")
    return bytes(out)
