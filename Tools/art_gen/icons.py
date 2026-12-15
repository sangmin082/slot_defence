import math, random
from common import *

ICONS = {}


def icon(fn):
    ICONS[fn.__name__] = fn
    return fn


def thick(d, inner, w_in, w_out=None, cap="round", shade=None, extra=""):
    """A colored stroke with an ink rim (w_out = w_in + 14)."""
    w_out = w_out or w_in + 14
    s = [f'<path d="{d}" fill="none" stroke-width="{w_out}" stroke-linecap="{cap}"{extra}/>']
    if shade:
        s.append(f'<path d="{d}" fill="none" stroke="{shade}" stroke-width="{w_in}" stroke-linecap="{cap}"{extra}/>')
        s.append(f'<path d="{d}" fill="none" stroke="{inner}" stroke-width="{w_in}" stroke-linecap="{cap}" transform="translate(-3 -3)"{extra}/>')
    else:
        s.append(f'<path d="{d}" fill="none" stroke="{inner}" stroke-width="{w_in}" stroke-linecap="{cap}"{extra}/>')
    return s


@icon
def ic_gem(d):
    G = "M26 50 L44 24 H84 L102 50 L64 108 Z"
    d.add(f'<path d="{G}" fill="{BLUE}" stroke="none"/>')
    d.add(f'<path d="M44 24 L54 50 H26 Z" fill="#8CC8F2" stroke="none"/>',
          f'<path d="M84 24 L102 50 H74 Z" fill="{BLUE_S}" stroke="none"/>',
          f'<path d="M54 50 H74 L64 108 Z" fill="#62AAE2" stroke="none"/>',
          f'<path d="M74 50 H102 L64 108 Z" fill="{BLUE_S}" stroke="none"/>')
    d.add('<path d="M26 50 H102 M44 24 L54 50 L64 108 L74 50 L84 24" fill="none" stroke-width="3.5"/>')
    d.add(f'<path d="{G}" fill="none"/>')
    d.hl("M36 46 L44 34", 5, .8)
    d.add(f'<path d="{twinkle_d(104, 22, 12)}" fill="#fff" stroke-width="3"/>')


@icon
def ic_star(d):
    S = star_d(64, 68, 56, 25)
    d.shaded(f'path d="{S}"', GOLD, GOLD_S)
    d.hl("M44 52 L56 50", 6, .7)


@icon
def ic_star_empty(d):
    S = star_d(64, 68, 56, 25)
    d.shaded(f'path d="{S}"', "#3A3046", "#241A29", dx=8, dy=8)
    d.add(f'<path d="{star_d(64, 68, 44, 19.5)}" fill="none" stroke="#54486A" stroke-width="3"/>')


@icon
def ic_lock(d):
    d.add(*thick("M42 60 V44 C42 30 52 22 64 22 C76 22 86 30 86 44 V60", STEEL, 9, shade=STEEL_S))
    d.shaded('rect x="24" y="56" width="80" height="58" rx="13"', GOLD, GOLD_S)
    d.add(f'<path d="M64 74 m-8 0 a8 8 0 1 1 16 0 c0 4 -2 6 -4 8 l2 12 h-12 l2 -12 c-2 -2 -4 -4 -4 -8 Z" fill="{K}" stroke="none"/>')
    d.hl("M34 70 V80", 6, .7)


def split_half(p0, p1, p2, p3):
    m = lambda a, b: ((a[0] + b[0]) / 2, (a[1] + b[1]) / 2)
    a, b, c = m(p0, p1), m(p1, p2), m(p2, p3)
    ab, bc = m(a, b), m(b, c)
    mid = m(ab, bc)
    return (p0, a, ab, mid), (mid, bc, c, p3)


def cd(seg, move=True):
    s = f"M{f(seg[0][0])} {f(seg[0][1])} " if move else ""
    return s + "C" + " ".join(f"{f(x)} {f(y)}" for x, y in seg[1:])


