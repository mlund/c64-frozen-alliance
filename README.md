# The Frozen Alliance

A Star Wars style opening for the PAL C64: clock wipe, logo, perspective crawl,
and a jump to light speed.

**[Watch it in the browser](https://mlund.github.io/c64-frozen-alliance/)**

    make run      # play in VICE
    make load     # load only; type RUN to start
    make d81      # bootable disk image, build/alliance.d81
    make check    # compare the crawl with a Python reference and check timing
    make web      # refresh the browser version in docs/

Edit `crawl.txt` to change the text (16 characters per line).

Needs 64tass, VICE, Python 3 and the High Voltage SID Collection, which holds the
music: *Star Wars - Leia's Theme* by LMan. Set `HVSC=` if it is not in
`~/Music/C64Music`.

## How it fits

- `tools/gen.py` unrolls the crawl. Each character cell has a fixed place on every
  line, so pre-scaled slices replace per-pixel work: 25 steps/s at 320 pixels.
- The stars below the logo are the upper sky turned half a circle. Those behind the
  text are sprites while it scrolls: the renderer has no time to draw around them.
- The logo needs two full bitmaps where the crawl lives, so the crawl stays packed
  until the logo is gone.
- The finale runs in the memory the crawl leaves behind, so nothing loads mid-show.
- `reference/` has the earlier version this grew from.
