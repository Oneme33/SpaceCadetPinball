#!/usr/bin/env python3
"""Polishes the HD versions of the table's small parts (bumpers, targets,
rollovers, gates, spinner flags, kickbacks, slingshots): ESRGAN gives them
ragged outlines, with stray bits sticking out of a bumper's cap and a
wavy edge on a flag. The colours stay ESRGAN's (the anime model, which keeps
small parts crisper); the outline is made anew from the original pixels:

- A part that is (nearly) convex, such as a bumper, a target or a rollover,
  gets the convex hull of its original pixels as outline: straight and
  round edges, anti-aliased.
- Other parts (flags, gates, kickbacks, slingshots) get their original
  silhouette, upscaled and smoothed, so staircases become clean edges and
  thin wires stay whole. A spinner flag's white plate gets its own hull on
  top, so the plate is a clean quadrilateral in every frame.

Colours under the new outline that ESRGAN left (half) transparent are taken
from their opaque neighbours; a light median removes ESRGAN's speckle and a
mild unsharp mask brings the detail back.

    python3 tool/hd_polish_parts.py <src dir> <esrgan dir> <out dir> <groups.json> [scale]

groups.json: {"parts": [group, …], "flags": [group, …]}, written by
tool/make_hd.dart. Needs `pip install Pillow numpy`.
"""
import json
import os
import sys
from statistics import NormalDist

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

# At least this share of the convex hull covered: drawn with the hull.
CONVEX = .88

# A flag plate's pixels are at least this bright (mean of R, G, B).
PLATE = 150


def smoothstep(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def hull(points):
    """Convex hull (Andrew's monotone chain), counter-clockwise."""
    pts = sorted(set(points))
    if len(pts) < 3:
        return pts

    def cross(o, a, b):
        return (a[0] - o[0]) * (b[1] - o[1]) - (a[1] - o[1]) * (b[0] - o[0])

    lo, up = [], []
    for p in pts:
        while len(lo) >= 2 and cross(lo[-2], lo[-1], p) <= 0:
            lo.pop()
        lo.append(p)
    for p in reversed(pts):
        while len(up) >= 2 and cross(up[-2], up[-1], p) <= 0:
            up.pop()
        up.append(p)
    return lo[:-1] + up[:-1]


def area(poly):
    s = 0
    for i, (x0, y0) in enumerate(poly):
        x1, y1 = poly[(i + 1) % len(poly)]
        s += x0 * y1 - x1 * y0
    return abs(s) / 2


def opaque(src):
    ys, xs = np.nonzero(np.asarray(src.getchannel('A')) > 0)
    return list(zip(xs.tolist(), ys.tolist()))


def convexity(points):
    """Share of the hull of the pixel squares that is covered."""
    corners = [(x + dx, y + dy) for x, y in points for dx in (0, 1) for dy in (0, 1)]
    return len(points) / max(area(hull(corners)), 1e-6)


def hull_mask(points, size, scale, grow=.5, ss=4):
    """Anti-aliased mask (0..1, size × scale) of the hull of the pixel
    centres, grown by [grow] original pixels so it covers what the pixels
    covered."""
    w, h = size
    s = scale * ss
    big = Image.new('L', (w * s, h * s), 0)
    hp = hull([(x + .5, y + .5) for x, y in points])
    if len(hp) >= 3:
        ImageDraw.Draw(big).polygon([(x * s, y * s) for x, y in hp], fill=255)
    # Grow: blur, then a threshold below one half moves a straight edge out
    # by grow (the blur's own profile).
    sigma = s * .4
    blurred = np.asarray(big.filter(ImageFilter.GaussianBlur(sigma))) / 255
    t = 1 - NormalDist().cdf(grow * s / sigma)
    m = Image.fromarray(((blurred > t) * 255).astype('uint8'))
    return np.asarray(m.resize((w * scale, h * scale), Image.BOX)) / 255


def silhouette(src, scale, sigma=.5):
    """The original silhouette upscaled and smoothed (0..1)."""
    a = src.getchannel('A').point(lambda v: 255 if v else 0)
    a = a.resize((src.width * scale, src.height * scale), Image.NEAREST)
    b = np.asarray(a.filter(ImageFilter.GaussianBlur(sigma * scale))) / 255
    return smoothstep(.4, .6, b)


def box(x, r):
    """Mean over a (2r+1)² window, edges clamped."""
    n = 2 * r + 1
    p = np.pad(x, ((r + 1, r), (r + 1, r)), mode='edge').cumsum(0).cumsum(1)
    return (p[n:, n:] - p[:-n, n:] - p[n:, :-n] + p[:-n, :-n]) / (n * n)


def fill_colours(rgb, alpha):
    """Pixels with less than half opacity take the mean colour of the
    opaque pixels around them, searching wider until one is found."""
    rgb = rgb.astype(float)
    w = (alpha > .5).astype(float)
    out, done = rgb.copy(), w > 0
    for r in (1, 2, 4, 8, 16, 32):
        den = box(w, r)
        ok = (den > 1e-3) & ~done
        if ok.any():
            for c in range(3):
                out[..., c][ok] = box(rgb[..., c] * w, r)[ok] / den[ok]
            done |= ok
    return out


def polish(src, esrgan, flag):
    k = esrgan.width // src.width
    alpha = np.asarray(esrgan.getchannel('A')) / 255
    # ESRGAN may grow halos beyond the original silhouette: not its colours.
    near = np.asarray(src.getchannel('A').resize(esrgan.size, Image.BICUBIC)) / 255
    alpha = np.minimum(alpha, np.clip(near * 1.6, 0, 1))
    rgb = np.asarray(esrgan.convert('RGB').filter(ImageFilter.MedianFilter(3)))
    rgb = fill_colours(rgb, alpha)

    points = opaque(src)
    if convexity(points) >= CONVEX:
        mask = hull_mask(points, src.size, k)
    else:
        mask = silhouette(src, k)
        if flag:
            px = np.asarray(src.convert('RGBA')).astype(int)
            lum = px[..., :3].mean(-1)
            plate = [(x, y) for x, y in points if lum[y, x] > PLATE]
            if len(plate) >= 3:
                mask = np.maximum(mask, hull_mask(plate, src.size, k, grow=.45))

    colour = Image.fromarray(np.clip(rgb, 0, 255).round().astype('uint8'))
    out = colour.filter(ImageFilter.UnsharpMask(2, 60, 2)).convert('RGBA')
    out.putalpha(Image.fromarray((mask * 255).round().astype('uint8')))
    return out


def main():
    src_dir, esrgan_dir, out_dir, groups_path = sys.argv[1:5]
    groups = json.load(open(groups_path))
    flags = set(groups.get('flags', []))
    done = 0
    for g in groups['parts']:
        name = f'g{g}.png'
        if not os.path.exists(os.path.join(esrgan_dir, name)):
            continue
        src = Image.open(os.path.join(src_dir, name)).convert('RGBA')
        esrgan = Image.open(os.path.join(esrgan_dir, name)).convert('RGBA')
        if src.width == 0 or esrgan.width < src.width:
            continue
        polish(src, esrgan, g in flags).save(os.path.join(out_dir, name))
        done += 1
    print(f'Polished {done} part sprites')


if __name__ == '__main__':
    main()
