PYTHON ?= python3
CA65 ?= ca65
LD65 ?= ld65
export CA65 LD65

ART = $(wildcard assets/*/*.*)
TOOLS = $(addprefix tools/,build.py pack.py font.py sprites.py tables.py intro.py boot.bin)
WORLD = $(wildcard tools/world*.py)
MUSIC = tools/music.py tools/music_build.py tools/music.cfg src/music.s

all: hadal.lnx

hadal.lnx: build/world.npz build/world_places.json build/music.bin $(wildcard src/*) $(TOOLS) $(ART)
	$(PYTHON) tools/build.py

build/world.npz: $(WORLD) tools/pack.py $(ART) | build
	$(PYTHON) tools/worldgen.py

build/world_places.json: | build/world.npz
	$(PYTHON) tools/worldgen.py

build/music.bin: $(MUSIC) tools/pack.py | build
	$(PYTHON) tools/music_build.py

build:
	mkdir -p build

clean:
	rm -rf build hadal.lnx

.PHONY: all clean
.DELETE_ON_ERROR:
