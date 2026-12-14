#!/usr/bin/env python3
"""Generate the SlotDefense app icon and asset-catalog color sets.

Usage:  python3 -I Tools/make_icon.py [preview_path]

Draws everything procedurally with PIL (4x supersampled, then downscaled):
dark indigo radial background, castle crenellations on top of a golden slot
frame, three reels showing a sword, a bow & arrow and a magic orb, sparkles.
Writes a 1024x1024 RGB PNG (no alpha) plus Contents.json files.
"""
import json
import math
import os
import sys

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
XCASSETS = os.path.join(ROOT, "SlotDefense", "Resources", "Assets.xcassets")

SIZE = 1024
SS = 4
W = SIZE * SS


def s(v):
    """Scale a 1024-space coordinate to the supersampled canvas."""
    return int(round(v * SS))


def hex_rgb(h):
    h = h.lstrip("#")
    return tuple(int(h[i:i + 2], 16) for i in (0, 2, 4))


# --------------------------------------------------------------------------
# helpers
# --------------------------------------------------------------------------

def radial_gradient(size, center, radius, inner, outer, gamma=1.0):
    h, w = size[1], size[0]
    yy, xx = np.mgrid[0:h, 0:w].astype(np.float32)
    d = np.sqrt((xx - center[0]) ** 2 + (yy - center[1]) ** 2) / radius
    t = np.clip(d, 0, 1) ** gamma
    inner = np.array(inner, np.float32)
    outer = np.array(outer, np.float32)
    arr = inner[None, None, :] * (1 - t[..., None]) + outer[None, None, :] * t[..., None]
    return Image.fromarray(arr.astype(np.uint8), "RGB")


def linear_gradient(size, stops, vertical=True):
    """stops: list of (pos 0..1, rgb)."""
    w, h = size
    n = h if vertical else w
    t = np.linspace(0, 1, n, dtype=np.float32)
    out = np.zeros((n, 3), np.float32)
    for c in range(3):
        out[:, c] = np.interp(t, [p for p, _ in stops], [col[c] for _, col in stops])
    if vertical:
        arr = np.broadcast_to(out[:, None, :], (h, w, 3))
    else:
        arr = np.broadcast_to(out[None, :, :], (h, w, 3))
    return Image.fromarray(np.ascontiguousarray(arr).astype(np.uint8), "RGB")


def paint(base, mask, fill):
    """Composite `fill` (RGB color tuple or RGB image) onto base through mask."""
    if isinstance(fill, tuple):
        fill = Image.new("RGB", base.size, fill)
    base.paste(fill, (0, 0), mask)


def new_mask():
    return Image.new("L", (W, W), 0)


def glow(base, mask, color, blur, strength=1.0):
    m = mask.filter(ImageFilter.GaussianBlur(blur))
    if strength != 1.0:
        m = m.point(lambda v: min(255, int(v * strength)))
    paint(base, m, color)


GOLD_STOPS = [(0.0, hex_rgb("#FFF3B0")), (0.35, hex_rgb("#FFD45C")),
              (0.6, hex_rgb("#F5B83D")), (1.0, hex_rgb("#B8741A"))]


def gold_fill(box):
    """Full-canvas gold gradient image spanning the given vertical box."""
    y0, y1 = box
    img = Image.new("RGB", (W, W), GOLD_STOPS[-1][1])
    grad = linear_gradient((W, max(1, y1 - y0)), GOLD_STOPS)
    img.paste(grad, (0, y0))
    top = Image.new("RGB", (W, max(1, y0)), GOLD_STOPS[0][1])
    img.paste(top, (0, 0))
    return img


def sparkle(draw, cx, cy, r, color=(255, 255, 255, 255)):
    """Four-pointed star."""
    k = r * 0.22
    pts = [(cx, cy - r), (cx + k, cy - k), (cx + r, cy), (cx + k, cy + k),
           (cx, cy + r), (cx - k, cy + k), (cx - r, cy), (cx - k, cy - k)]
    draw.polygon([(s(x), s(y)) for x, y in pts], fill=color)


