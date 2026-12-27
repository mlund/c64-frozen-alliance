HVSC ?= $(HOME)/Music/C64Music
SID   = $(HVSC)/MUSICIANS/L/LMan/Star_Wars-Leias_Theme.sid
VICE  = x64sc -default -model c64c -autostartprgmode 1
SHOT  = -console -warp -sounddev dummy -limitcycles 30000000 -exitscreenshot

build/frozen-alliance.prg: src/intro.asm build/crawl.lz
	64tass -q -a -C -l build/intro.lbl -o $@ $<

build/crawl.lz: build/image.bin tools/pack.py
	python3 tools/pack.py $< build/crawl.lbl $@

# The intro borrows the resident routines, so it needs their addresses.
build/image.bin: src/main.asm src/outro.asm src/under.asm build/render.asm
	cp "$(SID)" build/music.sid
	64tass -q -a -b -C -D SIDFILE='"../build/music.sid"' -l build/crawl.lbl -o $@ $<
	64tass -q -a -b -C -D SIDFILE='"../build/music.sid"' --dump-labels -l build/finale.lbl -o /dev/null $<
	grep -E '^(back|show|pend|split|rate|jiffy|src|screen|music|irq|nmi|cur|unpack|twphase|NTWINK|angle)[[:space:]]' build/crawl.lbl > build/resident.asm

build/render.asm: tools/gen.py tools/model.py tools/logo.py crawl.txt
	python3 tools/gen.py

build/baseline.prg: reference/crawl_dblbuf.asm
	mkdir -p build
	64tass -q -a -o $@ $<

build/alliance.d81: build/frozen-alliance.prg
	rm -f $@
	c1541 -format "frozen alliance,sw" d81 $@ -write $< "frozen alliance" >/dev/null

d81: build/alliance.d81
run: build/frozen-alliance.prg
	$(VICE) $<
# Stops at READY, so RUN starts the show.
load: build/frozen-alliance.prg
	$(VICE) -autoload $<
check: build/frozen-alliance.prg
	python3 tools/check.py
# VICE reports hitting the cycle limit as an error.
shot: build/frozen-alliance.prg build/baseline.prg
	-$(VICE) $(SHOT) build/crawl.png build/frozen-alliance.prg >/dev/null 2>&1
	-$(VICE) $(SHOT) build/baseline.png build/baseline.prg >/dev/null 2>&1
# Refreshes the copy that GitHub Pages serves.
web: build/frozen-alliance.prg
	cp $< docs/
clean:
	rm -rf build
.PHONY: d81 run load check shot web clean
