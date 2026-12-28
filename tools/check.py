"""Run the crawl in VICE and compare its bitmap with an independent render.

The render shares the geometry and slices with the generator, but none of the
emitted code or tables: that is where mistakes hide."""

import re
import shutil
import subprocess
import sys
import time
from concurrent.futures import ThreadPoolExecutor
import logo
from model import CELL, COLS, FAR, LINES, ROOT, TOPROW
from model import dictionary, edges, load_text, row_offset, scale

B = ROOT / "build"
TICKS = [1, 40, 230, 300, 901, 1700]  # past 256: the ring must wrap cleanly
LABELS = (B / "crawl.lbl").read_text()
labels = dict(re.findall(r"^(\w+)\s*=\s*\$?(\w+)", LABELS, re.M))
drawn, main = labels["drawn"].zfill(4), labels["main"].zfill(4)


def reference(step):
    """The crawl as it should look, computed the slow and obvious way."""
    img = []
    for y in range(LINES):
        row, x, out = step - row_offset(y), edges(y), [0] * 320
        line, r = divmod(row, CELL)
        far = int(row_offset(y) >= FAR)
        for c in range(COLS if row >= 0 else 0):
            s = slices[index[text[line % len(text)][c], r, far]]
            out[x[c] : x[c + 1]] = scale(s, x[c + 1] - x[c])
        img.append(out)
    return img


