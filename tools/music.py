"""HADAL title music: score and compiler for the four channel hardware player in src/music.s"""
import os

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
BUILD = os.path.join(ROOT, "build")
VBL = 1e6 / (159 * 105)
LEAD, SOFT, PAD, BASS = range(4)

# feedback taps, tap 7, shift register seed, steps per cycle, harmonic that carries the written note
WAVES = {
    "tri": (0x04, 0, 0x001, 6, 1),
    "bell": (0x88, 1, 0x055, 16, 1),
    "piano": (0x88, 1, 0x03B, 16, 1),
    "fifth": (0x88, 1, 0x0E6, 16, 2),
    "sixth": (0x40, 0, 0x1B1, 22, 3),
    "growl": (0x7E, 1, 0x001, 186, 5),
    "noise": (0xA9, 0, 0x001, 4095, 0),
}
# wave, attack shift, attack ticks, first decay shift down to half, second decay shift, glide shift, vibrato
INSTR = {
    "lead": ("bell", 1, 4, 5, 6, 1, 1),
    "echo": ("bell", 2, 6, 5, 5, 1, 0),
    "soft": ("piano", 1, 4, 4, 6, 1, 0),
    "sixth": ("sixth", 5, 110, 7, 7, 3, 1),
    "fifth": ("fifth", 5, 110, 7, 7, 3, 1),
    "bass": ("piano", 3, 30, 7, 6, 3, 0),
    "rest": ("tri", 1, 0, 5, 5, 1, 0),
    "mute": ("tri", 1, 0, 3, 3, 1, 0),
    "swell": ("piano", 7, 250, 5, 5, 1, 0),
    "sea": ("noise", 6, 200, 5, 5, 6, 0),
    "beast": ("growl", 5, 200, 4, 5, 6, 0),
    "climb": ("sixth", 5, 200, 5, 5, 3, 1),
    "deep": ("piano", 6, 200, 4, 5, 7, 0),
    "boom": ("tri", 0, 3, 4, 5, 3, 0),
    "spray": ("noise", 1, 4, 3, 4, 4, 0),
}
IDS = {n: i for i, n in enumerate(INSTR)}
HOLD, LOOP = 0x80, 0x40
NAMES = dict(C=0, D=2, E=4, F=5, G=7, A=9, B=11)

def note(s):
    n = NAMES[s[0]] + 12 * (int(s[-1]) - 1)
    return n + (1 if "#" in s else 0) - (1 if "b" in s else 0)

def hz(s):
    return 32.7032 * 2 ** (note(s) / 12)

LEADS = {
    2: "A5@2-", 3: "F5@2-", 4: "E5@1-",
    5: "D4@0 A4@1 Bb4@3-", 6: "A4@0 F4@2", 7: "E4@0 F4@2.5- G4@3.5--", 8: "E4@0",
    9: "D4@0 A4@1 C5@2.5", 10: "Bb4@0 A4@1.5 F4@3-", 11: "G4@0 D5@1.5 Bb4@3-", 12: "A4@0 Bb4@2- C#5@3",
    13: "D5@0 F5@3", 14: "E5@0 C#5@2 A4@3-", 15: "C5@0 F5@1 G5@3", 16: "F5@0 D5@2 B4@3-",
    17: "D5@0 A5@1 Bb5@3", 18: "A5@0 G5@1 E5@2 C#5@3-",
    19: "D5@0- A4@1 Bb4@3-", 20: "A4@0 G4@2- D4@3-", 21: "F4@0 E4@2.5- D4@3.5-", 22: "E4@3-",
    23: "D4@0- A5@2--", 24: "E5@1--",
}
SOFTS = {
    1: "D4@1- A4@2.5--", 2: "Bb4@1--",
    5: "D3@0 A3@2.5-", 6: "Bb2@0 F3@1- D4@3-", 7: "G2@0 D3@1.5- Bb3@2.5-", 8: "A2@0 E3@1- D4@1.5- C#4@2-",
    9: "D3@0 A3@2- F4@2.5-", 10: "Bb2@0 F3@1- D4@2.5-", 11: "Eb3@0 Bb3@1.5- G4@2.5-", 12: "A2@0 E3@1- G3@1.5-",
    16: "B2@0 A3@0.5-- D4@1- A3@1.5-- B2@2- F3@3--", 18: "A2@0 G3@0.5-- Bb3@1- G3@1.5-- A2@2- E3@2.5--",
    19: "D3@0", 20: "G2@0 D3@1.5-", 21: "Bb2@0 F3@1.5-", 22: "A2@0 E3@2- A3@2.5-",
}
OSTINATO = {13: "D3 A3 F4", 14: "C#3 A3 E4", 15: "C3 A3 F4", 17: "Bb2 F3 D4"}
# bass, then the pad: 5 = open fifth on the note, 6 = major sixth above the note, > = glide on the given beat
CHORDS = {
    1: "D2 5D3", 2: "= =", 3: "Bb1 6F3", 4: "A1 6F3>6E3@2",
    5: "D2 6F3", 6: "Bb1 5D3", 7: "G1 6Bb3", 8: "A1 6F3>6E3@2",
    9: "F2 6C4", 10: "Bb1 5D3", 11: "Eb2 6Bb3", 12: "A1 6E3",
    13: "D2 6F3", 14: "C#2 6E3", 15: "C2 6C4", 16: "B1 6D3",
    17: "Bb1 6F3", 18: "A1 6G3>6E3@2",
    19: "D2 6F3", 20: "G1 6Bb3", 21: "Bb1 5D3", 22: "A1 5A3",
    23: "D2 5D3", 24: ". .",
}
BARS = 24
# bar: (attenuation in dB, frames per eighth note)
DYNAMICS = {1: (5, 28), 3: (4.5, 28), 5: (3, 27), 9: (2.5, 27), 13: (2, 26), 15: (1, 26), 16: (.5, 25), 17: (0, 25), 18: (0, 27),
            19: (3, 28), 21: (4, 28), 22: (4.5, 29), 23: (5, 30), 24: (6, 31)}