@icon
def ic_endless(d):
    c = (64, 64)
    s1 = ((64, 64), (50, 36), (12, 30), (12, 64))
    s2 = ((12, 64), (12, 98), (50, 92), (64, 64))
    s3 = ((64, 64), (78, 36), (116, 30), (116, 64))
    s4 = ((116, 64), (116, 98), (78, 92), (64, 64))
    loop = cd(s1) + " " + cd(s2, False) + " " + cd(s3, False) + " " + cd(s4, False) + " Z"
    d.add(f'<path d="{loop}" fill="none" stroke-width="27"/>')
    d.add(f'<path d="{loop}" fill="none" stroke="{TEAL}" stroke-width="13"/>')
    d.add(f'<path d="M82 82 C96 86 108 80 110 70" fill="none" stroke="{TEAL_S}" stroke-width="6"/>')
    d.add(f'<path d="M18 74 C22 84 34 86 44 82" fill="none" stroke="{TEAL_S}" stroke-width="6"/>')
    over = cd(split_half(*s2)[1]) + " " + cd(split_half(*s3)[0], False)
    d.add(f'<path d="{over}" fill="none" stroke-width="27" stroke-linecap="butt"/>')
    d.add(f'<path d="{over}" fill="none" stroke="{TEAL}" stroke-width="13" stroke-linecap="butt"/>')
    d.hl("M20 54 C24 44 34 42 42 46", 4.5, .75)
    d.hl("M74 56 C80 48 88 44 96 44", 4.5, .75)


@icon
def ic_daily(d):
    d.shaded('rect x="18" y="26" width="92" height="88" rx="13"', PARCH, PARCH_S)
    d.add(f'<path d="M18 52 V39 C18 32 24 26 31 26 H97 C104 26 110 32 110 39 V52 Z" fill="{RED}"/>')
    d.add(f'<path d="M96 27 C104 28 110 32 110 40 V52 H98 Z" fill="{RED_S}" stroke="none"/>')
    d.add(f'<path d="M18 52 V39 C18 32 24 26 31 26 H97 C104 26 110 32 110 39 V52 Z" fill="none"/>')
    for x in (42, 86):
        d.add(f'<rect x="{x - 6}" y="14" width="12" height="24" rx="6" fill="{STEEL}"/>')
    d.add(*thick("M42 80 L57 95 L88 64", GREEN, 11, shade=GREEN_S))


@icon
def ic_upgrade(d):
    anvil = ("M12 70 C26 74 34 72 40 70 H108 V78 C108 86 100 90 92 90 H84 L88 102 H98 V114 H30 V102 H40 "
             "L44 90 C28 90 16 82 12 70 Z")
    d.shaded(f'path d="{anvil}"', "#8E9BA8", "#66717E")
    d.hl("M48 76 H96", 4, .5)
    arrow = "M64 8 L96 40 H78 V66 H50 V40 H32 Z"
    d.shaded(f'path d="{arrow}"', GREEN, GREEN_S)
    d.hl("M44 38 L62 18", 5, .7)


@icon
def ic_missions(d):
    d.shaded('rect x="28" y="22" width="72" height="84" rx="4"', PARCH, PARCH_S)
    for y in (14, 98):
        d.shaded(f'rect x="18" y="{y}" width="92" height="16" rx="8"', PARCH_S, "#B9A06F", dx=-5, dy=-5)
    d.add('<path d="M42 44 H86 M42 58 H72" fill="none" stroke-width="4.5"/>')
    d.add(*thick("M46 80 L58 91 L84 66", GREEN, 9, shade=GREEN_S))


