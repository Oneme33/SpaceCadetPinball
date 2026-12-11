#!/usr/bin/env python3
"""HD versions of the lamps and the ball, which Real-ESRGAN gets wrong
(a lamp of a few pixels comes out as a rectangle, the small balls square).

- A round lamp (its opaque pixels fill the ellipse of its bounding box) is
  drawn anew as a smooth ellipse, coloured from the centre outwards with
  the original's own colours (its radial colour profile): the same bright
  core and dark rim, now round at any size.
- The mission arrows (lite300–lite322) are a dither of a few pixels that
  no upscaler makes crisp: an arrow (head and shaft) is fitted to each
  one's pixels and drawn clean, in the lamp's own colours, dark at the
  rim and bright inside, kept within where the original lamp was.
- Other lamps (triangles, arrows) use xBRZ, made for pixel art.
- The ball keeps its own picture (highlight, reflection, rim) upscaled
  smoothly, cut to an exact circle with a soft edge.
Every other sprite keeps its ESRGAN version.

    python3 tool/hd_small_sprites.py <src dir> <out dir> <groups.json> [scale]

groups.json: {"lamps": [group, …], "balls": [group, …], "arrows": [group, …]},
written by tool/make_hd.dart. Needs `pip install xbrz.py Pillow numpy`.
"""
import json
import math
import os
import sys

import numpy as np
from PIL import Image, ImageFilter

from hd_polish_parts import silhouette

BINS = 10

# Lamps up to this size (pixels) are redrawn; larger ones keep ESRGAN.
LAMP_LIMIT = 16


def lamp(im, scale):
    """The lamp redrawn round, or None if the sprite is not round."""
    w, h = im.size
    px = im.load()
    opaque = [(x, y) for y in range(h) for x in range(w) if px[x, y][3] > 0]
    if len(opaque) < 6:
        return None
    x0 = min(p[0] for p in opaque); x1 = max(p[0] for p in opaque) + 1
    y0 = min(p[1] for p in opaque); y1 = max(p[1] for p in opaque) + 1
    cx, cy = (x0 + x1) / 2, (y0 + y1) / 2
    rx, ry = (x1 - x0) / 2, (y1 - y0) / 2
    if rx < 1.5 or ry < 1.5 or max(rx, ry) / min(rx, ry) > 2.2:
        return None

    def rho(x, y):
        return math.hypot((x - cx) / rx, (y - cy) / ry)

    # Round: the opaque pixels and the ellipse mostly coincide.
    inside = {(x, y) for y in range(h) for x in range(w) if rho(x + .5, y + .5) <= 1}
    mask = set(opaque)
    iou = len(inside & mask) / max(1, len(inside | mask))
    if iou < 0.72:
        return None

    # Radial profile of colour and opacity, centre to rim.
    acc = [[0, 0, 0, 0, 0] for _ in range(BINS)]
    for y in range(h):
        for x in range(w):
            r = rho(x + .5, y + .5)
            if r > 1.15:
                continue
            b = min(BINS - 1, int(r / 1.15 * BINS))
            p = px[x, y]
            a = p[3] / 255
            acc[b][0] += p[0] * a; acc[b][1] += p[1] * a; acc[b][2] += p[2] * a
            acc[b][3] += a; acc[b][4] += 1
    prof = []
    for r, g, b, a, n in acc:
        prof.append(None if a == 0 else (r / a, g / a, b / a, a / n))
    # Fill gaps from the neighbours (inwards first).
    for i in range(BINS):
        if prof[i] is None:
            j = next((k for k in range(i - 1, -1, -1) if prof[k]), None)
            if j is None:
                j = next(k for k in range(i + 1, BINS) if prof[k])
            prof[i] = prof[j]

    def sample(r):
        t = min(r / 1.15 * BINS - .5, BINS - 1.0)
        if t <= 0:
            return prof[0]
        i = int(t); f = t - i
        a, b = prof[i], prof[min(i + 1, BINS - 1)]
        return tuple(a[k] + (b[k] - a[k]) * f for k in range(4))

    W, H = w * scale, h * scale
    out = Image.new('RGBA', (W, H), (0, 0, 0, 0))
    o = out.load()
    ss = 4  # supersampling for smooth edges
    for Y in range(H):
        for X in range(W):
            r_sum = g_sum = b_sum = a_sum = 0.0
            for sy in range(ss):
                for sx in range(ss):
                    x = (X + (sx + .5) / ss) / scale
                    y = (Y + (sy + .5) / ss) / scale
                    r = rho(x, y)
                    if r > 1.15:
                        continue
                    cr, cg, cb, ca = sample(r)
                    # Soft edge just outside the ellipse.
                    ca *= max(0.0, min(1.0, (1.15 - r) / 0.15)) if r > 1 else 1
                    r_sum += cr * ca; g_sum += cg * ca; b_sum += cb * ca; a_sum += ca
            if a_sum > 0:
                o[X, Y] = (round(r_sum / a_sum), round(g_sum / a_sum),
                           round(b_sum / a_sum), round(255 * a_sum / (ss * ss)))
    return out