VOL = dict(lead=22, soft=16, sixth=21, fifth=15, bass=16)
VEL = (0, 3, 6)
START = 744

def intro(add):
    add(0, SOFT, "sea", 120, 14, 420)
    add(20, BASS, "swell", "D2", 12)
    add(100, PAD, "fifth", "D3", 8)
    add(140, LEAD, "lead", "A5", 10)
    add(196, LEAD, "lead", "E5", 10)
    for i, n in enumerate(("D4", "A4", "Bb4", "A4", "F4")):
        t = 264 + 28 * i
        add(t, LEAD, "lead", n, 20 + i)
        add(t, SOFT, "spray", 700, 12 + i, 260)
        add(t, BASS, "boom", 150, 20 + i, 55)
    add(264, PAD, "sixth", "F3", 10)
    add(376, PAD, "sixth", "D3", 13)
    add(404, SOFT, "echo", "F4", 6)
    add(428, SOFT, "beast", 62, 9, 98)
    add(428, BASS, "deep", "A1", 20, hz("Eb2"))
    for i, n in enumerate(("E3", "F3", "F#3", "G3", "G#3")):
        add(428 + 42 * i, PAD, "climb", n, 16 + 5 * i, hold=i > 0)
    add(640, PAD, "rest", None, 0, hold=True)
    add(644, SOFT, "rest", None, 0, hold=True)
    add(652, BASS, "rest", None, 0, hold=True)
    add(662, BASS, "boom", 170, 30, 50)
    add(662, PAD, "fifth", "G#3", 14)
    add(662, SOFT, "spray", 600, 18, 160)
    add(662, LEAD, "lead", "D5", 24)
    add(676, SOFT, "echo", "G#4", 9)
    add(690, PAD, "rest", None, 0, hold=True)