# --------------------------------------------------------------------------
# symbols (drawn on RGBA layers, 1024-space coords)
# --------------------------------------------------------------------------

def layer():
    return Image.new("RGBA", (W, W), (0, 0, 0, 0))


def draw_sword(cx, cy, scale, angle):
    L = layer()
    d = ImageDraw.Draw(L)
    u = scale
    # outline pass first (thicker dark silhouette), then colors
    dark = (25, 12, 45, 255)
    o = 9 * u / 100

    def blade(off, col_l, col_r):
        tip = (cx, cy - 120 * u / 100 - off)
        bl = (cx - 22 * u / 100 - off, cy - 70 * u / 100)
        br = (cx + 22 * u / 100 + off, cy - 70 * u / 100)
        bbl = (cx - 22 * u / 100 - off, cy + 52 * u / 100 + off)
        bbr = (cx + 22 * u / 100 + off, cy + 52 * u / 100 + off)
        if off:
            d.polygon([(s(x), s(y)) for x, y in [tip, br, bbr, bbl, bl]], fill=dark)
        else:
            d.polygon([(s(x), s(y)) for x, y in [tip, (cx, cy - 70 * u / 100), (cx, cy + 52 * u / 100), bbl, bl]], fill=col_l)
            d.polygon([(s(x), s(y)) for x, y in [tip, br, bbr, (cx, cy + 52 * u / 100), (cx, cy - 70 * u / 100)]], fill=col_r)

    blade(o, None, None)
    # guard + grip outlines
    d.rounded_rectangle([s(cx - 70 * u / 100 - o), s(cy + 48 * u / 100 - o), s(cx + 70 * u / 100 + o), s(cy + 74 * u / 100 + o)], radius=s(14 * u / 100), fill=dark)
    d.rectangle([s(cx - 14 * u / 100 - o), s(cy + 70 * u / 100), s(cx + 14 * u / 100 + o), s(cy + 122 * u / 100)], fill=dark)
    d.ellipse([s(cx - 22 * u / 100 - o), s(cy + 112 * u / 100 - o), s(cx + 22 * u / 100 + o), s(cy + 156 * u / 100 + o)], fill=dark)
    blade(0, (235, 242, 255, 255), (160, 178, 210, 255))
    # fuller
    d.line([s(cx), s(cy - 80 * u / 100), s(cx), s(cy + 40 * u / 100)], fill=(120, 140, 185, 255), width=s(5 * u / 100))
    # guard
    d.rounded_rectangle([s(cx - 70 * u / 100), s(cy + 48 * u / 100), s(cx + 70 * u / 100), s(cy + 74 * u / 100)], radius=s(12 * u / 100), fill=(255, 205, 80, 255))
    d.rounded_rectangle([s(cx - 70 * u / 100), s(cy + 62 * u / 100), s(cx + 70 * u / 100), s(cy + 74 * u / 100)], radius=s(6 * u / 100), fill=(200, 130, 30, 255))
    # grip
    d.rectangle([s(cx - 14 * u / 100), s(cy + 74 * u / 100), s(cx + 14 * u / 100), s(cy + 120 * u / 100)], fill=(120, 60, 30, 255))
    for k in range(3):
        yy = cy + (82 + k * 13) * u / 100
        d.line([s(cx - 14 * u / 100), s(yy), s(cx + 14 * u / 100), s(yy + 7 * u / 100)], fill=(80, 38, 18, 255), width=s(4 * u / 100))
    # pommel
    d.ellipse([s(cx - 22 * u / 100), s(cy + 112 * u / 100), s(cx + 22 * u / 100), s(cy + 156 * u / 100)], fill=(255, 205, 80, 255))
    d.ellipse([s(cx - 9 * u / 100), s(cy + 120 * u / 100), s(cx + 5 * u / 100), s(cy + 134 * u / 100)], fill=(255, 245, 200, 255))
    return L.rotate(angle, resample=Image.BICUBIC, center=(s(cx), s(cy)))


