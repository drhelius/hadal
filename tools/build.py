import json, os, struct, subprocess, sys
import numpy as np
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from pack import *
from font import font_rows
from sprites import build_sprites, load_indexed

EXE_PAGES = 11
INTRO_PAGES = 16

def build_data(cart):
    w = np.load(os.path.join(BUILD, "world.npz"))
    ids, solid, tiles = w["ids"], w["solid"], w["tiles"]
    recs = w["recs"] if "recs" in w else np.zeros((2048, 30), np.uint8)
    recs = recs.copy()
    recs = recs.astype(np.uint8)
    for r in recs[19 * 64:20 * 64]:
        for k in range(2, 30, 4):
            if r[k] == 39:
                r[k] = 32
                r[k + 3] = 2
    station = recs[22 * 64 + 48]
    for k in range(2, 30, 4):
        if station[k] == 32:
            station[k] = 0
    idmap = np.array([tile_id(i) for i in range(len(tiles))])
    cells = idmap[ids]
    from scipy.ndimage import distance_transform_edt
    sub = np.zeros((512, 1024), bool)
    for q in range(4):
        sub[q >> 1::2, q & 1::2] = (solid >> q) & 1
    d = distance_transform_edt(~sub)
    d = np.minimum(np.minimum(d[0::2, 0::2], d[1::2, 0::2]), np.minimum(d[0::2, 1::2], d[1::2, 1::2]))
    skip = np.select([d >= 13, d >= 10, d >= 6, d >= 4], [13, 12, 11, 10], 9)
    for cy in range(32):
        for cx in range(64):
            s = np.s_[cy * 8:cy * 8 + 8, cx * 8:cx * 8 + 8]
            if not ids[s].any() and not solid[s].any():
                skip[s] = skip[s].min()
    cells = np.where((cells == 0) & (solid == 0), skip << 8, cells)
    lo = (cells & 255).astype(np.uint8)
    hi = ((cells >> 8) | (solid << 4)).astype(np.uint8)
    chunks, index = [], {}
    dirs = []
    for cy in range(32):
        for cx in range(64):
            s = np.s_[cy * 8:cy * 8 + 8, cx * 8:cx * 8 + 8]
            blob = lo[s].tobytes() + hi[s].tobytes()
            if blob not in index:
                index[blob] = len(chunks)
                chunks.append(blob)
            dirs.append(struct.pack("<H", index[blob]) + recs[cy * 64 + cx].tobytes())
    cart.add("PAGE_CDIR", paged(dirs, 64))
    cart.add("PAGE_CHUNKS", paged(chunks, 16))
    cart.add("PAGE_TILES", paged([encode_tile(t) for t in tiles], TILES_PER_PAGE))
    print(len(chunks), "chunks", len(tiles), "tiles")

def rgb(c):
    r, g, b = (int(v, 16) for v in c[1:])
    return g, b << 4 | r


def render_text(msg):
    font = font_rows()
    codes = [ord(c) - 32 for c in msg.upper()[:19]]
    n = len(codes)
    rows = [bytes([n + 2] + [font[r * 64 + c] for c in codes] + [0]) for r in range(6)]
    return (bytes([81 - n * 4]) + b"".join(rows) + b"\0").ljust(128, b"\0")


def smooth_bands(cols):
    v = np.array([[int(c, 16) for c in s[1:]] for s in cols], float)
    x = np.arange(0, 26, 2)
    out = []
    for i, off in enumerate((-0.33, 0.0, 0.33)):
        f = np.polyval(np.polyfit(np.arange(26), v[:, i], 3), x)
        out.append(np.clip(np.round(f + off * 0.9), 0, 15).astype(int))
    return [(g, b << 4 | r) for r, g, b in zip(*out)]


DEEP_WATER = {
    3: ("#114", "#001", "#348", "#124"),
    4: ("#035", "#012", "#268", "#134"),
    5: ("#315", "#102", "#649", "#325"),
    6: ("#412", "#101", "#746", "#324"),
    7: ("#013", "#000", "#246", "#112"),
}


def ramp(top, bottom):
    a, b = (np.array([int(c, 16) for c in s[1:]], float) for s in (top, bottom))
    out = []
    for i in range(13):
        r, g, b2 = (int(np.floor(v + 0.5)) for v in a + (b - a) * i / 12)
        out.append((g, b2 << 4 | r))
    return out