@icon
def ic_shop(d):
    d.shaded('rect x="16" y="58" width="96" height="52" rx="8"', WOOD, WOOD_S)
    lid = "M16 62 V48 C16 30 34 22 64 22 C94 22 112 30 112 48 V62 Z"
    d.shaded(f'path d="{lid}"', WOOD, WOOD_S)
    d.add('<path d="M24 76 H104 M24 92 H104" stroke="#7E4A25" stroke-width="3" fill="none"/>')
    for x in (30, 88):
        d.add(f'<path d="M{x} 24.5 V110" stroke-width="16" fill="none" stroke-linecap="butt"/>',
              f'<path d="M{x} 28 V106.5" stroke="{GOLD}" stroke-width="6" fill="none" stroke-linecap="butt"/>')
    d.shaded('rect x="52" y="50" width="24" height="28" rx="5"', GOLD, GOLD_S, dx=-5, dy=-5, sw=5)
    d.add(f'<path d="M64 58 a4 4 0 1 1 0 8 l2 6 h-4 l2 -6 a4 4 0 0 1 0 -8 Z" fill="{K}" stroke="none"/>')
    d.hl("M26 50 C26 40 34 34 46 32", 5, .6)


@icon
def ic_ranking(d):
    d.add(*thick("M36 34 H24 C18 34 16 38 16 44 C16 56 28 62 40 62", GOLD, 6, 20))
    d.add(*thick("M92 34 H104 C110 34 112 38 112 44 C112 56 100 62 88 62", GOLD, 6, 20))
    d.shaded('rect x="54" y="74" width="20" height="20"', GOLD, GOLD_S, dx=-5)
    cup = "M32 18 H96 V44 C96 66 82 80 64 80 C46 80 32 66 32 44 Z"
    d.shaded(f'path d="{cup}"', GOLD, GOLD_S)
    d.shaded('rect x="34" y="94" width="60" height="20" rx="5"', WOOD, WOOD_S, dx=-6, dy=-6)
    d.add(f'<path d="{star_d(64, 47, 14, 6.5)}" fill="{GOLD_H}" stroke-width="3.5"/>')
    d.hl("M42 28 V46", 6, .7)


def gear_d(cx, cy, n, R, r):
    pts = []
    step = 360 / n
    for i in range(n):
        a = i * step
        for ang, rad in ((a - step / 2, r), (a - step * .27, r), (a - step * .17, R), (a + step * .17, R),
                         (a + step * .27, r)):
            t = math.radians(ang)
            pts.append((cx + rad * math.cos(t), cy + rad * math.sin(t)))
    return poly_d(pts)


@icon
def ic_settings(d):
    g = gear_d(64, 64, 8, 56, 42) + " M64 46 a18 18 0 1 0 0.01 0 Z"
    d.shaded(f'path d="{g}"', STEEL, STEEL_S, extra=' fill-rule="evenodd" clip-rule="evenodd"')
    d.add('<circle cx="64" cy="64" r="18" fill="none" stroke-width="3.5" stroke="#8E9BA8"/>')
    d.hl("M34 52 C38 42 44 36 52 33", 6, .7)


@icon
def ic_pause(d):
    for x in (26, 74):
        d.shaded(f'rect x="{x}" y="20" width="28" height="88" rx="10"', PARCH, PARCH_S, dx=-8, dy=-8)
        d.hl(f"M{x + 9} 32 V48", 5, .8)


@icon
def ic_play(d):
    tri = "M36 18 C36 12 42 10 46 12 L106 56 C112 60 112 68 106 72 L46 116 C42 118 36 116 36 110 Z"
    d.shaded(f'path d="{tri}"', GREEN, GREEN_S)
    d.hl("M46 30 V58", 6, .7)


@icon
def ic_back(d):
    arr = "M18 64 L60 24 V46 H104 C108 46 110 48 110 52 V76 C110 80 108 82 104 82 H60 V104 Z"
    d.shaded(f'path d="{arr}"', PARCH, PARCH_S)
    d.hl("M32 60 L52 42", 6, .8)


@icon
def ic_crown(d):
    crown = "M14 42 L38 66 L64 28 L90 66 L114 42 L104 102 H24 Z"
    d.shaded(f'path d="{crown}"', GOLD, GOLD_S)
    d.shaded('rect x="22" y="86" width="84" height="20" rx="5"', GOLD, GOLD_S, dx=-6, dy=-6)
    for cx, col in ((44, RED), (64, BLUE), (84, RED)):
        d.add(f'<circle cx="{cx}" cy="96" r="5" fill="{col}" stroke-width="3.5"/>')
    for cx, cy in ((14, 40), (64, 24), (114, 40)):
        d.add(f'<circle cx="{cx}" cy="{cy}" r="7" fill="{GOLD_H}" stroke-width="5"/>')
    d.hl("M32 72 L36 80", 5, .7)