def draw_bow(cx, cy, scale):
    L = layer()
    d = ImageDraw.Draw(L)
    u = scale / 100
    dark = (25, 12, 45, 255)
    R = 128 * u
    # bow: arc on the left, opening to the right; string vertical
    acx = cx + 40 * u
    box = [s(acx - R), s(cy - R), s(acx + R), s(cy + R)]
    a0, a1 = 112, 248
    d.arc(box, a0, a1, fill=dark, width=s(36 * u))
    tips = []
    for a in (a0, a1):
        x = acx + R * math.cos(math.radians(a))
        y = cy + R * math.sin(math.radians(a))
        tips.append((x, y))
    # string
    d.line([s(tips[0][0]), s(tips[0][1]), s(tips[1][0]), s(tips[1][1])], fill=dark, width=s(12 * u))
    d.line([s(tips[0][0]), s(tips[0][1]), s(tips[1][0]), s(tips[1][1])], fill=(250, 240, 220, 255), width=s(5 * u))
    d.arc(box, a0, a1, fill=(150, 80, 35, 255), width=s(22 * u))
    d.arc([box[0] + s(4 * u), box[1] + s(4 * u), box[2] - s(4 * u), box[3] - s(4 * u)], a0 + 6, a1 - 6, fill=(205, 125, 60, 255), width=s(8 * u))
    # gold tips + grip
    for x, y in tips:
        d.ellipse([s(x - 14 * u), s(y - 14 * u), s(x + 14 * u), s(y + 14 * u)], fill=dark)
        d.ellipse([s(x - 9 * u), s(y - 9 * u), s(x + 9 * u), s(y + 9 * u)], fill=(255, 205, 80, 255))
    gx = acx - R + 22 * u
    d.rounded_rectangle([s(gx - 18 * u), s(cy - 26 * u), s(gx + 18 * u), s(cy + 26 * u)], radius=s(8 * u), fill=dark)
    d.rounded_rectangle([s(gx - 12 * u), s(cy - 20 * u), s(gx + 12 * u), s(cy + 20 * u)], radius=s(6 * u), fill=(255, 205, 80, 255))

    # arrow, diagonal through the bow
    A = layer()
    ad = ImageDraw.Draw(A)
    x0, x1 = cx - 125 * u, cx + 120 * u
    ad.line([s(x0), s(cy), s(x1 - 30 * u), s(cy)], fill=dark, width=s(18 * u))
    ad.polygon([(s(x1 + 8 * u), s(cy)), (s(x1 - 48 * u), s(cy - 34 * u)), (s(x1 - 48 * u), s(cy + 34 * u))], fill=dark)
    ad.line([s(x0), s(cy), s(x1 - 30 * u), s(cy)], fill=(240, 220, 170, 255), width=s(8 * u))
    ad.polygon([(s(x1), s(cy)), (s(x1 - 40 * u), s(cy - 24 * u)), (s(x1 - 40 * u), s(cy + 24 * u))], fill=(225, 235, 255, 255))
    # fletching
    for sign in (-1, 1):
        pts = [(x0 + 4 * u, cy), (x0 - 22 * u, cy + sign * 30 * u), (x0 + 30 * u, cy + sign * 30 * u), (x0 + 50 * u, cy)]
        ad.polygon([(s(x), s(y)) for x, y in pts], fill=dark)
        pts2 = [(x0 + 10 * u, cy + sign * 3 * u), (x0 - 8 * u, cy + sign * 22 * u), (x0 + 28 * u, cy + sign * 22 * u), (x0 + 42 * u, cy + sign * 3 * u)]
        ad.polygon([(s(x), s(y)) for x, y in pts2], fill=(70, 200, 120, 255))
    A = A.rotate(32, resample=Image.BICUBIC, center=(s(cx), s(cy)))
    L.alpha_composite(A)
    return L