def score():
    """(vbl, voice, instrument, note or Hz, volume, final Hz, hold), bar start times and the end"""
    ev, grid, t = [], [], START
    def add(at, voice, ins, n, vol, end=None, hold=False):
        ev.append((int(round(at)), voice, ins, n, vol, end, hold))
    intro(add)
    dyn = {}
    for bar in range(1, BARS + 1):
        dyn[bar], step = DYNAMICS.get(bar, (dyn.get(bar - 1), None))[0], DYNAMICS.get(bar, (0, None))[1]
        steps = step or steps
        grid.append((t, steps))
        t += 8 * steps
    end = t
    def at(bar, beat):
        return grid[bar - 1][0] + beat * 2 * grid[bar - 1][1]
    def level(bar, base, vel=0, share=1.):
        return max(1, int(round(base * 10 ** (-(dyn[bar] * share + VEL[vel]) / 20))))
    leads, softs = [], []
    for bars, out in ((LEADS, leads), (SOFTS, softs)):
        for bar, s in bars.items():
            for u in s.split():
                n, b = u.split("@")
                out.append((bar, float(b.rstrip("-")), n, b.count("-")))
    for bar, s in OSTINATO.items():
        a, b, c = s.split()
        for i, n in enumerate((a, b, c, b, a, b, c, b)):
            softs.append((bar, i * .5, n, 0 if i == 0 else 1 if i % 2 == 0 else 2))
    busy = sorted(at(b, q) for b, q, n, v in softs)
    for bar, beat, n, vel in leads:
        add(at(bar, beat), LEAD, "lead", n, level(bar, VOL["lead"], vel, .5))
        for k, (delay, drop) in enumerate(((.75, 8), (1.5, 13))):
            e = at(bar, beat) + delay * 2 * grid[bar - 1][1]
            if e < end - 20 and all(e - b > 60 or b - e > 24 for b in busy):
                add(e, SOFT, "echo", n, max(1, int(round(level(bar, VOL["lead"], vel, .5) * 10 ** (-drop / 20)))))
                busy.append(e)
    for bar, beat, n, vel in softs:
        add(at(bar, beat), SOFT, "soft", n, level(bar, VOL["soft"], vel))
    last = None
    for bar, s in CHORDS.items():
        b, p = s.split()
        if b == ".":
            add(at(bar, 0), BASS, "rest", None, 0, hold=True)
        elif b != "=":
            add(at(bar, 0), BASS, "bass", b, level(bar, VOL["bass"]))
        if p == ".":
            add(at(bar, 0), PAD, "rest", None, 0, hold=True)
        elif p != "=":
            for u in p.split(">"):
                u, q = (u.split("@") + ["0"])[:2]
                ins = {"5": "fifth", "6": "sixth"}[u[0]]
                add(at(bar, float(q)), PAD, ins, u[1:], level(bar, VOL[ins]), hold=ins == last and float(q) > 0)
                last = ins
    ev.sort(key=lambda e: (e[0], e[1]))
    return ev, grid, end

def period(ins, n, final):
    feed, tap, seed, steps, harm = WAVES[INSTR[ins][0]]
    def clock(f):
        f = hz(f) if isinstance(f, str) else f
        return f * 5 if steps == 4095 else f * steps / max(harm, 1)
    a = clock(n)
    b = clock(final) if final else a
    for k in range(7):
        pa, pb = 1e6 / (a * (1 << k)), 1e6 / (b * (1 << k))
        if max(pa, pb) <= 255.4:
            return k, int(round(pa)) - 1, int(round(pb)) - 1
    raise SystemExit("period of %s" % n)

def emit(path):
    ev, grid, end = score()
    song, now, loop = bytearray(), 0, None
    worst = 0
    for t, voice, ins, n, vol, final, hold in ev:
        if loop is None and t >= START:
            loop, wait = len(song), START - now
            song += bytes([wait, 0xFF, 0, 0, 0, 0])
            now = START
        assert 0 <= t - now < 256, (t, now)
        k, a, b = (0, 0, 0) if n is None else period(ins, n, final)
        if isinstance(n, str) and not final:
            import math
            f = hz(n)
            w = WAVES[INSTR[ins][0]]
            worst = max(worst, abs(1200 * math.log2(1e6 / ((a + 1) * (1 << k)) / w[3] * max(w[4], 1) / f)))
        song += bytes([t - now, IDS[ins] | (HOLD if hold else 0), voice | k << 4, a, b, vol])
        now = t
    song += bytes([end - now, LOOP, 0, 0, 0, 0])
    with open(path, "w") as f:
        f.write("SONGLOOP = %d\nI_REST = %d\nI_MUTE = %d\n" % (loop + 6, IDS["rest"], IDS["mute"]))
        cols = [[] for _ in range(9)]
        for w, ka, ta, k1, k2, kg, vib in INSTR.values():
            feed, tap, seed, steps, harm = WAVES[w]
            for c, v in zip(cols, (feed, seed & 255, seed >> 8 << 4, 0x38 | tap << 7, ka, ta, k1, k2, kg | vib << 7 | (w == "noise") << 6)):
                c.append(v)
        f.write(".macro MUSIC_INSTR\n")
        for name, c in zip(("ifeed", "iseedl", "iseedh", "ictl", "iatt", "itime", "idec1", "idec2", "iglide"), cols):
            f.write("%s: .byte %s\n" % (name, ",".join(map(str, c))))
        f.write(".endmacro\n.macro MUSIC_SONG\n")
        for i in range(0, len(song), 24):
            f.write("    .byte " + ",".join(map(str, song[i:i + 24])) + "\n")
        f.write(".endmacro\n")
    print("%d events, %.1f s intro, %.1f s loop, worst pitch error %.0f cents" % (len(ev), START / VBL, (end - START) / VBL, worst))
    return len(song)