@icon
def ic_skull(d):
    sk = ("M20 60 C20 32 40 16 64 16 C88 16 108 32 108 60 C108 76 100 84 90 88 V102 C90 108 86 112 80 112 "
          "H48 C42 112 38 108 38 102 V88 C28 84 20 76 20 60 Z")
    d.shaded(f'path d="{sk}"', PARCH, PARCH_S)
    for cx in (45, 83):
        d.add(f'<ellipse cx="{cx}" cy="62" rx="13" ry="14" fill="{K}" stroke="none"/>')
        d.add(f'<circle cx="{cx - 4}" cy="57" r="4" fill="#fff" stroke="none"/>')
    d.add(f'<path d="M64 76 L58 86 H70 Z" fill="{K}" stroke-width="3"/>')
    d.add('<path d="M54 100 V112 M64 100 V112 M74 100 V112 M44 98 H84" fill="none" stroke-width="3.5"/>')
    d.hl("M32 44 C36 34 44 28 52 26", 6, .7)


def tv(d, screen="#1F5C63"):
    d.add('<path d="M48 10 L64 26 L80 10" fill="none" stroke-width="7"/>')
    d.shaded('rect x="12" y="24" width="104" height="80" rx="16"', PURP, PURP_S)
    d.add(f'<rect x="24" y="36" width="80" height="56" rx="10" fill="{screen}" stroke-width="5"/>')
    d.add('<path d="M34 112 H50 M78 112 H94" stroke-width="8" fill="none"/>')
    d.hl("M32 44 L40 40", 5, .5)


@icon
def ic_ad(d):
    tv(d)
    d.add(f'<path d="M54 50 L80 64 L54 78 Z" fill="{GOLD_H}" stroke-width="5"/>')


@icon
def ic_noads(d):
    tv(d)
    d.add(f'<path d="M54 50 L80 64 L54 78 Z" fill="{GOLD_H}" stroke-width="5" opacity=".9"/>')
    d.add(*thick("M20 108 L108 20", RED, 12, shade=RED_S))


@icon
def ic_check(d):
    d.add(*thick("M22 66 L52 94 L106 36", GREEN, 18, 34, shade=GREEN_S))
    d.hl("M28 66 L42 79", 5, .6)


@icon
def ic_warning(d):
    tri = "M56 18 C60 12 68 12 72 18 L114 96 C117 103 113 110 106 110 H22 C15 110 11 103 14 96 Z"
    d.shaded(f'path d="{tri}"', ORANGE, ORANGE_S)
    d.add(f'<path d="M58 46 C58 42 70 42 70 46 L68 80 C68 84 60 84 60 80 Z" fill="{K}" stroke="none"/>')
    d.add(f'<circle cx="64" cy="94" r="7" fill="{K}" stroke="none"/>')
    d.hl("M50 32 L38 54", 5, .6)


@icon
def ic_info(d):
    d.shaded('circle cx="64" cy="64" r="50"', BLUE, BLUE_S)
    d.add(f'<circle cx="64" cy="38" r="9" fill="#fff" stroke="none"/>')
    d.add(f'<path d="M52 56 H70 V92 H78 V100 H50 V92 H58 V64 H52 Z" fill="#fff" stroke="none"/>')
    d.hl("M30 52 C32 38 42 26 56 22", 6, .6)