def ball(im, scale):
    """The ball's own picture upscaled smoothly and cut to a circle."""
    w, h = im.size
    px = im.load()
    opaque = [(x, y) for y in range(h) for x in range(w) if px[x, y][3] > 0]
    x0 = min(p[0] for p in opaque); x1 = max(p[0] for p in opaque) + 1
    y0 = min(p[1] for p in opaque); y1 = max(p[1] for p in opaque) + 1
    cx, cy = (x0 + x1) / 2 * scale, (y0 + y1) / 2 * scale
    r = min(x1 - x0, y1 - y0) / 2 * scale
    # Transparent pixels carry the neighbouring colour (see make_hd's bleed),
    # so the smooth scale does not darken the edge.
    rgb = im.convert('RGB').resize((w * scale, h * scale), Image.BICUBIC)
    rgb = rgb.filter(ImageFilter.UnsharpMask(radius=2, percent=90, threshold=2))
    out = Image.new('RGBA', rgb.size, (0, 0, 0, 0))
    o, c = out.load(), rgb.load()
    for y in range(h * scale):
        for x in range(w * scale):
            a = max(0.0, min(1.0, r - math.hypot(x + .5 - cx, y + .5 - cy) + .5))
            if a > 0:
                p = c[x, y]
                o[x, y] = (p[0], p[1], p[2], round(255 * a))
    return out


# --- Mission arrows ---------------------------------------------------------

FIT_SS = 4  # samples per original pixel when fitting


def _in_arrow(x, y, p):
    """Which points (x, y) lie in the arrow p = (cx, cy, angle, length,
    head width, head length, shaft width), pointing along its angle."""
    cx, cy, ang, length, width, head, shaft = p
    c, s = math.cos(ang), math.sin(ang)
    dx, dy = x - cx, y - cy
    u, v = dx * c + dy * s, -dx * s + dy * c
    tip = length / 2
    in_head = (u <= tip) & (u >= tip - head) & (np.abs(v) <= width / 2 * (tip - u) / head)
    in_shaft = (u >= -tip) & (u <= tip - head) & (np.abs(v) <= shaft / 2)
    return in_head | in_shaft


def _fit_arrow(im):
    """The arrow that best covers the lamp's pixels, and how well (IoU)."""
    a = np.asarray(im.getchannel('A')) > 0
    h, w = a.shape
    m = np.repeat(np.repeat(a, FIT_SS, 0), FIT_SS, 1)
    ys, xs = np.mgrid[0:h * FIT_SS, 0:w * FIT_SS]
    xs = (xs + .5) / FIT_SS
    ys = (ys + .5) / FIT_SS

    def score(p):
        r = _in_arrow(xs, ys, p)
        return (r & m).sum() / max((r | m).sum(), 1)

    py, px = np.nonzero(a)
    cx, cy = px.mean() + .5, py.mean() + .5
    size = max(h, w)
    best, p = 0, None
    for deg in range(0, 360, 6):
        for length in np.arange(size * .7, size * 1.5, .75):
            for k in (.7, .85, 1.0):
                q = (cx, cy, math.radians(deg), length, length * k,
                     length * .5, length * k * .45)
                sc = score(q)
                if sc > best:
                    best, p = sc, q
    p = list(p)
    step = [.5, .5, math.radians(3), .5, .5, .5, .4]
    for _ in range(6):
        for i in range(7):
            for d in (-1, 1):
                q = p.copy()
                q[i] += d * step[i]
                sc = score(q)
                if sc > best:
                    best, p = sc, q
        step = [s * .6 for s in step]
    return p, best


