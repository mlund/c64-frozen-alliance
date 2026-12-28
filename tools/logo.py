"""Logo outlines, zoom curve and stars for src/intro.asm.

Worked out here because the 6502 has neither the time nor the memory."""

import math
import random

from model import LINES, TOPROW, edges

LINE1, LINE2 = "THE FROZEN", "ALLIANCE"
HOLD = 100  # frames at full size
STEPS = 175  # zoom table entries, two frames each
WIPE = 138  # wipe positions in a full turn (even)
SOFT = 30  # width of the wipe's soft edge, in positions
SWEEP = 150  # frames the wipe takes
SKY = 15  # character rows with stars
MID_Y = 100  # screen line the logo shrinks towards: mid-screen
TWUP, TWLOW = 24, 6  # twinkling stars: sky, beside the crawl
BOX = (MID_Y - 44) // 8  # first character row it may touch

# Polygons on a grid five units high. Horizontal edges sit on whole units: rows
# between them are identical, so each band is built once and stamped down.
# Slopes must be steep: the line drawer plots one pixel per screen line.
# fmt: off
LETTERS = {
    "T": (3, [(0, 0), (3, 0), (3, 1), (2, 1), (2, 5), (1, 5), (1, 1), (0, 1)]),
    "H": (3, [(0, 0), (1, 0), (1, 2), (2, 2), (2, 0), (3, 0), (3, 5), (2, 5), (2, 3),
              (1, 3), (1, 5), (0, 5)]),
    "E": (3, [(0, 0), (3, 0), (3, 1), (1, 1), (1, 2), (2.6, 2), (2.6, 3), (1, 3), (1, 4),
              (3, 4), (3, 5), (0, 5)]),
    "F": (3, [(0, 0), (3, 0), (3, 1), (1, 1), (1, 2), (2.6, 2), (2.6, 3), (1, 3), (1, 5),
              (0, 5)]),
    "R": (3.2, [(0, 0), (3, 0), (3, 3), (2.4, 3), (3.2, 5), (2.1, 5), (1.3, 3), (1, 3),
                (1, 5), (0, 5)], [(1, 1), (2, 1), (2, 2), (1, 2)]),
    "O": (3, [(0, 0), (3, 0), (3, 5), (0, 5)], [(1, 1), (2, 1), (2, 4), (1, 4)]),
    "Z": (3, [(0, 0), (3, 0), (3, 1), (1.3, 4), (3, 4), (3, 5), (0, 5), (0, 4), (1.7, 1),
              (0, 1)]),
    "N": (3.5, [(0, 0), (1, 0), (2.5, 3), (2.5, 0), (3.5, 0), (3.5, 5), (2.5, 5), (1, 2),
                (1, 5), (0, 5)]),
    "A": (3, [(0, 0), (3, 0), (3, 5), (2, 5), (2, 3), (1, 3), (1, 5), (0, 5)],
          [(1, 1), (2, 1), (2, 2), (1, 2)]),
    "L": (3, [(0, 0), (1, 0), (1, 4), (3, 4), (3, 5), (0, 5)]),
    "I": (1, [(0, 0), (1, 0), (1, 5), (0, 5)]),
    "C": (3, [(0, 0), (3, 0), (3, 1), (1, 1), (1, 4), (3, 4), (3, 5), (0, 5)]),
}
# fmt: on
GAP, SPACE = 0.5, 1.2


def segments():
    """Unique lines as (x0, y0, x1, y1), centred, top first.

    Coordinates stay within a signed byte: they index a table of scaled ones."""
    out = set()
    for text, top in ((LINE1, -44), (LINE2, 4)):
        width = sum(SPACE if c == " " else LETTERS[c][0] + GAP for c in text) - GAP
        x = 0
        for ch in text:
            if ch == " ":
                x += SPACE
                continue
            w, *polys = LETTERS[ch]
            for poly in polys:
                pts = [
                    (round((x + px) * 252 / width) - 126, top + round(py * 8))
                    for px, py in poly
                ]
                for a, b in zip(pts, pts[1:] + pts[:1]):
                    if a[1] == b[1]:
                        a, b = sorted((a, b))
                    elif a[1] > b[1]:
                        a, b = b, a
                    out.add(a + b)
            x += w + GAP
    return sorted(out)


