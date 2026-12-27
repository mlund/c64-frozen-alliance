"""Emit the unrolled renderer and its tables for src/main.asm (64tass)."""
import logo
from model import *

text = load_text()
chars = sorted(set("".join(text)))
slices, index = dictionary(chars)
N = len(slices)
tables, render, stores = {}, [], []


def table(data):
    return tables.setdefault(data, f"t{len(tables)}")


for y in range(LINES):
    render.append(f" lda head\n sec\n sbc #{row_offset(y)}\n tax")
    x, cell = edges(y), {}
    scaled = {w: [scale(s, w) for s in slices]
              for w in {x[c + 1] - x[c] for c in range(COLS)}}
    for c in range(COLS):
        w = x[c + 1] - x[c]
        for b in range(x[c] // 8, (x[c + 1] - 1) // 8 + 1):
            data = tuple(sum(s[i] << (7 - (x[c] + i - b * 8))
                             for i in range(w) if 0 <= x[c] + i - b * 8 < 8)
                         for s in scaled[w])
            if any(data):       # bytes no glyph reaches stay clear
                cell.setdefault(b, []).append((c, table(data)))
    loaded = None
    for b in sorted(cell):
        for n, (c, t) in enumerate(cell[b]):
            if c != loaded:
                render.append(f" ldy ring+{c * 256},x")
                loaded = c
            render.append(f" {'ora' if n else 'lda'} {t},y")
        addr = 0xE000 + (TOPROW + y // 8) * 320 + b * 8 + y % 8
        render.append(f"s{len(stores)} sta ${addr:04x}")
        stores.append(addr >> 8)


def data(label, values, per=16):
    values = [str(v) for v in values]
    rows = [" .byte " + ",".join(values[i:i + per]) for i in range(0, len(values), per)]
    return [label] + rows


o = [f"TOP = {TOPROW}", f"COLS = {COLS}", f"CELL = {CELL}", f"FAR = {FAR}"]
# The far cursor trails by FAR rows, so it starts in the blank tail of the text.
line, row = divmod(len(text) * CELL - FAR, CELL)
o += [f"FARTEXT = text+{line * COLS}", f"FARROW = {row}"]
blocks = {}
for far in (0, 1):
    names = [blocks.setdefault(tuple(index[c, r, far] for c in chars), f"i{len(blocks)}")
             for r in range(CELL)]
    o += data(f"idlo{far}", [f"<{n}" for n in names], 12)
    o += data(f"idhi{far}", [f">{n}" for n in names], 12)
for ids, name in blocks.items():
    o += data(name, ids, 32)
o += data("text", [chars.index(ch) for l in text for ch in l])
o.append("textend")

# Page crossings would cost a cycle per lookup.
used = 0
for d, name in tables.items():
    if used % 256 + N > 256:
        used += 256 - used % 256
    if used % 256 == 0:
        o.append(" .align 256")
    o += data(name, d, 32)
    used += N

o.append("fillrow")             # one ring row; x = head
for c in range(COLS):
    o.append(f" ldy #{c}\n lda (tptr),y\n tay\n lda (idp),y\n sta ring+{c * 256},x")
o.append(" rts\nrender")
o += render
o.append(" rts")

order = sorted(range(len(stores)), key=stores.__getitem__)


def patch(name, ids):
    o.append(name)
    page = None
    for i in ids:
        if stores[i] != page:
            page = stores[i]
            o.append(f" lda back\n eor #${page:02x}")
        o.append(f" sta s{i}+2")
    o.append(" rts")


# Split so that one half fits under the hidden sky of the second bitmap.
patch("patch2", order[950:])
o.append(' .include "../src/outro.asm"\ncrawlend\n* = $c400')
patch("patch1", order[:950])
o.append(' .cerror * > $d000, "patch1 too big"\n .include "sprites.asm"\n .include "../src/under.asm"\n'
         ' .cerror * > $d2c0, "runs into the second bitmap"')

out = ROOT / "build" / "render.asm"
out.parent.mkdir(exist_ok=True)
out.write_text("\n".join(o) + "\n")
logo.emit(out.parent / "logo.asm")
print(f"{LINES} lines, {len(stores)} bytes/step, {len(tables)} tables x {N} slices")