@icon
def ic_hint(d):
    for x1, y1, x2, y2 in ((16, 26, 24, 32), (112, 26, 104, 32), (10, 58, 18, 58), (118, 58, 110, 58)):
        d.add(f'<path d="M{x1} {y1} L{x2} {y2}" stroke="{GOLD}" stroke-width="6"/>')
    bulb = "M64 10 C40 10 26 28 26 50 C26 66 36 74 44 86 V94 H84 V86 C92 74 102 66 102 50 C102 28 88 10 64 10 Z"
    d.shaded(f'path d="{bulb}"', GOLD_H, GOLD)
    d.add(f'<path d="M54 76 V64 C54 54 74 54 74 64 V76" fill="none" stroke="{GOLD_S}" stroke-width="4.5"/>')
    d.shaded('rect x="42" y="92" width="44" height="20" rx="5"', STEEL, STEEL_S, dx=-6, dy=-6)
    d.add('<path d="M44 102 H84" stroke-width="3.5"/>')
    d.add(f'<rect x="54" y="112" width="20" height="6" rx="3" fill="{K}"/>')
    d.hl("M40 46 C40 34 48 26 58 24", 6, .8)


@icon
def ic_hand(d):
    W, WS = "#FFFFFF", "#CBD0E0"
    d.shaded('rect x="32" y="26" width="66" height="54" rx="18"', W, WS)
    for cx, cy in ((98, 70), (88, 80)):
        d.shaded(f'circle cx="{cx}" cy="{cy}" r="10"', W, WS, dx=-4, dy=-4)
    d.shaded('ellipse cx="40" cy="72" rx="9" ry="16" transform="rotate(18 40 72)"', W, WS, dx=-4, dy=-4)
    d.shaded('rect x="50" y="50" width="28" height="70" rx="14"', W, WS, dx=-6, dy=-3)
    d.add('<path d="M56 74 H72" fill="none" stroke-width="3.5"/>')
    d.shaded('rect x="32" y="8" width="66" height="22" rx="6"', BLUE, BLUE_S, dx=-6, dy=-6)


@icon
def ic_enemy(d):
    for h in ("M36 44 L26 12 L54 32 Z", "M92 44 L102 12 L74 32 Z"):
        d.add(f'<path d="{h}" fill="{PARCH}"/>')
    H = "M22 68 C22 42 40 28 64 28 C88 28 106 42 106 68 C106 94 88 110 64 110 C40 110 22 94 22 68 Z"
    d.shaded(f'path d="{H}"', RED, RED_S)
    d.add('<path d="M36 56 L56 64 M92 56 L72 64" stroke-width="7" fill="none"/>')
    for cx in (50, 78):
        d.add(f'<ellipse cx="{cx}" cy="74" rx="7.5" ry="8" fill="{GOLD_H}" stroke-width="4"/>',
              f'<circle cx="{cx + (1 if cx < 64 else -1)}" cy="75" r="3.4" fill="{K}" stroke="none"/>')
    d.add('<path d="M50 92 Q64 100 78 92" fill="none" stroke-width="5"/>')
    d.hl("M34 52 C38 44 44 38 52 36", 6, .6)


@icon
def ic_timer(d):
    glass = "M34 24 H94 C94 50 72 56 72 64 C72 72 94 78 94 104 H34 C34 78 56 72 56 64 C56 56 34 50 34 24 Z"
    d.add(f'<path d="{glass}" fill="#DDEFF4" stroke="none"/>')
    d.add(f'<path d="M40 34 H88 C86 46 72 52 66 58 H62 C56 52 42 46 40 34 Z" fill="{GOLD}" stroke="none"/>')
    d.add(f'<path d="M38 102 C42 88 54 82 64 82 C74 82 86 88 90 102 Z" fill="{GOLD}" stroke="none"/>')
    d.add(f'<path d="M64 60 V92" stroke="{GOLD}" stroke-width="4"/>')
    d.add(f'<path d="M78 82 C84 86 88 94 90 102 H80 Z" fill="{GOLD_S}" stroke="none"/>')
    d.add(f'<path d="{glass}" fill="none"/>')
    d.hl("M42 30 C44 40 50 46 54 50", 4, .9)
    for y in (12, 102):
        d.shaded(f'rect x="22" y="{y}" width="84" height="14" rx="6"', WOOD, WOOD_S, dx=-5, dy=-5)


