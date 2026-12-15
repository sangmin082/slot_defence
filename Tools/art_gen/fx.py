import math, random
from common import *


def burst_pts(cx, cy, n, R, r, seed, jit=0.18, rot=0):
    rnd = random.Random(seed)
    pts = []
    for i in range(n * 2):
        a = math.radians(rot + i * 180 / n + rnd.uniform(-6, 6))
        rr = (R if i % 2 == 0 else r) * (1 + rnd.uniform(-jit, jit))
        pts.append((cx + rr * math.cos(a), cy + rr * math.sin(a)))
    return pts


def scale_pts(pts, cx, cy, k):
    return [(cx + (x - cx) * k, cy + (y - cy) * k) for x, y in pts]


def fx_portal():
    d = Doc(sw=5, prefix="po")
    d.add(f'<circle cx="64" cy="64" r="56" fill="{PURP_S}"/>')
    d.add(f'<circle cx="64" cy="64" r="44" fill="{PURP}" stroke="none"/>')
    d.add(f'<circle cx="64" cy="64" r="30" fill="#4BC2B4" stroke="none"/>')
    arms = []
    for k in range(4):
        pts = []
        for i in range(40):
            t = i / 39
            r = 52 - 44 * t
            a = k * math.pi / 2 + t * 3.4
            pts.append((64 + r * math.cos(a), 64 + r * math.sin(a)))
        arms.append("M" + " L".join(f"{f(x)} {f(y)}" for x, y in pts))
    for a in arms:
        d.add(f'<path d="{a}" fill="none" stroke="{PURP_S}" stroke-width="9"/>')
    for a in arms:
        d.add(f'<path d="{a}" fill="none" stroke="#9FEBDF" stroke-width="3.5" transform="rotate(20 64 64)"/>')
    d.add('<circle cx="64" cy="64" r="11" fill="#EAFFFB" stroke="none"/>')
    d.add(f'<circle cx="64" cy="64" r="56" fill="none"/>')
    for x, y, r in ((20, 18, 7), (110, 26, 5), (106, 108, 6)):
        d.add(f'<path d="{twinkle_d(x, y, r * 1.4)}" fill="#9FEBDF" stroke="none"/>')
    d.save("fx_portal")


def fx_hit():
    d = Doc(sw=5, prefix="hi")
    outer = burst_pts(64, 64, 9, 52, 30, 3, jit=.12, rot=-90)
    d.add(f'<path d="{poly_d(outer)}" fill="{GOLD_H}"/>')
    d.add(f'<path d="{poly_d(scale_pts(burst_pts(64, 64, 9, 52, 30, 3, jit=.12, rot=-90), 64, 64, .58))}" fill="#fff" stroke="none"/>')
    d.save("fx_hit")


def fx_smoke():
    d = Doc(sw=6, prefix="sm")
    circles = [(42, 76, 24), (64, 58, 30), (90, 74, 23), (66, 88, 24), (28, 92, 14), (100, 94, 14)]
    for x, y, r in circles:
        d.add(f'<circle cx="{x}" cy="{y}" r="{r}" fill="none" stroke-width="12"/>')
    clip = "".join(f'<circle cx="{x}" cy="{y}" r="{r}"/>' for x, y, r in circles)
    d.defs.append(f'<clipPath id="smk">{clip}</clipPath>')
    for x, y, r in circles:
        d.add(f'<circle cx="{x}" cy="{y}" r="{r}" fill="#BDB9CB" stroke="none"/>')
    d.add('<g clip-path="url(#smk)" transform="">' + "".join(
        f'<circle cx="{x - 6}" cy="{y - 7}" r="{r}" fill="#EEEDF3" stroke="none"/>' for x, y, r in circles) + '</g>')
    d.hl("M44 44 C50 36 58 33 66 34", 5, .8)
    d.save("fx_smoke")


def fx_sparkle():
    d = Doc(sw=4, prefix="sp")
    d.add(f'<path d="{twinkle_d(60, 64, 52, .16)}" fill="{GOLD}"/>')
    d.add(f'<path d="{twinkle_d(60, 64, 30, .16)}" fill="#FFF6D6" stroke="none"/>')
    d.add(f'<path d="{twinkle_d(102, 24, 14, .2)}" fill="{GOLD_H}"/>')
    d.add(f'<circle cx="100" cy="98" r="5" fill="#fff"/>')
    d.save("fx_sparkle")


def fx_star():
    d = Doc(sw=5, prefix="st")
    d.add(f'<path d="{star_d(64, 67, 54, 24)}" fill="{GOLD}"/>')
    d.add(f'<path d="{star_d(64, 67, 30, 13.5)}" fill="{GOLD_H}" stroke="none"/>')
    d.save("fx_star")


def fx_explosion():
    d = Doc(sw=6, prefix="ex")
    outer = burst_pts(64, 64, 11, 52, 36, 11, jit=.12, rot=-90)
    d.add(f'<path d="{poly_d(outer)}" fill="{RED}"/>')
    d.add(f'<path d="{poly_d(scale_pts(burst_pts(64, 64, 11, 52, 36, 12, jit=.12, rot=-74), 64, 64, .76))}" fill="{ORANGE}" stroke="none"/>')
    d.add(f'<path d="{poly_d(scale_pts(burst_pts(64, 64, 9, 52, 38, 13, jit=.12, rot=-60), 64, 64, .5))}" fill="{GOLD_H}" stroke="none"/>')
    d.add('<circle cx="58" cy="60" r="12" fill="#FFF8E4" stroke="none"/>')
    for x, y, r in ((14, 22, 6), (112, 30, 5), (110, 110, 7), (18, 108, 5)):
        d.add(f'<circle cx="{x}" cy="{y}" r="{r}" fill="{ORANGE}" stroke-width="4"/>')
    d.save("fx_explosion")


def build():
    for fn in (fx_portal, fx_hit, fx_smoke, fx_sparkle, fx_star, fx_explosion):
        fn()


if __name__ == "__main__":
    build()