def draw_orb(base, cx, cy, r):
    """Glowing magic orb painted directly on base (RGB)."""
    # halo
    m = new_mask()
    ImageDraw.Draw(m).ellipse([s(cx - r * 1.25), s(cy - r * 1.25), s(cx + r * 1.25), s(cy + r * 1.25)], fill=255)
    glow(base, m, (190, 110, 255), s(28), 0.9)
    # small gold pedestal under the orb (drawn first so the orb sits in it)
    d2 = new_mask()
    ImageDraw.Draw(d2).polygon([(s(cx - r * 0.62), s(cy + r * 0.7)), (s(cx + r * 0.62), s(cy + r * 0.7)),
                                (s(cx + r * 0.42), s(cy + r * 1.28)), (s(cx - r * 0.42), s(cy + r * 1.28))], fill=255)
    paint(base, d2.filter(ImageFilter.MaxFilter(2 * SS * 4 + 1)), (25, 12, 45))
    paint(base, d2, gold_fill((s(cy + r * 0.7), s(cy + r * 1.3))))
    # dark outline
    m = new_mask()
    ImageDraw.Draw(m).ellipse([s(cx - r - 9), s(cy - r - 9), s(cx + r + 9), s(cy + r + 9)], fill=255)
    paint(base, m, (25, 12, 45))
    # body: radial gradient
    m = new_mask()
    ImageDraw.Draw(m).ellipse([s(cx - r), s(cy - r), s(cx + r), s(cy + r)], fill=255)
    grad = radial_gradient((W, W), (s(cx - r * 0.3), s(cy - r * 0.35)), s(r * 1.5),
                           hex_rgb("#F3D9FF"), hex_rgb("#4C1D95"), gamma=0.8)
    mid = radial_gradient((W, W), (s(cx - r * 0.3), s(cy - r * 0.35)), s(r * 1.5),
                          hex_rgb("#C084FC"), hex_rgb("#3B0E7A"), gamma=0.7)
    grad = Image.blend(grad, mid, 0.55)
    paint(base, m, grad)
    # swirling inner light
    L = layer()
    d = ImageDraw.Draw(L)
    d.arc([s(cx - r * 0.7), s(cy - r * 0.7), s(cx + r * 0.7), s(cy + r * 0.7)], 200, 330, fill=(140, 240, 255, 230), width=s(r * 0.1))
    d.arc([s(cx - r * 0.45), s(cy - r * 0.45), s(cx + r * 0.45), s(cy + r * 0.45)], 20, 150, fill=(140, 240, 255, 200), width=s(r * 0.08))
    base.paste(L.convert("RGB"), (0, 0), L.split()[3])
    # core star
    L2 = layer()
    sparkle(ImageDraw.Draw(L2), cx + r * 0.05, cy + r * 0.08, r * 0.42, (255, 255, 255, 255))
    base.paste(L2.convert("RGB"), (0, 0), L2.split()[3])
    # specular highlight
    m = new_mask()
    ImageDraw.Draw(m).ellipse([s(cx - r * 0.62), s(cy - r * 0.72), s(cx - r * 0.15), s(cy - r * 0.38)], fill=200)
    m = m.filter(ImageFilter.GaussianBlur(s(4)))
    paint(base, m, (255, 255, 255))


# --------------------------------------------------------------------------
# composition
# --------------------------------------------------------------------------