def screen(ram, base):
    """Pixels of the crawl, undoing the C64's 8x8 cell order."""
    return [
        [
            ram[base + (TOPROW + y // 8) * 320 + (x & ~7) + y % 8] >> (7 - x % 8) & 1
            for x in range(320)
        ]
        for y in range(LINES)
    ]


text = load_text()
slices, index = dictionary(sorted(set("".join(text))))


# Headless and at full speed; timing is counted in cycles, so warp is harmless.
VICE = (
    "x64sc -console -default -model c64c -warp -sounddev dummy -autostartprgmode 1"
).split()
QUIET = dict(
    stdin=subprocess.DEVNULL,
    stdout=subprocess.DEVNULL,
    stderr=subprocess.DEVNULL,
    start_new_session=True,
)


def timing():
    """Worst cycles spent drawing a step, IRQs and music included."""
    log, mon = B / "trace.log", B / "trace.mon"
    log.unlink(missing_ok=True)
    mon.write_text(f"trace exec ${main}\ntrace exec ${drawn}\n")
    subprocess.run(
        VICE
        + [
            "-monlog",
            "-monlogname",
            str(log),
            "-moncommands",
            str(mon),
            "-limitcycles",
            "93000000",
            str(B / "frozen-alliance.prg"),
        ],
        timeout=60,
        **QUIET,
    )
    hits = [
        (pc, int(t))
        for pc, t in re.findall(
            r"^\.C:(\w{4}).*?(\d{5,})\s*$", log.read_text(errors="ignore"), re.M
        )
    ]
    return (
        [b[1] - a[1] for a, b in zip(hits, hits[1:]) if (a[0], b[0]) == (main, drawn)],
        hits[0][1],
    )


def run(step):
    """RAM at the moment step `step` has been drawn."""
    dump, mon = B / f"dump{step}.bin", B / f"check{step}.mon"
    dump.unlink(missing_ok=True)
    # Monitor numbers are hex. It must see RAM, not the I/O above it.
    mon.write_text(
        f"break exec ${drawn}\nignore 1 {step:x}\n"
        f'command 1 "bank ram ; bsave \\"{dump}\\" 0 $0000 $ffff"\n'
    )
    vice = subprocess.Popen(
        VICE + ["-moncommands", str(mon), str(B / "frozen-alliance.prg")], **QUIET
    )
    # The monitor waits for input after a break, so close VICE from here.
    try:
        deadline = time.time() + 40
        while time.time() < deadline and vice.poll() is None:
            if dump.exists() and dump.stat().st_size >= 0x10000:
                return dump.read_bytes()
            time.sleep(0.1)
    finally:
        vice.kill()
        vice.wait()
    sys.exit(f"step {step}: VICE produced no dump")


def finale():
    """When each phase of the finale starts.

    Built from a copy with a short text: the real one scrolls for over a minute."""
    top = B / "short"
    shutil.rmtree(top, ignore_errors=True)
    for part in ("src", "tools", "music"):
        shutil.copytree(ROOT / part, top / part)
    shutil.copy(ROOT / "Makefile", top)
    (top / "crawl.txt").write_text("THE END\n")
    subprocess.run(["make", "-C", str(top)], check=True, capture_output=True)
    at = dict(
        re.findall(
            r"finale\.(\w+)\s*=\s*\$(\w+)", (top / "build/finale.lbl").read_text()
        )
    )
    # Not the final idle loop: tracing that floods the log.
    phases = ["move", "panned", "jump", "tunnel", "flash", "arrive"]
    log, mon = top / "finale.log", top / "finale.mon"
    mon.write_text("".join(f"trace exec ${at[p]}\n" for p in phases))
    subprocess.run(
        VICE
        + [
            "-monlog",
            "-monlogname",
            str(log),
            "-moncommands",
            str(mon),
            "-limitcycles",
            "53000000",
            str(top / "build/frozen-alliance.prg"),
        ],
        timeout=60,
        **QUIET,
    )
    name = {at[p].zfill(4): p for p in phases}
    seen = {p: [] for p in phases}
    for pc, t in re.findall(
        r"^\.C:(\w{4}).*?(\d{5,})\s*$", log.read_text(errors="ignore"), re.M
    ):
        if pc in name:
            seen[name[pc]].append(int(t))
    return seen


# The intro must leave every star and nothing of the logo.
sky = bytearray(TOPROW * 320)
beside, _ = logo.lower(logo.stars()[0])
for cell, x, y in [s[:3] for s in logo.stars()[0]] + [logo.mirror(*s) for s in beside]:
    if cell < TOPROW * 40:
        sky[cell * 8 + y] |= 128 >> x

bad = 0
skies = set()
with ThreadPoolExecutor(3) as pool:
    cycles, end = pool.submit(timing), pool.submit(finale)
    for step, ram in zip(TICKS, pool.map(run, TICKS)):
        got = screen(ram, 0xC000 if ram[0x0A] else 0xE000)
        want = reference(step)
        for x, y in map(logo.at, beside):  # the crawl must leave these alone
            if y >= TOPROW * 8:
                want[y - TOPROW * 8][x] = 1
        # Colours of the sky: these differ between dumps if the stars twinkle.
        skies.add(ram[0xC000 : 0xC000 + 40 * (TOPROW - 1)])
        diff = sum(a != b for g, w in zip(got, want) for a, b in zip(g, w))
        stray = sum(a != b for a, b in zip(ram[0xE000:], sky))
        # $02 is the ring head: the right picture must come at the right step.
        ok = diff == stray == 0 and ram[0x02] == step & 255 and ram[0x0F] == 0
        bad += not ok
        print(
            f"step {step}: {diff} wrong pixels of {sum(map(sum, want))} set,",
            f"late flips {ram[0x0F]}, sky errors {stray}:",
            "ok" if ok else "FAIL",
        )
    spent, first = cycles.result()
    end = end.result()
# A step has two PAL frames of 312 lines, 63 cycles each, at 985248 Hz.
print(
    f"{len(spent)} steps: average {sum(spent) // max(1, len(spent))}, worst {max(spent, default=0)}"
    f" of {2 * 63 * 312} cycles"
)
print(f"crawl starts {first / 985248:.1f} s after power-on")
print(f"{len(skies)} different skies in {len(TICKS)} dumps")
bad += not spent or max(spent) > 2 * 63 * 312 or len(skies) < 2
if all(end.values()):
    pan = end["move"]
    print(
        "finale: "
        + ", ".join(f"{p} {(t[0] - pan[0]) / 985248:.1f} s" for p, t in end.items())
    )
    # One step per frame, or the pan stutters.
    slow = (pan[-1] - pan[0]) / 19656 - (len(pan) - 1)
    print(f"pan: {len(pan)} steps, {slow:.1f} frames behind")
    bad += slow > 1
else:
    print("finale incomplete:", {p: len(t) for p, t in end.items()})
    bad += 1
sys.exit(bad > 0)