@icon
def ic_sound(d):
    sp = "M16 50 C16 46 18 44 22 44 H38 L62 22 C66 18 70 20 70 26 V102 C70 108 66 110 62 106 L38 84 H22 C18 84 16 82 16 78 Z"
    d.shaded(f'path d="{sp}"', BLUE, BLUE_S)
    d.add(*thick("M84 48 Q92 64 84 80", GOLD, 7, 21))
    d.add(*thick("M98 34 Q114 64 98 94", GOLD, 7, 21))
    d.hl("M26 52 H34", 5, .7)


@icon
def ic_music(d):
    body = "M52 96 V24 C52 20 54 18 58 17 L106 8 C110 7 112 9 112 13 V84 H104 V30 L60 40 V96 Z"
    d.shaded(f'path d="{body}"', PURP, PURP_S, dx=-5, dy=-5)
    for cx, cy in ((40, 96), (92, 86)):
        d.shaded(f'ellipse cx="{cx}" cy="{cy}" rx="18" ry="13" transform="rotate(-20 {cx} {cy})"', PURP, PURP_S, dx=-6, dy=-6)
    d.hl("M30 92 C32 88 36 86 40 86", 4, .7)
    d.hl("M82 82 C84 78 88 76 92 76", 4, .7)


@icon
def ic_vibrate(d):
    d.shaded('rect x="38" y="10" width="52" height="108" rx="12"', BLUE, BLUE_S, dx=-7, dy=-7)
    d.add('<rect x="46" y="22" width="36" height="72" rx="4" fill="#DDEFF4" stroke-width="4"/>')
    d.add(f'<circle cx="64" cy="105" r="4.5" fill="{K}" stroke="none"/>')
    d.add(*thick("M26 40 L16 52 L26 64 L16 76 L26 88", GOLD, 5, 17))
    d.add(*thick("M102 40 L112 52 L102 64 L112 76 L102 88", GOLD, 5, 17))
    d.hl("M52 30 L60 30", 4, .9)


@icon
def ic_restore(d):
    cx, cy, r = 64, 66, 38
    a0, a1 = math.radians(70), math.radians(70 + 245)
    p0 = (cx + r * math.cos(a0), cy + r * math.sin(a0))
    p1 = (cx + r * math.cos(a1), cy + r * math.sin(a1))
    arc = f"M{f(p0[0])} {f(p0[1])} A{r} {r} 0 1 1 {f(p1[0])} {f(p1[1])}"
    d.add(f'<path d="{arc}" fill="none" stroke-width="27"/>')
    d.add(f'<path d="{arc}" fill="none" stroke="{BLUE_S}" stroke-width="13"/>')
    d.add(f'<path d="{arc}" fill="none" stroke="{BLUE}" stroke-width="13" transform="translate(-2.5 -2.5)"/>')
    tx, ty = -math.sin(a1), math.cos(a1)
    nx, ny = math.cos(a1), math.sin(a1)
    tip = (p1[0] + tx * 24, p1[1] + ty * 24)
    b1 = (p1[0] + nx * 22 - tx * 3, p1[1] + ny * 22 - ty * 3)
    b2 = (p1[0] - nx * 22 - tx * 3, p1[1] - ny * 22 - ty * 3)
    d.shaded(f'path d="{poly_d([tip, b1, b2])}"', BLUE, BLUE_S, dx=-5, dy=-5)


@icon
def ic_close(d):
    d.add(*thick("M30 30 L98 98 M98 30 L30 98", RED, 18, 34, shade=RED_S))


