import os, subprocess, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import music
from pack import CA65, LD65

B = music.BUILD

def build():
    n = music.emit(B + "/music_data.inc")
    subprocess.check_call([CA65, "-I", "build", "-g", "-l", "build/music.lst", "-o", "build/music.o",
                           "src/music.s"], cwd=music.ROOT)
    subprocess.check_call([LD65, "-C", "tools/music.cfg", "-o", "build/music.bin", "-Ln", "build/music.lbl",
                           "-m", "build/music.map", "build/music.o"], cwd=music.ROOT)
    lbl = {l.split()[2][1:]: int(l.split()[1], 16) for l in open(B + "/music.lbl")}
    end = lbl["__BSS_RUN__"] + lbl["__BSS_SIZE__"]
    size = os.path.getsize(B + "/music.bin")
    print("music.bin %d bytes (song %d), loaded at $E018-$%04X, variables up to $%04X" % (size, n, 0xE018 + size - 1, end - 1))

if __name__ == "__main__":
    build()
