import json, math, os
import numpy as np
from PIL import Image
from font import font_rows

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
ART = os.path.join(ROOT, "assets/title")
PAL = [tuple(int(c, 16) for c in s[1:]) for s in json.load(open(os.path.join(ROOT, "assets/env/title.json")))]
BASE = 16
FULL = 11
T = dict(DIVER=70, BEAM=196, BEAST=214, EYE=330, TEXT=372)
LETTERS = [120, 134, 148, 162, 176]


def load(name, opaque=False):
    im = np.array(Image.open(os.path.join(ART, name)).convert("RGBA")).astype(int)
    keys = {c: i for i, c in enumerate(PAL)}
    out = np.zeros(im.shape[:2], int)
    for y in range(im.shape[0]):
        for x in range(im.shape[1]):
            r, g, b, a = im[y, x]
            if a >= 128 or opaque:
                i = keys[(r // 17, g // 17, b // 17)]
                out[y, x] = i if opaque else max(i, 1)
    return out


def pack_line(row, solid=False):
    row = list(row)
    while row and row[-1] == 0 and not solid:
        row.pop()
    bits, i, n = "", 0, len(row)
    run = lambda k: next((j for j in range(k, min(n, k + 16)) if row[j] != row[k]), min(n, k + 16)) - k
    while i < n:
        r = run(i)
        if r >= 3 or (r == 2 and (i + 2 >= n or run(i + 2) >= 3)):
            bits += "0" + format(r - 1, "04b") + format(row[i], "04b")
            i += r
            continue
        j = i
        while j < n and j - i < 16 and run(j) < 3:
            j += 1
        bits += "1" + format(j - i - 1, "04b") + "".join(format(v, "04b") for v in row[i:j])
        i = j
    bits += "00000"
    data = [int(bits[k:k + 8].ljust(8, "0"), 2) for k in range(0, len(bits), 8)]
    assert len(data) < 254
    return [len(data) + 1] + data


def sprite(px, solid=False):
    return sum((pack_line(r, solid) for r in px), []) + [0]


out, consts = [], {}


def emit(name, data):
    out.append(name + ":")
    data = [int(v) & 255 for v in data]
    for i in range(0, len(data), 24):
        out.append("    .byte " + ",".join(map(str, data[i:i + 24])))


def split(name, labels):
    out.append(f"{name}lo: .byte " + ",".join(f"<{l}" for l in labels))
    out.append(f"{name}hi: .byte " + ",".join(f">{l}" for l in labels))


def ease(t):
    t = min(max(t, 0), 1)
    return t * t * (3 - 2 * t)


def record(x, y, s):
    x, y, s = round(x) + BASE & 0xFFFF, round(y) + BASE & 0xFFFF, round(s * 256)
    return [x & 255, x >> 8, y & 255, y >> 8, s & 255, s >> 8]


def main():
    lay = json.load(open(os.path.join(ART, "layout.json")))
    sizes = {}
    bg = load("bg.png", True)
    bg = np.vstack([bg[7::-1], bg])
    bg = np.pad(bg, ((0, -len(bg) % 8), (2, 2)), "edge")
    strips = [f"bg_{i}" for i in range(len(bg) // 8)]
    for i, l in enumerate(strips):
        emit(l, sprite(bg[i * 8:i * 8 + 8], True))
    split("bg", strips)
    beast = load("beast.png")
    emit("spr_beast", sprite(beast))
    for i in range(5):
        emit(f"spr_eye{i}", sprite(load(f"eye_{i}.png")))
    split("eye", [f"spr_eye{i}" for i in range(5)])
    names = [os.path.basename(l[0]).replace("logo_", "").replace(".png", "") for l in lay["letters"]]
    glyph = {n: load(f"logo_{n}.png") for n in sorted(set(names))}
    for n, px in glyph.items():
        emit(f"spr_logo_{n}", sprite(px))
    split("let", [f"spr_logo_{n}" for n in names])
    for i in range(4):
        emit(f"spr_dive{i}", sprite(load(f"diver_{i}.png")))
    split("dive", [f"spr_dive{i}" for i in range(4)])
    for i, g in enumerate((("AB", "9A"), (".B.", "A.A", ".9."), (".BA.", "B..A", "A..9", ".A9."))):
        emit(f"spr_bub{i}", sprite(np.array([[int(c, 16) if c != "." else 0 for c in r] for r in g])))
    split("bub", [f"spr_bub{i}" for i in range(3)])

    sway = [1.4 * math.sin(i * math.pi / 128) for i in range(256)]
    emit("sine", [round(127 * math.sin(i * math.pi / 128)) for i in range(256)])
    emit("swayx", [BASE - 2 + round(v) for v in sway])
    emit("swayt", [round((round(sway[(i + 48) & 255]) - round(sway[i])) * 32) for i in range(256)])
    emit("camtab", [round(48 * (1 - ease((i - 16) / 92))) for i in range(110)])
    dx, dy = lay["diver"]
    dw, dh = load("diver_0.png").shape[::-1]
    rec = []
    for i in range(120):
        t = i / 119
        e = 1 - (1 - t) ** 2
        s = 0.2 + 0.8 * e
        cx, cy = 62 + (dx + dw / 2 - 62) * e + 7 * math.sin(t * 7) * (1 - t), 4 + (dy + dh / 2 - 4) * e
        rec += record(cx - dw * s / 2, cy - dh * s / 2, s)
    emit("divetab", rec)
    emit("torchx", [t[0] for t in lay["torch"]])
    emit("torchy", [t[1] for t in lay["torch"]])
    cot = lambda a: 1 / math.tan(math.radians(a))
    tilt = [round(256 * cot(56 + 9 * math.sin(i * math.pi / 64))) for i in range(128)]
    emit("beamtlo", [t & 255 for t in tilt])
    emit("beamthi", [t >> 8 for t in tilt])

    scale = [5.5, 4.6, 3.8, 3.1, 2.5, 2.0, 1.6, 1.3, 1.1, 0.95, 0.9, 0.94, 1.0, 1.03]
    for k, (n, l) in enumerate(zip(names, lay["letters"])):
        h, w = glyph[n].shape
        rec = []
        for i, s in enumerate(scale):
            m = max(0.0, 1 - i / 8)
            cx, cy = l[1] + w / 2 + (80 - l[1] - w / 2) * m, l[2] + h / 2 + 24 * m
            rec += record(cx - w * s / 2, cy - h * s / 2, s)
        emit(f"slam{k}", rec)
    split("slam", [f"slam{k}" for k in range(5)])
    emit("letterx", [l[1] + BASE for l in lay["letters"]])
    emit("lettery", [l[2] + BASE for l in lay["letters"]])
    emit("letterp", [i * 36 for i in range(5)])
    emit("lettert", [t // 2 for t in LETTERS])

    bx, by = lay["beast"]
    ex, ey = lay["eye"]
    emit("risetab", [round(BASE + by + (104 - by) * (1 - i / 109) ** 2.4) for i in range(110)])
    br = [0.02 + 0.02 * math.sin(i * math.pi / 64) for i in range(128)]
    emit("breathv", [round(256 * v) for v in br])
    emit("breathy", [-round(60 * v) for v in br])
    emit("breathx", [round(3 * math.sin(i * math.pi / 64 + 1)) for i in range(128)])
    emit("eyeoff", [round(ey * (1 + v)) for v in br])
    rng = np.random.RandomState(5)
    emit("snowx", rng.randint(2, 158, 14))
    emit("snowy0", rng.randint(0, 110, 14))
    seq = [(0, 12, 0), (1, 5, 6), (2, 4, 20), (3, 70, 0), (4, 40, 24), (3, 50, 0)]
    consts["EYELOOP"] = len(seq) * 3
    seq += [(2, 2, 0), (0, 3, 0), (2, 2, 0), (3, 90, 0), (2, 2, 0), (0, 2, 0), (2, 1, 0), (3, 6, 0), (2, 1, 0), (0, 2, 0), (2, 2, 0),
            (3, 100, 0), (4, 50, 16), (3, 80, 0)]
    emit("eyeseq", sum(([a, b, c] for a, b, c in seq), []) + [255])

    fade = []
    for l in range(16):
        for c in range(16):
            v = c * l / FULL if l <= FULL else c * (1 + (l - FULL) * 0.18)
            fade.append(min(15, round(v)))
    emit("fadetab", fade)
    for i, n in enumerate("rgb"):
        emit("col" + n, [c[i] for c in PAL])
    font = font_rows()
    codes = [ord(c) - 32 for c in "PRESS A TO DIVE"]
    emit("spr_text", sum(([len(codes) + 2] + [font[r * 64 + c] for c in codes] + [0] for r in range(6)), []) + [0])
    sign = ("##. .. #.# ... # # ... ...", "#.# ## #.# .## # . #.# .##", "#.# #. ### #.# # # #.# ##.", "#.# #. #.# ##. # # #.# ..#", "##. #. #.# .## # # .## ##.")
    rows = [[int(r.replace(" ", ".").replace("#", "1").replace(".", "0").ljust(32, "0")[b:b + 8], 2) for b in range(0, 32, 8)] for r in sign]
    emit("spr_sign", sum(([6] + r + [0] for r in rows), []) + [0])

    consts.update({"T_" + k: v for k, v in T.items()})
    consts.update(NSTRIPS=len(strips), CAMSTEPS=110, DIVESTEPS=120, RISESTEPS=110, SLAMSTEPS=len(scale), FULL=FULL, BEASTX=bx, EYEX=ex,
                  TEXTX=80 - len(codes) * 4, OUTER=166, INNER=92, INSET=38)
    open(os.path.join(ROOT, "build/intro.inc"), "w").write("".join(f"{k} = {v}\n" for k, v in consts.items()))
    open(os.path.join(ROOT, "build/introart.inc"), "w").write("\n".join(out) + "\n")


main()