def zoom():
    """Scale over time in 1/256; 240 keeps byte column 0 free."""
    return [
        max(6, round(240 * math.exp(-3.5 * ((i + 1) / STEPS) ** 1.35)))
        for i in range(STEPS)
    ]


def reveal(cell):
    """Scale below which the logo no longer hides a star."""
    r, c = divmod(cell, 40)
    dx = max(c * 8 - 160, 160 - c * 8 - 8, 0) - 10
    dy = max(r * 8 - MID_Y, MID_Y - r * 8 - 8, 0) - 4
    return max(0, min(254, int(max(dx / 127, dy / 45) * 256)))


def stars():
    """(cell, x, y, reveal) of the stars above the crawl."""
    rnd = random.Random(7)  # fixed seed: every build has the same sky
    # The vanishing point stays empty: its colours fade with the logo.
    free = [
        r * 40 + c
        for r in range(SKY)
        for c in range(40)
        if not (MID_Y // 8 - 1 <= r <= MID_Y // 8 + 1 and 15 <= c <= 24)
    ]
    out = []
    for cell in rnd.sample(free, 80):
        out.append((cell, rnd.randrange(8), rnd.randrange(8), reveal(cell)))
    return out, rnd


def mirror(cell, x, y, *_):
    """The sky below the logo is the sky above, turned half a circle."""
    return 1199 - cell, 7 - x, 7 - y


def at(star):
    """Screen x, y of a star's lower twin."""
    cell, x, y = mirror(*star)
    return cell % 40 * 8 + x, cell // 40 * 8 + y


def spread(pool, n, where):
    """n stars, each as far from the others as possible: chance would clump them."""
    out = [min(pool, key=lambda s: math.dist(where(s), (0, 60)))]
    while len(out) < n:
        out.append(
            max(
                (s for s in pool if s not in out),
                key=lambda s: min(math.dist(where(s), where(t)) for t in out),
            )
        )
    return out


def lower(st):
    """Stars to repeat below: beside the crawl, and behind it by sprite.

    Eight sprites at fixed places cost the renderer little; some hold
    several stars."""
    side, behind = [], []
    for s in st:
        cell = mirror(*s)[0]
        row, col = divmod(cell, 40)
        if s[0] < 200 or 0xF2C0 <= 0xE000 + cell * 8 < 0xF300:
            continue  # below the screen, or where the other bitmap holds code
        e = (
            edges(min(LINES - 1, (row - TOPROW) * 8 + 7))
            if row >= TOPROW
            else [160, 160]
        )
        (side if col < e[0] // 8 or col > e[-1] // 8 else behind).append(s)
    groups = []
    room = 111 - len(st) - len(side)  # the finale can move no more
    for n in range(8):
        # Four sprites share out most stars; the rest hold one, free to twinkle.
        def worth(g):
            return len(g), min(
                [math.dist(at(s), at(t)) for s in g for h in groups for t in h[0]]
                or [0]
            )

        sets = [
            [s for s in behind if 0 <= at(s)[0] - x < 24 and 0 <= at(s)[1] - y < 21]
            for x in {at(s)[0] for s in behind}
            for y in {at(s)[1] for s in behind}
        ]
        # Keep a star in reserve for each sprite still to come.
        most = 1 if n > 3 else min(3, room - 7 + n)
        g = max((g[:most] for g in sets if g), key=worth)
        room -= len(g)
        groups.append((g, min(at(s)[0] for s in g), min(at(s)[1] for s in g)))
        behind = [s for s in behind if s not in g]
    groups.sort(key=lambda g: g[2])  # neighbours in line order share bus time
    return side, groups


def bands(vert, horz):
    """Code that paints the logo's rows, top to bottom.

    Between two horizontal edges all rows are alike, so build one and repeat it."""
    o = ["bands"]
    levels = sorted({s[1] for s in horz})

    def run(edges, spans, top, bottom):
        o.append(" jsr zero")
        for x in sorted(set(edges)):
            o.append(
                f" ldx pos+{x + 128}\n ldy col,x\n lda bits,x\n ora lbuf,y\n sta lbuf,y"
            )
        for a, b in spans:
            o.append(f" ldx pos+{a + 128}\n ldy pos+{b + 128}\n jsr span")
        o.append(f"{top}\n sta top\n{bottom}\n sta bot\n jsr run")

    at = [f" lda pos+{y + 128}" for y in levels]
    before = " sec\n sbc #1"
    run([], [], " lda areat", at[0] + "\n" + before)
    for i, y in enumerate(levels):
        # Corners belong to the spans; only lines passing through are added.
        run(
            [s[0] for s in vert if s[1] < y < s[3]],
            [(s[0], s[2]) for s in horz if s[1] == y],
            at[i],
            at[i] + "\n clc\n adc thk",
        )
        below = at[i] + "\n sec\n adc thk"
        if i + 1 < len(levels):
            run(
                [s[0] for s in vert if s[1] <= y and s[3] >= levels[i + 1]],
                [],
                below,
                at[i + 1] + "\n" + before,
            )
        else:
            run([], [], below, " lda areab")
    return o + [" rts"]


def angles():
    """Wipe position of each text cell, clockwise from noon.

    Upper half only: cell 999-i lies opposite cell i, half a turn later."""
    out = []
    for i in range(500):
        dx, dy = i % 40 * 8 - 156, i // 40 * 8 - 96
        out.append(int(math.atan2(dx, -dy) / math.tau % 1 * WIPE))
    return out


def ease():
    """Distance the wipe has left at each frame: starts and stops gently.

    Zero twice, as each frame serves only half the cells."""
    end = WIPE + SOFT
    t = [(i + 1) / SWEEP for i in range(SWEEP)]
    return [end - round(end * u * u * (3 - 2 * u)) for u in t] + [0]


def dots():
    """Fifteen 4x4 dither patterns, sparse to dense."""
    m = [[0, 8, 2, 10], [12, 4, 14, 6], [3, 11, 1, 9], [15, 7, 13, 5]]
    return [
        sum(0x11 << 3 - x for x in range(4) if row[x] <= n)
        for n in range(15)
        for row in m
    ]


def sprites(path, groups, hue):
    """Shapes and registers of the sprites, and what the finale needs to turn
    them back into pixels."""
    regs, used, shapes, ad, bit = [0] * 0x2F, [0] * 0x2F, [], [], []
    # Mark what may be written: the rest runs the raster and the screen.
    for r in (0x10, 0x15, 0x17, 0x1B, 0x1C, 0x1D):
        used[r] = 1
    i = 0
    for n, (g, x0, y0) in enumerate(groups):
        shape = [0] * 64
        for s in g:
            x, y = at(s)
            shape[(y - y0) * 3 + (x - x0) // 8] |= 128 >> (x - x0) % 8
            cell, px, py = mirror(*s)
            ad.append(0xE000 + cell * 8 + py)
            bit.append(128 >> px)
        shapes += shape
        for r, v in ((2 * n, x0 + 24 & 255), (2 * n + 1, y0 + 50), (0x27 + n, hue[i])):
            regs[r], used[r] = v, 1
        regs[0x10] |= (x0 + 24 >> 8) << n
        regs[0x15] |= 1 << n
        i += len(g)
    regs[0x1B] = 255  # behind the text

    def table(label, v):
        return [f"{label} .byte {','.join(map(str, v))}"]

    o = [f"BEHIND = {len(ad)}"] + table("inlo", [a & 255 for a in ad])
    o += table("inhi", [a >> 8 for a in ad]) + table("inbit", bit)
    o += table("inhue", [h * 16 for h in hue])
    o += table("sprites", regs)
    o += [' .cerror * > $d000, "tables run into the shapes"', "* = $d000"] + table(
        "shapes", shapes
    )
    path.with_name("sprites.asm").write_text("\n".join(o) + "\n")
    path.with_name("usable.asm").write_text("\n".join(table("usable", used)) + "\n")


def emit(path):
    """Write the tables, split over files by who includes them."""

    def data(label, values):
        v = [str(int(x) & 255) for x in values]
        return [label] + [
            " .byte " + ",".join(v[i : i + 16]) for i in range(0, len(v), 16)
        ]

    seg = segments()
    vert = [s for s in seg if s[0] == s[2]]
    horz = [s for s in seg if s[1] == s[3]]
    diag = [s for s in seg if s not in vert and s not in horz]
    o = [
        f"ND = {len(diag)}",
        f"HOLD = {HOLD}",
        f"STEPS = {STEPS}",
        f"BOXTOP = {MID_Y - 44}",
        f"MIDROW = {MID_Y // 8}",
    ]
    for k, field in enumerate(("x0", "y0", "x1", "y1")):
        if field != "x1":  # the slope says where a line ends
            o += data("d" + field, [s[k] + 128 for s in diag])
    slope = [round(256 * (s[2] - s[0]) / (s[3] - s[1])) for s in diag]
    assert all(abs(m) < 256 for m in slope)
    o += data("dslope", [abs(m) for m in slope])
    o += data("dstep", [0xE6 if m > 0 else 0xC6 for m in slope])  # inc or dec zp
    o += data("zoom", zoom())
    o += bands(vert, horz)
    st, rnd = stars()
    side, groups = lower(st)
    behind = [s for g in groups for s in g[0]]
    glow = spread(st, TWUP, lambda s: (s[0] % 40 * 8, s[0] // 40 * 8))
    twin = {s: mirror(*s) + (reveal(mirror(*s)[0]),) for s in behind + side}
    glow += [twin[s] for s in spread(side, TWLOW, at)]  # twinkling ones first
    st = glow + [s for s in st + list(twin.values()) if s not in glow]
    n = len(st)
    # The logo only shrinks, so the intro can walk this list once.
    order = sorted(range(n), key=lambda i: -st[i][3])
    ad = [0xE000 + c * 8 + y for c, x, y, _ in st]
    o += (
        [f"NSTAR = {n}"]
        + data("order", order)
        + data("reveal", [st[i][3] for i in order])
    )
    o += data("stlo", ad) + data("sthi", [a >> 8 for a in ad])
    o += data("stbit", [128 >> x for _, x, _, _ in st])
    o += data("ccelo", [s[0] for s in st]) + data(
        "ccehi", [0xC0 + (s[0] >> 8) for s in st]
    )
    rank = [rnd.choice((4, 3, 2, 1)) for _ in st]  # index into shades
    for g, _, _ in groups:  # a sprite has one colour
        for s in g:
            rank[st.index(twin[s])] = rank[st.index(twin[g[0]])]
    o += data("strank", rank)
    sprites(path, groups, [(0, 11, 12, 15, 1)[rank[st.index(twin[s])]] for s in behind])
    o += [f"WIPE = {WIPE}", f"SOFT = {SOFT}", f"SWEEP = {SWEEP}"]
    o += data("ease", ease()) + data("dots", dots())
    path.with_name("angle.asm").write_text("\n".join(data("angle", angles())) + "\n")
    path.write_text("\n".join(o) + "\n")
    cells = [s[0] for s in glow]
    n = len(cells)
    t = [f"NTWINK = {n}"] + data("cello", cells)
    t += data("celhi", [0xC0 + (c >> 8) for c in cells])
    # Bit 7: still hidden by the logo, hands off.
    t += data("twphase", [0x80 | rnd.randrange(32) for _ in range(n)])
    t += data("twspeed", [rnd.choice((1, 1, 2, 3)) for _ in range(n)])
    # Only a sprite with a single star can twinkle: its colour is shared.
    alone = [i for i, (g, _, _) in enumerate(groups) if len(g) == 1]
    t += [f"NALONE = {len(alone)}"] + data("alone", alone)
    # Out of step, or they would pulse together.
    t += data("alphase", [i * 9 for i in range(len(alone))])
    path.with_name("twinkle.asm").write_text("\n".join(t) + "\n")
