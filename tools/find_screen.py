#!/usr/bin/env python3
"""Find where the watch screen is in a simulator screenshot.

Usage: find_screen.py SHOT.png DEVICE_DIR SIZE   ->  prints WxH+X+Y for magick -crop

The device picture (DEVICE_DIR/simulator.json "image") is not centred in the window,
and the window size changes per device. So we search the screenshot for a strip of the
bezel just above the screen, then add the offset from simulator.json display.location.
The search is done at 1/4 size first, then at full size near that spot.
"""
import json
import os
import re
import subprocess
import sys
import tempfile

PAD_X, PAD_Y, STRIP_H = 20, 28, 24
SCALE = 4


def run(*args):
    r = subprocess.run(["magick", *args], capture_output=True, text=True)
    return r.stdout + r.stderr


def search(big, small):
    """Return (x, y) of the best match of small in big."""
    out = run("compare", "-metric", "RMSE", "-subimage-search", big, small, "null:")
    # output: "1234.5 (0.0188) @ 130,221". Warnings may also contain "@", so match the numbers.
    m = re.search(r"\) @ (\d+),(\d+)", out)
    if not m:
        sys.exit("find_screen: no match in: " + out[:300])
    return int(m.group(1)), int(m.group(2))


def main():
    shot, dev_dir, size = sys.argv[1], sys.argv[2], int(sys.argv[3])
    j = json.load(open(os.path.join(dev_dir, "simulator.json")))
    loc = j["display"]["location"]
    lx, ly = loc["x"], loc["y"]
    img = os.path.join(dev_dir, j["image"])
    tw = size + 2 * PAD_X
    with tempfile.TemporaryDirectory() as tmp:
        tpl = os.path.join(tmp, "tpl.png")
        run(img, "-crop", f"{tw}x{STRIP_H}+{lx - PAD_X}+{ly - PAD_Y}", "+repage",
            "-background", "black", "-flatten", "-strip", tpl)
        big_s, tpl_s = os.path.join(tmp, "big_s.png"), os.path.join(tmp, "tpl_s.png")
        run(shot, "-resize", f"{100 // SCALE}%", big_s)
        run(tpl, "-resize", f"{100 // SCALE}%", tpl_s)
        cx, cy = search(big_s, tpl_s)
        m = 2 * SCALE
        ox, oy = max(cx * SCALE - m, 0), max(cy * SCALE - m, 0)
        area = os.path.join(tmp, "area.png")
        run(shot, "-crop", f"{tw + 2 * m}x{STRIP_H + 2 * m}+{ox}+{oy}", "+repage", area)
        fx, fy = search(area, tpl)
    print(f"{size}x{size}+{ox + fx + PAD_X}+{oy + fy + PAD_Y}")


if __name__ == "__main__":
    main()
