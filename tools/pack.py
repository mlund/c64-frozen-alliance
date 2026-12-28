"""Pack the crawl so the intro can use its memory.

Tokens: 0 end; 1-127 literals follow; $80+ match of (t & $3f) + 2 bytes,
offset one byte, or two if bit 6 is set."""

import re
import sys
from collections import defaultdict
from pathlib import Path


def pack(d):
    """Smallest encoding from the matches found: a greedy choice packs worse."""
    n, seen = len(d), defaultdict(list)
    options = []
    for i in range(n):
        best = {}  # longest match per offset size, as near ones are cheaper
        # Recent matches only: going further back is slow and gains little.
        for j in reversed(seen[d[i : i + 2]][-48:]):
            wide = i - j > 255
            k = 0
            while k < 65 and i + k < n and d[j + k] == d[i + k]:
                k += 1
            if k > best.get(wide, (1,))[0]:
                best[wide] = (k, i - j)
            if k == 65:
                break
        options.append(best)
        seen[d[i : i + 2]].append(i)
    # Backwards, so the cost of whatever follows is already known.
    cost, step = [0] * (n + 1), [None] * n
    lits = [0] * (n + 1)  # literals open at i: the next one is cheaper
    for i in range(n - 1, -1, -1):
        fresh = not 0 < lits[i + 1] < 127
        cost[i], step[i] = cost[i + 1] + 1 + fresh, (1, 0)
        lits[i] = 1 if fresh else lits[i + 1] + 1
        for wide, (k, off) in options[i].items():
            for m in range(k, 1, -1):
                c = cost[i + m] + 2 + wide
                if c < cost[i]:
                    cost[i], step[i], lits[i] = c, (m, off), 0
    out, run, i = bytearray(), bytearray(), 0

    def flush():
        while run:
            part = run[:127]
            out.extend(bytes([len(part)]) + part)
            del run[:127]

    while i < n:
        m, off = step[i]
        if off:
            flush()
            out.append(0x80 | (off > 255) << 6 | m - 2)
            out.extend(off.to_bytes(1 + (off > 255), "little"))
        else:
            run.append(d[i])
        i += m
    flush()
    return bytes(out) + b"\0"


def unpack(p, src, dst):
    """Mirror of the 6502 code; fails if output would overrun unread input."""
    out, i = bytearray(), 0
    while p[i]:
        t = p[i]
        i += 1
        if t < 0x80:
            out += p[i : i + t]
            i += t
        else:
            off = p[i] | (p[i + 1] << 8 if t & 0x40 else 0)
            i += 2 if t & 0x40 else 1
            for _ in range((t & 0x3F) + 2):
                out.append(out[-off])
        assert src is None or dst + len(out) <= src + i, "unpacking overruns its input"
    return bytes(out)


if __name__ == "__main__":
    image, labels, dest = sys.argv[1:]
    end = int(
        re.search(r"^crawlend\s*=\s*\$(\w+)", Path(labels).read_text(), re.M)[1], 16
    )
    # Pad to the load address, so that offsets equal C64 addresses.
    ram = bytes(0x0400) + Path(image).read_bytes()
    main, high, low = (
        ram[0x2000:end],
        ram[0xC400:].rstrip(b"\0"),
        ram[0x400:0x800].rstrip(b"\0"),
    )
    a, b, c = pack(main), pack(high), pack(low)
    # Ends at the screen: as far as possible from the output growing towards it.
    src = 0xC000 - len(a + b + c)
    assert (
        unpack(a, src, 0x2000) == main
        and unpack(b + c, None, 0xC400) == high
        and unpack(c, None, 0x400) == low
    )
    Path(dest).write_bytes(a + b + c)
    print(
        f"packed {len(main + high + low)} -> {len(a + b + c)} bytes, kept at ${src:04x}"
    )