@icon
def ic_map(d):
    L = [(12, 30), (46, 18), (46, 98), (12, 110)]
    M = [(46, 18), (82, 30), (82, 110), (46, 98)]
    R = [(82, 30), (116, 18), (116, 98), (82, 110)]
    d.add(f'<path d="{poly_d(L)}" fill="{PARCH}"/>', f'<path d="{poly_d(M)}" fill="{PARCH_S}"/>',
          f'<path d="{poly_d(R)}" fill="{PARCH}"/>')
    d.add(f'<path d="M20 70 C24 56 36 60 38 50 M58 40 C66 46 74 42 76 50" fill="none" stroke="{GREEN}" stroke-width="5" opacity=".9"/>')
    d.add(f'<path d="M24 94 C38 78 52 96 64 76 C74 60 86 72 94 56" fill="none" stroke="{RED}" stroke-width="5" stroke-dasharray="7 8"/>')
    d.add(*thick("M94 38 L106 50 M106 38 L94 50", RED, 5, 13))
    for P in (L, M, R):
        d.add(f'<path d="{poly_d(P)}" fill="none"/>')


@icon
def ic_fire(d):
    outer = ("M64 118 C36 118 20 100 20 78 C20 56 36 46 40 24 C52 34 56 44 56 52 C62 40 68 26 62 8 "
             "C84 20 104 44 108 72 C110 100 92 118 64 118 Z")
    d.shaded(f'path d="{outer}"', ORANGE, RED)
    inner = ("M64 110 C50 110 42 100 42 90 C42 78 50 72 54 62 C58 70 62 74 64 76 C68 68 72 62 72 54 "
             "C82 64 88 76 86 90 C84 102 76 110 64 110 Z")
    d.add(f'<path d="{inner}" fill="{GOLD_H}" stroke="none"/>')
    d.hl("M34 70 C34 60 40 54 44 48", 5, .6)


def sword(d, rot):
    g = []
    g.append(f'<g transform="rotate({rot} 64 64)">')
    g.append(f'<path d="M55 24 L64 6 L73 24 V80 H55 Z" fill="{STEEL}"/>')
    g.append(f'<path d="M64 14 L73 24 V80 H64 Z" fill="{STEEL_S}" stroke="none"/>')
    g.append(f'<path d="M55 24 L64 6 L73 24 V80 H55 Z" fill="none"/>')
    g.append(f'<rect x="40" y="78" width="48" height="12" rx="6" fill="{GOLD}"/>')
    g.append(f'<rect x="57" y="90" width="14" height="18" rx="3" fill="{WOOD}"/>')
    g.append(f'<circle cx="64" cy="112" r="7" fill="{GOLD}"/>')
    g.append('</g>')
    d.add(*g)


@icon
def ic_sword_cross(d):
    sword(d, -45)
    sword(d, 45)


@icon
def ic_blessing(d):
    # 양쪽 날개 + 가운데 빛나는 별 + 머리 위 고리
    for side in (1, -1):
        wing = ("M58 70 C40 46 18 44 6 52 C14 58 18 62 18 66 C10 68 6 74 6 80 C16 78 22 80 26 84 "
                "C22 90 22 96 24 100 C38 92 50 84 58 76 Z")
        tr = '' if side == 1 else ' transform="translate(128 0) scale(-1 1)"'
        d.add(f'<g{tr}><path d="{wing}" fill="#fff"/>'
              f'<path d="M22 70 C32 70 42 72 50 76 M28 88 C36 84 44 80 52 78" fill="none" stroke="{STEEL_S}" stroke-width="3"/></g>')
    d.add(f'<ellipse cx="64" cy="18" rx="22" ry="7" fill="none" stroke="{GOLD}" stroke-width="7"/>')
    d.add(f'<ellipse cx="64" cy="18" rx="22" ry="7" fill="none" stroke="{GOLD_H}" stroke-width="2.5"/>')
    star = "M64 30 L75 56 L103 58 L81 76 L88 104 L64 88 L40 104 L47 76 L25 58 L53 56 Z"
    d.shaded(f'path d="{star}"', GOLD_H, GOLD)
    d.hl("M52 62 L58 50", 5, .7)


def build():
    for name, fn in ICONS.items():
        d = Doc(prefix=name.split("_", 1)[1][:4])
        fn(d)
        d.save(name)
    return list(ICONS)


if __name__ == "__main__":
    print(build())