def build_extras(cart):
    pals = json.load(open(os.path.join(ROOT, "assets/env/palettes.json")))
    out = bytearray()
    for z in range(16):
        p = pals[str(z)]
        cols = [rgb(c) for c in p["dark"] + p["lit"]]
        bands = smooth_bands(p["water_dark"]), smooth_bands(p["water_lit"])
        if z in DEEP_WATER:
            w = DEEP_WATER[z]
            bands = ramp(w[0], w[1]), ramp(w[2], w[3])
        rec = [c[0] for c in cols] + [c[1] for c in cols]
        for b in bands:
            rec += [c[0] for c in b] + [c[1] for c in b]
        rec.append(1 if len(set(p["water_dark"])) > 1 or len(set(p["water_lit"])) > 1 else 0)
        out += bytes(rec).ljust(256, b"\0")
    cart.add("PAGE_PALS", out)
    cart.add("PAGE_LEV", bytes(PAGE))
    out = bytearray()
    for n in range(4):
        path = os.path.join(ROOT, f"assets/env/ridge_{'ABCD'[n]}.png")
        px = (load_indexed(path) != 0).reshape(24, 2, 128, 2).mean((1, 3)) >= 0.5
        blob = np.packbits(px[:24]).tobytes()
        out += blob.ljust(1024, b"\0")
    cart.add("PAGE_RIDGE", out)
    path = os.path.join(BUILD, "world_places.json")
    info = json.load(open(path))
    places = sorted(info["places"], key=lambda p: p["id"])
    names = [p["name"] for p in places]
    start = info["spawn"]
    msgs = names + [f"RELIC {i} OF 32" for i in range(1, 33)] + ["PRESS A TO DIVE"]
    cart.add("PAGE_TEXT", b"".join(render_text(m) for m in msgs))
    with open(os.path.join(BUILD, "pages.inc"), "w") as f:
        f.write(f"START_X = {start[0]}\nSTART_Y = {start[1]}\nMSG_RELIC = {len(names)}\nMSG_START = {len(names) + 32}\n")
    recs = np.load(os.path.join(BUILD, "world.npz"))["recs"]
    zones = [int(recs[p["y"] // 128 * 64 + p["x"] // 128, 0]) & 15 for p in places]
    with open(os.path.join(BUILD, "places.inc"), "w") as f:
        f.write(f"NPLACES = {len(places)}\n")
        for label, row in (("placex", [p["x"] // 32 for p in places]), ("placey", [p["y"] // 32 for p in places]), ("placez", zones)):
            f.write(f"{label}: .byte " + ",".join(map(str, row)) + "\n")


def write_rom(cart, exe, path):
    boot = open(os.path.join(ROOT, "tools/boot.bin"), "rb").read()
    off = len(boot) + 8
    head = boot + struct.pack("<BHBHH", 0, off, 0x88, 0x0200, len(exe)) + exe
    if len(head) > INTRO_PAGES * PAGE:
        raise SystemExit("boot program too large")
    data = bytearray(cart.data)
    data[:len(head)] = head
    lnx = struct.pack("<4sHHH32s16sB5s", b"LYNX", PAGE, 0, 1, b"HADAL", b"drhelius", 0, bytes(5))
    open(path, "wb").write(lnx + data)


def main():
    cart = Cart()
    cart.reserve(INTRO_PAGES * PAGE)
    game = cart.reserve(EXE_PAGES * PAGE)
    build_extras(cart)
    build_sprites(cart, ROOT, BUILD)
    build_data(cart)
    with open(os.path.join(BUILD, "pages.inc"), "a") as f:
        for n, p in cart.symbols:
            f.write(f"{n} = {p}\n")
        f.write(f"PAGE_GAME = {game}\nGAME_PAGES = {EXE_PAGES}\n")
    with open(os.path.join(BUILD, "tables.inc"), "w") as f:
        f.write(subprocess.check_output([sys.executable, os.path.join(ROOT, "tools/tables.py")], text=True))
    subprocess.check_call([CA65, "-I", "src", "-I", "build", "-g", "-l", "build/hadal.lst",
                           "-o", "build/hadal.o", "src/main.s"], cwd=ROOT)
    subprocess.check_call([LD65, "-C", "src/hadal.cfg", "-o", "build/hadal.bin", "-Ln", "build/hadal.lbl",
                           "-m", "build/hadal.map", "build/hadal.o"], cwd=ROOT)
    lev = open(os.path.join(BUILD, "lev.bin"), "rb").read()
    page = dict(cart.symbols)["PAGE_LEV"]
    cart.data[page * PAGE:page * PAGE + len(lev)] = lev
    assert len(np.load(os.path.join(BUILD, "world.npz"))["tiles"]) < 1728
    exe = open(os.path.join(BUILD, "hadal.bin"), "rb").read()
    if len(exe) > EXE_PAGES * PAGE:
        raise SystemExit("exe too large")
    cart.data[game * PAGE:game * PAGE + len(exe)] = exe
    subprocess.check_call([sys.executable, os.path.join(ROOT, "tools/intro.py")])
    subprocess.check_call([CA65, "-I", "src", "-I", "build", "-g", "-o", "build/intro.o", "src/intro.s"], cwd=ROOT)
    subprocess.check_call([LD65, "-C", "src/intro.cfg", "-o", "build/intro.bin", "-Ln", "build/intro.lbl", "build/intro.o"], cwd=ROOT)
    intro = open(os.path.join(BUILD, "intro.bin"), "rb").read()
    write_rom(cart, intro, os.path.join(ROOT, "hadal.lnx"))
    print(f"title {len(intro)} bytes")
    print(f"exe {len(exe)} bytes, cart {cart.next}/256 pages ({cart.next * PAGE // 1024} KB)")

main()