def arrow(im, scale):
    """The mission arrow drawn clean, or None if no arrow fits its pixels."""
    p, iou = _fit_arrow(im)
    if iou < .7:
        return None
    w, h = im.size
    ss = 4
    ys, xs = np.mgrid[0:h * scale * ss, 0:w * scale * ss]
    cover = _in_arrow((xs + .5) / (scale * ss), (ys + .5) / (scale * ss), p)
    cover = cover.astype(float).reshape(h * scale, ss, w * scale, ss).mean((1, 3))
    # Within where the lamp was (a rail over it, the bitmap's edge), grown
    # by a pixel so the arrow's own edge stays sharp.
    grown = Image.new('RGBA', im.size)
    grown.putalpha(im.getchannel('A').filter(ImageFilter.MaxFilter(3)))
    alpha = cover * silhouette(grown, scale, sigma=.35)

    # The lamp's own colours: its dark pixels at the rim, its light ones
    # (a little lighter still) inside.
    px = np.asarray(im).astype(float)
    o = px[..., :3][px[..., 3] > 0]
    lum = o.mean(1)
    dark = o[lum <= np.percentile(lum, 30)].mean(0)
    light = o[lum >= np.percentile(lum, 90)].mean(0)
    light = light + (255 - light) * .25
    sel = (lum > np.percentile(lum, 30)) & (lum < np.percentile(lum, 80))
    mid = o[sel].mean(0) if sel.any() else (dark + light) / 2
    # How far inside the arrow (by erosion), 0 at the rim, 1 deepest.
    m = Image.fromarray(((cover > .5) * 255).astype('uint8'))
    depth = np.zeros(cover.shape)
    for i in range(1, 4 * scale * max(w, h)):
        b = np.asarray(m) > 0
        if not b.any():
            break
        depth[b] = i
        m = m.filter(ImageFilter.MinFilter(3))
    t = np.clip(depth / max(depth.max(), 1), 0, 1)[..., None]
    rgb = np.where(t < .35, dark + (mid - dark) * (t / .35),
                   mid + (light - mid) * ((t - .35) / .65))
    out = Image.fromarray(np.clip(rgb, 0, 255).round().astype('uint8'))
    out = out.filter(ImageFilter.GaussianBlur(scale * .3)).convert('RGBA')
    out.putalpha(Image.fromarray((alpha * 255).round().astype('uint8')))
    return out


def main():
    src, dst = sys.argv[1], sys.argv[2]
    groups = json.load(open(sys.argv[3]))
    scale = int(sys.argv[4]) if len(sys.argv) > 4 else 4
    counts = {'round lamps': 0, 'mission arrows': 0, 'other lamps (xBRZ)': 0,
              'balls': 0}
    arrows = set(groups.get('arrows', []))
    for kind in ('lamps', 'balls'):
        for g in groups[kind]:
            path = os.path.join(src, f'g{g}.png')
            if not os.path.exists(path):
                continue
            im = Image.open(path).convert('RGBA')
            # Larger lamps (the big arrows) come out of ESRGAN well.
            if kind == 'lamps' and max(im.size) > LAMP_LIMIT:
                continue
            if kind == 'balls':
                out = ball(im, scale)
                counts['balls'] += 1
            elif g in arrows and (out := arrow(im, scale)) is not None:
                counts['mission arrows'] += 1
            else:
                out = lamp(im, scale)
                if out is not None:
                    counts['round lamps'] += 1
                else:
                    import xbrz
                    out = xbrz.scale_pillow(im, scale)
                    counts['other lamps (xBRZ)'] += 1
            out.save(os.path.join(dst, f'g{g}.png'))
    print('Redrawn: ' + ', '.join(f'{n} {k}' for k, n in counts.items()))


if __name__ == '__main__':
    main()