def render():
    img = radial_gradient((W, W), (W * 0.5, W * 0.42), W * 0.78,
                          hex_rgb("#5B2BB5"), hex_rgb("#120A2E"), gamma=1.1)

    # soft light rays behind the machine
    rays = new_mask()
    rd = ImageDraw.Draw(rays)
    c = (s(512), s(500))
    for i in range(12):
        a = i * 30 + 15
        a0, a1 = math.radians(a - 5), math.radians(a + 5)
        R = s(900)
        rd.polygon([c, (c[0] + R * math.cos(a0), c[1] + R * math.sin(a0)),
                    (c[0] + R * math.cos(a1), c[1] + R * math.sin(a1))], fill=40)
    rays = rays.filter(ImageFilter.GaussianBlur(s(10)))
    paint(img, rays, (170, 130, 255))

    # ---- geometry (1024 space) ----
    fx0, fx1 = 92, 932          # frame outer x
    fy0, fy1 = 318, 790         # frame outer y
    border = 40
    merlon_h = 78
    merlon_w = 104

    # castle crenellations sitting on top of the frame
    cren = new_mask()
    cd = ImageDraw.Draw(cren)
    n = 5
    span = fx1 - fx0
    gap = (span - n * merlon_w) / (n - 1)
    for i in range(n):
        x = fx0 + i * (merlon_w + gap)
        cd.rounded_rectangle([s(x), s(fy0 - merlon_h), s(x + merlon_w), s(fy0 + 40)], radius=s(12), fill=255)
    # frame body
    frame = new_mask()
    ImageDraw.Draw(frame).rounded_rectangle([s(fx0), s(fy0), s(fx1), s(fy1)], radius=s(56), fill=255)
    # base/plinth under the frame
    plinth = new_mask()
    ImageDraw.Draw(plinth).rounded_rectangle([s(fx0 + 60), s(fy1 - 30), s(fx1 - 60), s(fy1 + 62)], radius=s(26), fill=255)

    silhouette = Image.fromarray(np.maximum.reduce([np.array(cren), np.array(frame), np.array(plinth)]))

    # big outer glow + drop shadow
    glow(img, silhouette, (255, 190, 80), s(40), 0.55)
    shadow = silhouette.filter(ImageFilter.GaussianBlur(s(18)))
    sh = Image.new("L", (W, W), 0)
    sh.paste(shadow, (0, s(18)))
    paint(img, sh.point(lambda v: int(v * 0.6)), (8, 4, 20))

    # dark outline around everything
    outline = silhouette.filter(ImageFilter.MaxFilter(2 * SS * 3 + 1))
    paint(img, outline, (30, 14, 40))

    gold = gold_fill((s(fy0 - merlon_h), s(fy1 + 62)))
    paint(img, silhouette, gold)

    # merlon bevels: darker lower band & highlights
    for i in range(n):
        x = fx0 + i * (merlon_w + gap)
        m = new_mask()
        ImageDraw.Draw(m).rounded_rectangle([s(x + 10), s(fy0 - merlon_h + 10), s(x + merlon_w - 10), s(fy0 - merlon_h + 24)], radius=s(6), fill=150)
        paint(img, m, (255, 250, 220))
    # plinth band darker
    m = new_mask()
    ImageDraw.Draw(m).rounded_rectangle([s(fx0 + 60), s(fy1 + 8), s(fx1 - 60), s(fy1 + 62)], radius=s(26), fill=255)
    paint(img, m, gold_fill((s(fy1 - 40), s(fy1 + 90))))
    m = new_mask()
    ImageDraw.Draw(m).line([s(fx0 + 80), s(fy1 + 10), s(fx1 - 80), s(fy1 + 10)], fill=255, width=s(5))
    paint(img, m, (150, 90, 20))
    # rivets on plinth
    for k in range(5):
        x = fx0 + 150 + k * (span - 300) / 4
        m = new_mask()
        ImageDraw.Draw(m).ellipse([s(x - 11), s(fy1 + 25), s(x + 11), s(fy1 + 47)], fill=255)
        paint(img, m.filter(ImageFilter.MaxFilter(SS * 2 + 1)), (130, 75, 15))
        paint(img, m, (255, 236, 160))

    # inner frame bevel ring
    ix0, iy0, ix1, iy1 = fx0 + border, fy0 + border, fx1 - border, fy1 - border
    bevel = new_mask()
    ImageDraw.Draw(bevel).rounded_rectangle([s(ix0 - 10), s(iy0 - 10), s(ix1 + 10), s(iy1 + 10)], radius=s(30), fill=255)
    paint(img, bevel, (150, 90, 20))

    # window background
    win = new_mask()
    ImageDraw.Draw(win).rounded_rectangle([s(ix0), s(iy0), s(ix1), s(iy1)], radius=s(24), fill=255)
    paint(img, win, (20, 10, 40))

    # reels
    gapr = 16
    rw = (ix1 - ix0 - 4 * gapr) / 3
    reel_boxes = []
    glow_cols = [hex_rgb("#3B82F6"), hex_rgb("#F97316"), hex_rgb("#A855F7")]
    for i in range(3):
        x0 = ix0 + gapr + i * (rw + gapr)
        box = (x0, iy0 + gapr, x0 + rw, iy1 - gapr)
        reel_boxes.append(box)
        m = new_mask()
        ImageDraw.Draw(m).rounded_rectangle([s(box[0]), s(box[1]), s(box[2]), s(box[3])], radius=s(18), fill=255)
        grad = linear_gradient((W, s(box[3] - box[1])),
                               [(0, (30, 20, 70)), (0.5, (62, 48, 130)), (1, (30, 20, 70))])
        full = Image.new("RGB", (W, W))
        full.paste(grad, (0, s(box[1])))
        paint(img, m, full)
        # colored glow in the centre of each reel
        cxr, cyr = (box[0] + box[2]) / 2, (box[1] + box[3]) / 2
        gm = new_mask()
        ImageDraw.Draw(gm).ellipse([s(cxr - 70), s(cyr - 70), s(cxr + 70), s(cyr + 70)], fill=255)
        gm = gm.filter(ImageFilter.GaussianBlur(s(40)))
        gm = Image.fromarray(np.minimum(np.array(gm), np.array(m)))
        paint(img, gm.point(lambda v: min(255, int(v * 1.2))), glow_cols[i])
        # top/bottom reel shading (cylinder feel)
        shade = np.zeros((W, W), np.float32)
        h = s(box[3] - box[1])
        t = np.linspace(0, 1, h)
        prof = np.clip(np.maximum(0.28 - t, t - 0.72) / 0.28, 0, 1) * 170
        shade[s(box[1]):s(box[1]) + h, :] = prof[:, None]
        shade = Image.fromarray(np.minimum(shade, np.array(m, np.float32)).astype(np.uint8))
        paint(img, shade, (8, 4, 20))

    # symbols
    (b0, b1, b2) = reel_boxes
    c0 = ((b0[0] + b0[2]) / 2, (b0[1] + b0[3]) / 2)
    c1 = ((b1[0] + b1[2]) / 2, (b1[1] + b1[3]) / 2)
    c2 = ((b2[0] + b2[2]) / 2, (b2[1] + b2[3]) / 2)

    sword = draw_sword(c0[0] + 14, c0[1] - 30, 118, -30)
    img.paste(sword.convert("RGB"), (0, 0), sword.split()[3])
    bow = draw_bow(c1[0] - 4, c1[1], 104)
    img.paste(bow.convert("RGB"), (0, 0), bow.split()[3])
    draw_orb(img, c2[0], c2[1] - 24, 88)

    # glass reflection over the window
    refl = new_mask()
    ImageDraw.Draw(refl).polygon([(s(ix0), s(iy0)), (s(ix0 + 300), s(iy0)), (s(ix0 + 120), s(iy1)), (s(ix0), s(iy1))], fill=28)
    refl = Image.fromarray(np.minimum(np.array(refl), np.array(win)))
    paint(img, refl, (255, 255, 255))

    # sparkles
    sp = layer()
    sd = ImageDraw.Draw(sp)
    for (x, y, r) in [(150, 170, 44), (880, 150, 34), (905, 905, 40), (118, 900, 26), (520, 120, 22), (300, 935, 18), (760, 960, 16)]:
        sparkle(sd, x, y, r, (255, 240, 200, 255))
    spg = sp.split()[3].filter(ImageFilter.GaussianBlur(s(8)))
    paint(img, spg, (255, 210, 120))
    img.paste(sp.convert("RGB"), (0, 0), sp.split()[3])
    # sparkle on frame corner
    sp2 = layer()
    sparkle(ImageDraw.Draw(sp2), fx1 - 30, fy0 + 24, 30, (255, 255, 255, 255))
    img.paste(sp2.convert("RGB"), (0, 0), sp2.split()[3])

    # vignette
    yy, xx = np.mgrid[0:SIZE, 0:SIZE].astype(np.float32)
    out = img.resize((SIZE, SIZE), Image.LANCZOS)
    d = np.sqrt((xx - 512) ** 2 + (yy - 512) ** 2) / 724
    v = 1 - 0.35 * np.clip((d - 0.6) / 0.4, 0, 1) ** 1.5
    arr = np.array(out, np.float32) * v[..., None]
    return Image.fromarray(np.clip(arr, 0, 255).astype(np.uint8), "RGB")


