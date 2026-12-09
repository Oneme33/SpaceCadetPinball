#!/usr/bin/env python3
"""Puts the clean HD artwork of the scoreboard (tool/hd_scoreboard_art.webp:
logo, cadet and planet, with an empty BALL box) into the HD scoreboard
bitmap, instead of the ESRGAN version.

  python3 tool/hd_scoreboard.py [assets/original/hd/g2.png] [scale]

Only the art area is replaced (classic pixels x 10..192, y 10..171); the
frame, the score boxes and the rest of the bitmap stay as they are, and the
live BALL digit is still drawn over it by the game. Needs Pillow.
"""
import sys
from pathlib import Path

from PIL import Image

HERE = Path(__file__).parent
target = Path(sys.argv[1] if len(sys.argv) > 1 else 'assets/original/hd/g2.png')
scale = int(sys.argv[2]) if len(sys.argv) > 2 else 4

# The art area in classic scoreboard pixels (right and bottom exclusive).
L, T, R, B = 10, 10, 193, 172
# The same area inside the artwork, which carries a bevel of its own.
SRC = (7.5, 7.5, 1325.5, 1172.5)

art = Image.open(HERE / 'hd_scoreboard_art.webp').convert('RGB')
board = Image.open(target).convert('RGBA')
w, h = (R - L) * scale, (B - T) * scale
patch = art.resize((w, h), Image.LANCZOS, box=SRC).convert('RGBA')
board.paste(patch, (L * scale, T * scale))

# The BALL box as in the original: a frame one pixel wide (classic pixels
# x 158..189, y 136..167) around a transparent inside, where the game draws
# the ball number over black. The artwork has a thick frame there instead.
BOX = (158, 136, 190, 168)
x0, y0, x1, y1 = (v * scale for v in BOX)
px = board.load()
reds = [px[x, y] for y in range(y0, y0 + scale) for x in range(x0, x1)]
frame = tuple(sorted(c[i] for c in reds)[len(reds) // 2] for i in range(3)) + (255,)
for y in range(y0, y1):
    for x in range(x0, x1):
        inside = x0 + scale <= x < x1 - scale and y0 + scale <= y < y1 - scale
        px[x, y] = (0, 0, 0, 0) if inside else frame
board.save(target)
print(f'Scoreboard art placed in {target} ({w}x{h} at {L * scale},{T * scale})')
