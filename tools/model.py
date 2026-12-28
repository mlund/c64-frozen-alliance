"""Geometry, font and text shared by the generator and the test."""

from functools import lru_cache
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
LINES = 72  # crawl height; bounded by two PAL frames of CPU
TOPROW = 16  # first character row of the crawl
WTOP, WBOT = 112, 304  # text width in pixels at the horizon / bottom
COLS = 16
CELL = 36  # ring rows per text line, spacing included
DEPTH = 200  # ring rows visible; must stay below 256
GAP = 6  # blank text lines before the crawl repeats
SLICES = 51  # dictionary size: five tables fit a page
FAR_STEP = 2.6  # ring rows skipped per line that call for filtering
BLUR = 2  # rows averaged on each side, far lines only
INK = 0.45  # coverage that sets a pixel; low keeps thin strokes
SPAN = 1 / WTOP - 1 / WBOT


def width(y):
    """Text width on line y: linear, as for any plane seen in perspective."""
    return WTOP + (WBOT - WTOP) * y / (LINES - 1)


def row_offset(y):
    """Ring rows behind the newest one: distance goes as 1/width."""
    return round(DEPTH * (1 / width(y) - 1 / WBOT) / SPAN)


# Far slices replace near ones once a row is this old.
FAR = min(
    row_offset(y)
    for y in range(LINES - 1)
    if DEPTH * (1 / width(y) - 1 / width(y + 1)) / SPAN > FAR_STEP
)
# The ring index is one byte, and the far cursor must start in blank lines.
assert DEPTH < 256 and FAR < GAP * CELL


def edges(y):
    """Pixel x of each character cell boundary on line y."""
    w = width(y)
    return [round(160 - w / 2 + w * c / COLS) for c in range(COLS + 1)]


# Pen strokes as x,y hex digit pairs on a 0..a grid. The ROM font clogs up here.
# fmt: off
STROKES = {
    "A": "0a50aa 2787", "B": "000a8aa8a78505 0080a2a385", "C": "a2802002082a8aa8",
    "D": "000a7aa7a37000", "E": "a0000aaa 0585", "F": "a0000a 0585",
    "G": "a2802002082a8aa8a565", "H": "000a a0aa 05a5", "I": "505a",
    "J": "a0a88a2a0807", "K": "000a a006 44aa", "L": "000aaa", "M": "0a0057a0aa",
    "N": "0a00aaa0", "O": "2080a2a88a2a080220", "P": "0a0080a2a48606",
    "Q": "2080a2a88a2a080220 67aa", "R": "0a0080a2a48606 56aa",
    "S": "a2802002032585a7a88a2a08", "T": "00a0 505a", "U": "00082a8aa8a0",
    "V": "005aa0", "W": "002a548aa0", "X": "00aa a00a", "Y": "0055a0 555a",
    "Z": "00a00aaa", "0": "2080a2a88a2a080220", "1": "22505a", "2": "022080a2a30aaa",
    "3": "00a05484a6a88a2a08", "4": "7a7007a7", "5": "a0000474a6a88a2a08",
    "6": "802003082a8aa8a6842406", "7": "00a03a",
    "8": "2080a2a38525030220 2507082a8aa8a785", "9": "2a8aa7a2802002042686a4",
    " ": "", ".": "3a", ",": "393c", "!": "5056 5a", "'": "5053", "-": "2585",
    ":": "53 59", "?": "022080a2a35657 5a", "(": "7043477a", ")": "3063673a",
    "/": "0aa0",
}
# fmt: on
PEN_X, PEN_Y = 2.4, 2.0


@lru_cache(None)
def glyph(ch):
    """CELL rows of 24 font pixels: finer than the widest cell on screen."""
    f = [[0] * 24 for _ in range(CELL)]
    for path in STROKES[ch].split():
        p = [
            (3 + int(path[i], 16) * 1.75, 5.5 + int(path[i + 1], 16) * 2)
            for i in range(0, len(path), 2)
        ]
        for (x0, y0), (x1, y1) in zip(p, p[1:] or p):
            for k in range(61):
                cx, cy = x0 + (x1 - x0) * k / 60, y0 + (y1 - y0) * k / 60
                for r in range(CELL):
                    if abs(r + 0.5 - cy) <= PEN_Y:
                        for x in range(24):
                            if abs(x + 0.5 - cx) <= PEN_X:
                                f[r][x] = 1
    return f


def font_row(ch, r, blur):
    """Averaging rows keeps thin strokes from flickering where lines skip rows."""
    rows = [
        glyph(ch)[q] if 0 <= q < CELL else [0] * 24
        for q in range(r - blur, r + blur + 1)
    ]
    return tuple(sum(c) / len(rows) for c in zip(*rows))


def scale(s, w):
    """Slice s resampled to w pixels by area."""
    out = []
    for i in range(w):
        a, b = i * 24 / w, (i + 1) * 24 / w
        ink = sum(
            s[x] * (min(b, x + 1) - max(a, x))
            for x in range(int(a), min(24, int(b - 1e-9) + 1))
        )
        out.append(int(ink / (b - a) >= INK))
    return out


def load_text():
    """Checked here, as a bad character would only surface as an obscure error."""
    lines = [s.strip().upper() for s in (ROOT / "crawl.txt").read_text().splitlines()]
    for n, line in enumerate(lines, 1):
        if len(line) > COLS:
            raise SystemExit(f"crawl.txt:{n}: over {COLS} characters: {line!r}")
        for ch in line:
            if ch not in STROKES:
                raise SystemExit(f"crawl.txt:{n}: unsupported character {ch!r}")
    return [s.center(COLS) for s in lines + [""] * GAP]


def dictionary(chars):
    """Merge similar slices until SLICES remain (Ward clustering).

    Returns the slices, blank first, and an index by (char, row, is_far)."""
    count, users = {}, {}
    for ch in chars:
        for r in range(CELL):
            for far in (0, 1):
                s = font_row(ch, r, BLUR if far else 0)
                # Errors show most in the large near letters.
                count[s] = count.get(s, 0) + (1 if far else 4)
                users.setdefault(s, []).append((ch, r, far))
    blank = (0.0,) * 24
    groups = {
        i: (count[s], s, users[s]) for i, s in enumerate(sorted(count)) if s != blank
    }

    def cost(a, b):
        return (
            a[0] * b[0] / (a[0] + b[0]) * sum((p - q) ** 2 for p, q in zip(a[1], b[1]))
        )

    def nearest(i):
        return min(
            ((cost(groups[i], groups[j]), j) for j in groups if j != i),
            default=(9e9, i),
        )

    # Remember nearest neighbours: comparing all pairs at every merge is too slow.
    near = {i: nearest(i) for i in groups}
    while len(groups) > SLICES - 1:
        i = min(near, key=near.get)
        j = near[i][1]
        a, b = groups[i], groups.pop(j)
        n = a[0] + b[0]
        groups[i] = (
            n,
            tuple((a[0] * p + b[0] * q) / n for p, q in zip(a[1], b[1])),
            a[2] + b[2],
        )
        del near[j]
        for k in near:
            if k == i or near[k][1] in (i, j):
                near[k] = nearest(k)
            else:
                near[k] = min(near[k], (cost(groups[k], groups[i]), i))
    slices, index = [blank], {u: 0 for u in users.get(blank, [])}
    for _, s, us in groups.values():
        index.update(dict.fromkeys(us, len(slices)))
        slices.append(s)
    return slices, index