def write_json(path, obj):
    os.makedirs(os.path.dirname(path), exist_ok=True)
    with open(path, "w", encoding="utf-8") as f:
        json.dump(obj, f, indent=2)
        f.write("\n")


def color_set(name, hexstr):
    r, g, b = hex_rgb(hexstr)
    write_json(os.path.join(XCASSETS, name + ".colorset", "Contents.json"), {
        "colors": [{
            "idiom": "universal",
            "color": {
                "color-space": "srgb",
                "components": {
                    "red": "0x%02X" % r, "green": "0x%02X" % g,
                    "blue": "0x%02X" % b, "alpha": "1.000",
                },
            },
        }],
        "info": {"author": "xcode", "version": 1},
    })


def main():
    info = {"author": "xcode", "version": 1}
    write_json(os.path.join(XCASSETS, "Contents.json"), {"info": info})
    icon_dir = os.path.join(XCASSETS, "AppIcon.appiconset")
    write_json(os.path.join(icon_dir, "Contents.json"), {
        "images": [{"filename": "AppIcon.png", "idiom": "universal",
                    "platform": "ios", "size": "1024x1024"}],
        "info": info,
    })
    color_set("AccentColor", "#F5B83D")
    color_set("LaunchBackground", "#1B1035")

    icon = render()
    assert icon.mode == "RGB" and icon.size == (SIZE, SIZE)
    path = os.path.join(icon_dir, "AppIcon.png")
    icon.save(path, "PNG", optimize=True)
    print("wrote", path)

    if len(sys.argv) > 1:
        prev = sys.argv[1]
        # preview: big icon with iOS-like rounded mask + small sizes
        canvas = Image.new("RGB", (1024 + 40 + 180, 1024), (235, 235, 240))
        mask = Image.new("L", (1024, 1024), 0)
        ImageDraw.Draw(mask).rounded_rectangle([0, 0, 1023, 1023], radius=225, fill=255)
        canvas.paste(icon, (0, 0), mask)
        y = 20
        for sz in (180, 120, 87, 58, 40):
            small = icon.resize((sz, sz), Image.LANCZOS)
            m = Image.new("L", (sz, sz), 0)
            ImageDraw.Draw(m).rounded_rectangle([0, 0, sz - 1, sz - 1], radius=int(sz * 0.22), fill=255)
            canvas.paste(small, (1044, y), m)
            y += sz + 20
        os.makedirs(os.path.dirname(prev), exist_ok=True)
        canvas.save(prev)
        print("preview", prev)


if __name__ == "__main__":
    main()
