#!/usr/bin/env python3
"""Emit hand-designed SVGs for units / symbols / upgrades / projectiles."""
import math, pathlib, sys

OUT = pathlib.Path(__file__).resolve().parents[2] / "Art" / "svg"
INK = "#2A1D2E"
SKIN, SKIN_S = "#F2C19B", "#D99A78"
STEEL, STEEL_S, STEEL_H = "#C9D3DB", "#8E9BA8", "#F4F7FA"
GOLD, GOLD_S, GOLD_H = "#F2B53B", "#C7821F", "#FFE08A"
RED, RED_S = "#E0483E", "#A8302C"
BLUE, BLUE_S = "#3E8ED0", "#2B5F99"
PURP, PURP_S = "#8A5CD6", "#5E3AA0"
GREEN, GREEN_S = "#7BBE4A", "#4F8A2E"
WOOD, WOOD_S = "#B5733F", "#7E4A25"
PARCH, PARCH_S = "#F4E6C8", "#D9C39A"
TEAL, TEAL_S = "#2FA39A", "#1F7069"
ORANGE, ORANGE_S = "#F08A3C", "#C4612A"
DPURP, DPURP_S = "#5A3891", "#3B2363"
LILAC = "#D9C6F5"

HEAD = '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 128 128">\n'
G_OPEN = f'<g stroke="{INK}" stroke-width="{{w}}" stroke-linejoin="round" stroke-linecap="round">\n'


def doc(body, w=5):
    return HEAD + G_OPEN.format(w=w) + body + "</g>\n</svg>\n"


def part(d, fill, shadow=None, shadow_fill=None, sw=None):
    """base fill + outline, shadow face (no outline), outline again on top."""
    s = f' stroke-width="{sw}"' if sw else ""
    if not shadow:
        return f'<path d="{d}" fill="{fill}"{s}/>\n'
    return (f'<path d="{d}" fill="{fill}"{s}/>\n'
            f'<path d="{shadow}" fill="{shadow_fill}" stroke="none"/>\n'
            f'<path d="{d}" fill="none"{s}/>\n')


def eyes(lx, rx, y, rx_=4, ry=5.5):
    return (f'<ellipse cx="{lx}" cy="{y}" rx="{rx_}" ry="{ry}" fill="{INK}" stroke="none"/>\n'
            f'<ellipse cx="{rx}" cy="{y}" rx="{rx_}" ry="{ry}" fill="{INK}" stroke="none"/>\n'
            f'<circle cx="{lx + 1.5}" cy="{y - 2}" r="1.6" fill="#fff" stroke="none"/>\n'
            f'<circle cx="{rx + 1.5}" cy="{y - 2}" r="1.6" fill="#fff" stroke="none"/>\n')


def mouth(cx, y, w=6, color=INK):
    return f'<path d="M{cx - w} {y} Q{cx} {y + 4} {cx + w} {y}" stroke="{color}" stroke-width="3" fill="none"/>\n'


def blush(lx, rx, y):
    return (f'<ellipse cx="{lx}" cy="{y}" rx="4" ry="2.5" fill="{RED}" opacity=".35" stroke="none"/>\n'
            f'<ellipse cx="{rx}" cy="{y}" rx="4" ry="2.5" fill="{RED}" opacity=".35" stroke="none"/>\n')


def shine(d, w=5):
    return f'<path d="{d}" stroke="#fff" stroke-width="{w}" fill="none" opacity=".55"/>\n'


def thick_line(d, color, w_in, w_out=None):
    """stroke-only shape with an ink outline."""
    w_out = w_out or w_in + 5
    return (f'<path d="{d}" stroke="{INK}" stroke-width="{w_out}" fill="none"/>\n'
            f'<path d="{d}" stroke="{color}" stroke-width="{w_in}" fill="none"/>\n')


def star_pts(cx, cy, ro, ri, n=5, rot=-90):
    pts = []
    for i in range(n * 2):
        r = ro if i % 2 == 0 else ri
        a = math.radians(rot + i * 180 / n)
        pts.append((cx + r * math.cos(a), cy + r * math.sin(a)))
    return pts


def poly(pts):
    return "M" + " L".join(f"{x:.1f} {y:.1f}" for x, y in pts) + " Z"


def sparkle(cx, cy, r, fill=GOLD_H, sw=3):
    """4-point twinkle."""
    k = r * 0.28
    d = (f"M{cx} {cy - r} Q{cx + k} {cy - k} {cx + r} {cy} Q{cx + k} {cy + k} {cx} {cy + r} "
         f"Q{cx - k} {cy + k} {cx - r} {cy} Q{cx - k} {cy - k} {cx} {cy - r} Z")
    return f'<path d="{d}" fill="{fill}" stroke-width="{sw}"/>\n'


def spark_burst(cx, cy, r):
    """fuse spark: red outer, gold inner, pale core."""
    return (f'<path d="{poly(star_pts(cx, cy, r, r * .5, 8, -90))}" fill="{RED}" stroke-width="3"/>\n'
            f'<path d="{poly(star_pts(cx, cy, r * .6, r * .32, 8, -67.5))}" fill="{GOLD}" stroke="none"/>\n'
            f'<circle cx="{cx}" cy="{cy}" r="{r * .22:.1f}" fill="{GOLD_H}" stroke="none"/>\n')


ART = {}

# ---------------------------------------------------------------- sword knight
ART["unit_sword"] = doc(
    '<g transform="translate(-6 2)">\n'
    # body
    + part("M30 120 C30 96 42 86 64 86 C86 86 98 96 98 120 Z", BLUE,
           "M78 88 C92 92 98 104 98 120 L80 120 Z", BLUE_S)
    + '<path d="M64 88 L64 120" stroke-width="3"/>\n'
    # left mitt
    + f'<circle cx="34" cy="108" r="7" fill="{STEEL}"/>\n'
    # helmet
    + part("M28 58 C28 32 44 18 64 18 C84 18 100 32 100 58 L100 70 C100 82 90 92 64 92 C38 92 28 82 28 70 Z", STEEL,
           "M86 26 C96 34 100 46 100 58 L100 70 C100 80 94 88 80 91 C90 80 92 60 86 26 Z", STEEL_S)
    + part("M40 56 C40 50 46 48 64 48 C82 48 88 50 88 56 L88 70 C88 78 80 82 64 82 C48 82 40 78 40 70 Z", SKIN,
           "M76 49 C84 50 88 52 88 56 L88 70 C88 76 84 80 76 81 C80 72 80 58 76 49 Z", SKIN_S, sw=4)
    + '<path d="M64 18 L64 46" stroke-width="3"/>\n'
    + f'<path d="M61 20 C55 8 68 2 80 9 C73 11 69 15 67 20 Z" fill="{RED}"/>\n'
    + eyes(54, 74, 64) + mouth(64, 74) + blush(46, 82, 72)
    + shine("M40 34 C44 28 50 24 56 23")
    + '</g>\n'
    # sword in front, raised to the right
    + '<g transform="rotate(14 92 100)">\n'
    + part("M86 86 L86 26 L92 13 L98 26 L98 86 Z", STEEL, "M92 20 L98 27 L98 86 L92 86 Z", STEEL_S)
    + f'<path d="M89 30 L89 80" stroke="#fff" stroke-width="3" opacity=".6" fill="none"/>\n'
    + f'<rect x="76" y="84" width="32" height="9" rx="4" fill="{GOLD}"/>\n'
    + f'<rect x="87" y="93" width="10" height="16" rx="3" fill="{WOOD}"/>\n'
    + f'<circle cx="92" cy="113" r="5" fill="{GOLD}"/>\n'
    + f'<rect x="83" y="94" width="18" height="13" rx="6" fill="{STEEL}"/>\n'
    + '<path d="M89 95 L89 106 M95 95 L95 106" stroke-width="2.5"/>\n'
    + '</g>\n'
)

# ---------------------------------------------------------------- archer
ART["unit_archer"] = doc(
    # quiver behind
    '<g transform="rotate(20 96 60)">\n'
    + f'<path d="M94 32 L92 16 M100 32 L100 14 M106 32 L108 17" stroke-width="3"/>\n'
    + f'<path d="M92 16 L87 10 L92 6 L95 11 Z M100 14 L96 7 L100 3 L104 7 Z M108 17 L106 10 L111 7 L113 13 Z" fill="{RED}" stroke-width="3"/>\n'
    + part("M88 30 L112 30 L110 86 L90 86 Z", WOOD, "M102 30 L112 30 L110 86 L102 86 Z", WOOD_S)
    + f'<path d="M89 40 L111 40" stroke-width="3"/>\n'
    + '</g>\n'
    # body (cloak)
    + part("M36 122 C36 100 48 90 68 90 C88 90 100 100 100 122 Z", GREEN,
           "M82 92 C94 96 100 106 100 122 L84 122 Z", GREEN_S)
    + f'<path d="M50 94 L94 122" stroke="{WOOD}" stroke-width="6"/>\n'
    # hood
    + part("M30 62 C30 36 46 20 68 20 C80 20 90 24 98 32 L114 26 L105 46 C106 52 106 58 106 62 L106 72 "
           "C106 86 92 96 68 96 C44 96 30 86 30 72 Z", GREEN,
           "M92 30 C102 40 106 52 106 62 L106 72 C106 84 96 92 84 95 C94 84 98 58 92 30 Z", GREEN_S)
    # face
    + part("M42 60 C42 48 52 42 68 42 C84 42 94 48 94 60 L94 70 C94 80 84 86 68 86 C52 86 42 80 42 70 Z", SKIN,
           "M82 44 C90 48 94 54 94 60 L94 70 C94 78 88 84 80 85 C86 74 86 56 82 44 Z", SKIN_S, sw=4)
    + f'<path d="M42 60 C44 48 54 42 68 42 C82 42 92 48 94 60 C88 54 80 53 76 57 C72 51 62 50 58 56 '
      f'C53 52 46 54 42 60 Z" fill="{WOOD}" stroke-width="4"/>\n'
    + eyes(58, 78, 67) + mouth(68, 77) + blush(50, 86, 75)
    + shine("M40 40 C44 32 50 27 57 25")
    # bow in front (left)
    + thick_line("M32 20 Q-4 70 32 120", WOOD, 7, 13)
    + '<path d="M32 20 L32 120" stroke-width="2.5"/>\n'
    + f'<circle cx="32" cy="20" r="4" fill="{GOLD}" stroke-width="3"/>\n'
    + f'<circle cx="32" cy="120" r="4" fill="{GOLD}" stroke-width="3"/>\n'
    + f'<circle cx="16" cy="72" r="7.5" fill="{SKIN}" stroke-width="4"/>\n'
)

# ---------------------------------------------------------------- mage
ART["unit_mage"] = doc(
    # robe
    part("M32 122 C32 100 46 90 66 90 C86 90 100 100 100 122 Z", PURP,
         "M82 92 C94 96 100 106 100 122 L84 122 Z", PURP_S)
    + f'<path d="M56 92 L66 104 L76 92" fill="{GOLD}" stroke-width="4"/>\n'
    + '<path d="M66 104 L66 122" stroke-width="3"/>\n'
    # face
    + part("M38 68 C38 50 50 42 66 42 C82 42 94 50 94 68 C94 86 82 96 66 96 C50 96 38 86 38 68 Z", SKIN,
           "M82 48 C90 54 94 60 94 68 C94 84 84 94 72 96 C84 84 88 64 82 48 Z", SKIN_S)
    # hair under brim
    + f'<path d="M38 66 C38 58 42 54 48 54 L84 54 C90 54 94 58 94 66 C88 62 84 62 82 66 C76 60 70 60 66 64 '
      f'C62 60 54 60 50 66 C46 62 42 62 38 66 Z" fill="{PURP_S}" stroke-width="4"/>\n'
    + eyes(56, 76, 74) + mouth(66, 84) + blush(48, 84, 82)
    # hat brim + cone
    + part("M18 54 C18 46 42 42 66 42 C90 42 114 46 114 54 C114 62 90 64 66 64 C42 64 18 62 18 54 Z", PURP,
           "M90 44 C104 46 114 49 114 54 C114 60 98 63 80 64 C98 60 100 50 90 44 Z", PURP_S)
    + part("M38 52 L62 14 C70 7 88 7 100 17 C88 14 80 17 78 24 L94 52 C80 56 52 56 38 52 Z", PURP,
           "M76 24 L94 52 C88 54 82 55 76 55 C80 44 80 34 76 24 Z", PURP_S)
    + f'<path d="M42 46 C56 50 80 50 91 46 L94 52 C80 56 52 56 38 52 Z" fill="{GOLD}" stroke-width="4"/>\n'
    + f'<path d="{poly(star_pts(64, 32, 7, 3))}" fill="{GOLD_H}" stroke-width="3"/>\n'
    + shine("M52 26 C55 20 58 16 62 13", 4)
    # staff with orb (left, in front)
    + thick_line("M22 122 L24 48", WOOD, 6, 11)
    + f'<circle cx="23" cy="104" r="7.5" fill="{SKIN}" stroke-width="4"/>\n'
    + f'<circle cx="24" cy="32" r="19" fill="{PURP}" opacity=".28" stroke="none"/>\n'
    + f'<path d="M14 50 L24 40 L34 50" fill="none" stroke="{INK}" stroke-width="8"/>\n'
    + f'<path d="M14 50 L24 40 L34 50" fill="none" stroke="{GOLD}" stroke-width="3.5"/>\n'
    + f'<circle cx="24" cy="32" r="13" fill="{PURP}"/>\n'
    + f'<path d="M33 26 C37 36 32 44 24 45 C30 40 33 34 33 26 Z" fill="{PURP_S}" stroke="none"/>\n'
    + f'<circle cx="24" cy="32" r="13" fill="none"/>\n'
    + f'<circle cx="23" cy="31" r="6" fill="{LILAC}" stroke="none"/>\n'
    + f'<circle cx="21" cy="29" r="2.4" fill="#fff" stroke="none"/>\n'
    + sparkle(8, 14, 5, "#fff", 2.5) + sparkle(42, 20, 4, LILAC, 2.5)
)

# ---------------------------------------------------------------- bomber
ART["unit_bomber"] = doc(
    # body (jumpsuit)
    part("M22 122 C22 102 34 92 54 92 C74 92 86 102 86 122 Z", ORANGE,
         "M70 94 C80 98 86 108 86 122 L72 122 Z", ORANGE_S)
    + f'<path d="M30 104 L30 122 M54 94 L54 122" stroke-width="3"/>\n'
    + f'<rect x="36" y="104" width="12" height="9" rx="2" fill="{WOOD}" stroke-width="3"/>\n'
    # earflaps
    + f'<path d="M22 58 L20 76 C20 82 30 84 32 78 L34 60 Z" fill="{WOOD}"/>\n'
    + f'<path d="M86 58 L88 76 C88 82 78 84 76 78 L74 60 Z" fill="{WOOD_S}"/>\n'
    # face
    + part("M24 60 C24 40 38 28 54 28 C70 28 84 40 84 60 C84 80 72 90 54 90 C36 90 24 80 24 60 Z", SKIN,
           "M72 36 C80 44 84 52 84 60 C84 78 74 88 60 90 C74 80 78 58 72 36 Z", SKIN_S)
    # cap
    + part("M22 60 C20 36 36 20 54 20 C72 20 88 36 86 60 C78 54 66 52 54 52 C42 52 30 54 22 60 Z", WOOD,
           "M72 26 C84 34 88 46 86 60 C82 57 78 55 74 54 C78 44 78 34 72 26 Z", WOOD_S)
    + f'<path d="M50 20 C46 12 50 6 58 8 C54 12 56 16 58 21" fill="{ORANGE}" stroke-width="4"/>\n'
    + shine("M32 40 C35 33 40 28 46 26")
    # goggles strap + lenses
    + '<path d="M23 50 C36 44 72 44 86 50" stroke-width="7" fill="none"/>\n'
    + f'<circle cx="42" cy="47" r="10" fill="{GOLD}"/>\n'
    + f'<circle cx="66" cy="47" r="10" fill="{GOLD}"/>\n'
    + f'<circle cx="42" cy="47" r="5.5" fill="#BFE6F5" stroke-width="3"/>\n'
    + f'<circle cx="66" cy="47" r="5.5" fill="#BFE6F5" stroke-width="3"/>\n'
    + '<path d="M39 45 L41 43 M63 45 L65 43" stroke="#fff" stroke-width="2.5"/>\n'
    + eyes(44, 64, 68) + blush(36, 72, 76)
    + f'<path d="M48 76 Q54 83 60 76 Z" fill="{RED_S}" stroke-width="3"/>\n'
    # bomb in front
    + f'<circle cx="90" cy="98" r="22" fill="#524C63"/>\n'
    + f'<path d="M106 84 C114 96 110 114 92 120 C104 110 108 98 106 84 Z" fill="#322C3E" stroke="none"/>\n'
    + f'<circle cx="90" cy="98" r="22" fill="none"/>\n'
    + f'<rect x="84" y="72" width="14" height="8" rx="2" fill="{STEEL}" stroke-width="4" transform="rotate(15 91 76)"/>\n'
    + shine("M76 92 C78 86 82 82 87 80", 5)
    + thick_line("M94 72 C98 64 106 64 108 56", PARCH_S, 3, 7)
    + spark_burst(110, 50, 11)
    + f'<circle cx="70" cy="104" r="7.5" fill="{SKIN}" stroke-width="4"/>\n'
)

# ---------------------------------------------------------------- dragon (mythic)
wingL = "M38 62 L14 16 C9 32 6 48 7 64 Q13 59 18 66 Q23 61 27 69 Q32 66 36 74 Z"
ART["unit_dragon"] = doc(
    # wings
    part(wingL, RED_S)
    + '<path d="M14 16 L18 66 M14 16 L27 69" stroke-width="3"/>\n'
    + f'<g transform="translate(128 0) scale(-1 1)">\n' + part(wingL, RED_S)
    + '<path d="M14 16 L18 66 M14 16 L27 69" stroke-width="3"/>\n</g>\n'
    # tail
    + thick_line("M84 114 C102 122 116 112 110 96", RED, 7, 13)
    + f'<path d="M110 84 L118 98 L104 98 Z" fill="{GOLD}" stroke-width="4"/>\n'
    # body
    + part("M38 122 C38 104 48 94 64 94 C80 94 90 104 90 122 Z", RED,
           "M76 96 C86 100 90 110 90 122 L78 122 Z", RED_S)
    + part("M50 122 C50 108 56 100 64 100 C72 100 78 108 78 122 Z", PARCH, "M70 102 C76 108 78 114 78 122 L72 122 Z", PARCH_S, sw=4)
    + '<path d="M54 110 L74 110 M52 117 L76 117" stroke-width="2.5"/>\n'
    # horns (gold)
    + part("M40 38 C34 28 30 20 28 10 C40 14 48 22 52 30 Z", GOLD, "M28 10 C40 14 48 22 52 30 L46 34 C44 24 38 16 28 10 Z", GOLD_S)
    + part("M88 38 C94 28 98 20 100 10 C88 14 80 22 76 30 Z", GOLD, "M100 10 C98 20 94 28 88 38 L82 34 C88 26 96 18 100 10 Z", GOLD_S)
    # head
    + part("M28 62 C28 38 44 26 64 26 C84 26 100 38 100 62 C100 86 86 98 64 98 C42 98 28 86 28 62 Z", RED,
           "M86 32 C96 40 100 52 100 62 C100 84 88 96 70 98 C90 86 94 58 86 32 Z", RED_S)
    + f'<path d="M58 27 L64 18 L70 27" fill="{GOLD}" stroke-width="4"/>\n'
    # muzzle
    + part("M42 82 C42 74 50 70 64 70 C78 70 86 74 86 82 C86 92 78 96 64 96 C50 96 42 92 42 82 Z", PARCH,
           "M78 72 C84 74 86 78 86 82 C86 90 80 94 72 96 C78 88 80 80 78 72 Z", PARCH_S, sw=4)
    + f'<ellipse cx="57" cy="78" rx="2" ry="2.6" fill="{INK}" stroke="none"/>\n'
    + f'<ellipse cx="71" cy="78" rx="2" ry="2.6" fill="{INK}" stroke="none"/>\n'
    + f'<path d="M54 87 Q64 93 74 87" stroke-width="3" fill="none"/>\n'
    + f'<path d="M70 89 L71 93 L73 88" fill="#fff" stroke-width="2"/>\n'
    # fierce brows + eyes
    + '<path d="M42 48 L56 52 M86 48 L72 52" stroke-width="4.5"/>\n'
    + eyes(51, 77, 60) + blush(40, 88, 70)
    + shine("M38 44 C42 36 48 31 55 29")
    # flame puff from mouth corner
    + f'<path d="M44 88 C38 80 28 78 22 82 C14 78 6 86 10 94 C4 102 14 110 22 106 C30 112 40 102 44 94 Z" fill="{ORANGE}" stroke-width="4"/>\n'
    + f'<path d="M38 90 C34 86 28 86 24 88 C18 86 14 92 18 96 C16 102 24 104 28 100 C34 102 38 96 38 90 Z" fill="{GOLD}" stroke="none"/>\n'
    + f'<circle cx="25" cy="94" r="3.5" fill="{GOLD_H}" stroke="none"/>\n'
    # mythic sparkle
    + sparkle(112, 16, 7)
)

# ---------------------------------------------------------------- angel (mythic)
wingA = "M48 100 C32 104 12 94 8 72 C6 62 8 52 14 44 C18 58 26 66 38 70 L52 78 Z"
wing_detail = '<path d="M18 74 C24 80 32 84 42 86 M14 60 C20 68 28 72 38 76" stroke-width="3" fill="none"/>\n'
wing_shadow = "M48 100 C32 104 12 94 8 72 C18 86 34 92 50 90 Z"
ART["unit_angel"] = doc(
    part(wingA, STEEL_H, wing_shadow, STEEL) + wing_detail
    + '<g transform="translate(128 0) scale(-1 1)">\n' + part(wingA, STEEL_H, wing_shadow, STEEL) + wing_detail + '</g>\n'
    # robe
    + part("M32 122 C32 100 46 92 64 92 C82 92 96 100 96 122 Z", STEEL_H,
           "M80 94 C90 98 96 108 96 122 L82 122 Z", STEEL)
    + f'<path d="M34 112 C48 116 80 116 94 112 L96 122 L32 122 Z" fill="{GOLD}" stroke-width="4"/>\n'
    + f'<path d="M54 93 L64 104 L74 93" fill="{GOLD}" stroke-width="4"/>\n'
    # face
    + part("M32 64 C32 42 46 30 64 30 C82 30 96 42 96 64 C96 84 82 96 64 96 C46 96 32 84 32 64 Z", SKIN,
           "M82 38 C92 46 96 54 96 64 C96 82 86 94 70 96 C86 84 90 60 82 38 Z", SKIN_S)
    # hair
    + part("M30 70 C24 42 42 26 64 26 C86 26 104 42 98 70 C96 62 94 56 90 50 C82 56 70 54 62 46 "
           "C56 54 46 56 38 52 C34 56 32 62 30 70 Z", GOLD,
           "M84 32 C98 42 102 56 98 70 C96 62 94 56 90 50 C92 44 90 38 84 32 Z", GOLD_S)
    + eyes(53, 75, 70) + mouth(64, 80) + blush(44, 84, 78)
    + shine("M40 42 C44 36 50 32 56 31")
    # halo
    + f'<ellipse cx="64" cy="15" rx="22" ry="5.5" fill="none" stroke-width="11"/>\n'
    + f'<ellipse cx="64" cy="15" rx="22" ry="5.5" fill="none" stroke="{GOLD}" stroke-width="5"/>\n'
    + f'<path d="M48 12 C52 10 56 10 60 10" stroke="{GOLD_H}" stroke-width="2.5" fill="none"/>\n'
    + sparkle(112, 22, 6)
)

# ---------------------------------------------------------------- chrono (mythic)
ticks = ""
for i in range(12):
    a = math.radians(i * 30 - 90)
    r1, r2 = (34, 42) if i % 3 == 0 else (37, 42)
    ticks += f"M{64 + r1 * math.cos(a):.1f} {54 + r1 * math.sin(a):.1f} L{64 + r2 * math.cos(a):.1f} {54 + r2 * math.sin(a):.1f} "
ART["unit_chrono"] = doc(
    # clock dial behind
    f'<circle cx="64" cy="54" r="46" fill="{GOLD}"/>\n'
    + f'<path d="M96 22 C110 36 114 60 102 80 C98 62 98 40 96 22 Z" fill="{GOLD_S}" stroke="none"/>\n'
    + f'<circle cx="64" cy="54" r="46" fill="none"/>\n'
    + f'<circle cx="64" cy="54" r="40" fill="{PARCH}" stroke-width="3"/>\n'
    + f'<path d="{ticks}" stroke-width="3"/>\n'
    + '<path d="M64 54 L64 20 M64 54 L94 40" stroke-width="3.5"/>\n'
    # robe
    + part("M30 122 C30 100 44 90 64 90 C84 90 98 100 98 122 Z", TEAL,
           "M80 92 C92 96 98 106 98 122 L82 122 Z", TEAL_S)
    + f'<path d="M64 92 L64 122" stroke="{GOLD}" stroke-width="4"/>\n'
    # hood
    + part("M30 62 C30 40 46 28 64 28 C82 28 98 40 98 62 L98 72 C98 86 86 96 64 96 C42 96 30 86 30 72 Z", TEAL,
           "M84 34 C94 42 98 52 98 62 L98 72 C98 84 90 92 78 95 C88 84 92 58 84 34 Z", TEAL_S)
    # face
    + part("M40 62 C40 52 50 46 64 46 C78 46 88 52 88 62 L88 70 C88 80 78 86 64 86 C50 86 40 80 40 70 Z", SKIN,
           "M78 48 C84 52 88 56 88 62 L88 70 C88 78 82 84 74 85 C80 74 80 58 78 48 Z", SKIN_S, sw=4)
    + f'<path d="M40 62 C40 52 50 46 64 46 C78 46 88 52 88 62 C82 58 76 56 72 58 C68 54 60 54 56 58 C52 56 46 58 40 62 Z" fill="{STEEL_H}" stroke-width="4"/>\n'
    # gem clock on hood
    + f'<circle cx="64" cy="38" r="7" fill="{GOLD}" stroke-width="4"/>\n'
    + '<path d="M64 38 L64 34 M64 38 L67 39" stroke-width="2"/>\n'
    + eyes(55, 73, 68) + mouth(64, 77) + blush(47, 81, 75)
    + shine("M38 46 C41 40 46 35 52 33")
    # hourglass in front
    + f'<path d="M84 92 C84 100 92 102 92 106 C92 110 84 112 84 120 L104 120 C104 112 96 110 96 106 C96 102 104 100 104 92 Z" fill="#E6F4F2" stroke-width="4"/>\n'
    + f'<path d="M87 96 L101 96 C99 100 96 102 94 104 C92 102 89 100 87 96 Z M86 118 C88 113 92 111 94 111 C96 111 100 113 102 118 Z" fill="{GOLD}" stroke="none"/>\n'
    + '<path d="M94 104 L94 112" stroke="#C7821F" stroke-width="1.5"/>\n'
    + f'<rect x="80" y="86" width="28" height="7" rx="3" fill="{WOOD}" stroke-width="4"/>\n'
    + f'<rect x="80" y="119" width="28" height="7" rx="3" fill="{WOOD}" stroke-width="4"/>\n'
    + f'<circle cx="78" cy="108" r="7" fill="{SKIN}" stroke-width="4"/>\n'
    + sparkle(14, 18, 6)
)

# ---------------------------------------------------------------- reaper (mythic)
GLOW = "#9FF3E6"
ART["unit_reaper"] = doc(
    '<g transform="translate(-4 0)">\n'
    # hood tip
    + part("M40 34 C28 30 20 22 22 10 C30 18 42 20 52 26 Z", DPURP)
    # cloak
    + part("M30 116 C30 98 42 90 64 90 C86 90 98 98 98 116 L90 110 L82 120 L72 112 L64 120 L56 112 L46 120 L38 112 Z",
           DPURP, "M82 92 C94 98 98 106 98 116 L90 110 L84 117 C86 108 86 100 82 92 Z", DPURP_S)
    + f'<circle cx="64" cy="94" r="5" fill="{GOLD}" stroke-width="3.5"/>\n'
    # hood
    + part("M28 64 C28 40 44 26 64 26 C84 26 100 40 100 64 L100 72 C100 86 88 96 64 96 C40 96 28 86 28 72 Z", DPURP,
           "M86 34 C96 42 100 54 100 64 L100 72 C100 84 92 92 80 95 C90 84 94 58 86 34 Z", DPURP_S)
    + f'<path d="M40 66 C40 52 50 44 64 44 C78 44 88 52 88 66 C88 80 78 88 64 88 C50 88 40 80 40 66 Z" fill="#1E1426" stroke-width="4"/>\n'
    + f'<circle cx="55" cy="66" r="9" fill="{GLOW}" opacity=".25" stroke="none"/>\n'
    + f'<circle cx="73" cy="66" r="9" fill="{GLOW}" opacity=".25" stroke="none"/>\n'
    + f'<ellipse cx="55" cy="66" rx="5" ry="6.5" fill="{GLOW}" stroke="none"/>\n'
    + f'<ellipse cx="73" cy="66" rx="5" ry="6.5" fill="{GLOW}" stroke="none"/>\n'
    + '<circle cx="56.5" cy="63.5" r="1.8" fill="#fff" stroke="none"/>\n'
    + '<circle cx="74.5" cy="63.5" r="1.8" fill="#fff" stroke="none"/>\n'
    + mouth(64, 77, 4, GLOW)
    + f'<ellipse cx="47" cy="75" rx="4" ry="2.5" fill="#E07AB0" opacity=".45" stroke="none"/>\n'
    + f'<ellipse cx="81" cy="75" rx="4" ry="2.5" fill="#E07AB0" opacity=".45" stroke="none"/>\n'
    + shine("M38 46 C42 38 48 33 55 31")
    + '</g>\n'
    # scythe in front, right side
    + thick_line("M94 122 L112 24", WOOD, 6, 11)
    + part("M114 22 C104 8 82 4 62 12 C80 14 96 22 104 34 Z", STEEL,
           "M62 12 C80 14 96 22 104 34 L108 28 C98 20 82 14 62 12 Z", STEEL_S)
    + '<path d="M72 11 C86 9 100 13 108 21" stroke="#fff" stroke-width="2.5" opacity=".7" fill="none"/>\n'
    + f'<rect x="104" y="20" width="14" height="8" rx="3" fill="{GOLD}" stroke-width="3.5" transform="rotate(-80 111 24)"/>\n'
    + f'<circle cx="101" cy="86" r="7" fill="#E8E0F0" stroke-width="4"/>\n'
    + sparkle(14, 58, 6)
)

# ---------------------------------------------------------------- symbols
ART["sym_coin"] = doc(
    f'<defs><clipPath id="c"><circle cx="64" cy="64" r="52"/></clipPath></defs>\n'
    + f'<circle cx="64" cy="64" r="52" fill="{GOLD_S}"/>\n'
    + f'<circle cx="59" cy="59" r="50" fill="{GOLD}" stroke="none" clip-path="url(#c)"/>\n'
    + f'<circle cx="64" cy="64" r="52" fill="none"/>\n'
    + f'<circle cx="64" cy="64" r="39" fill="{GOLD}" stroke="{GOLD_S}" stroke-width="5"/>\n'
    + f'<circle cx="64" cy="64" r="41.5" fill="none" stroke-width="2.5"/>\n'
    + f'<path d="{poly(star_pts(66, 68, 26, 11))}" fill="{GOLD_S}" stroke="none"/>\n'
    + f'<path d="{poly(star_pts(64, 65, 26, 11))}" fill="{GOLD_H}" stroke-width="4"/>\n'
    + shine("M24 50 C28 36 38 26 52 21", 6)
    + sparkle(100, 26, 8, "#fff")
)

ring_cols = [RED, ORANGE, GOLD, GREEN, BLUE, PURP]
ring = ""
R = 49
for i, c in enumerate(ring_cols):
    a0, a1 = math.radians(i * 60 - 120), math.radians((i + 1) * 60 - 120)
    x0, y0 = 64 + R * math.cos(a0), 64 + R * math.sin(a0)
    x1, y1 = 64 + R * math.cos(a1), 64 + R * math.sin(a1)
    ring += f'<path d="M{x0:.1f} {y0:.1f} A{R} {R} 0 0 1 {x1:.1f} {y1:.1f}" stroke="{c}" stroke-width="9" stroke-linecap="butt" fill="none"/>\n'
star = star_pts(64, 66, 46, 20)
facets = ""
for i in range(0, 10, 2):
    tip, inner_next, inner_prev = star[i], star[(i + 1) % 10], star[(i - 1) % 10]
    # light from upper-left: facet facing up-left is light, other darker
    ang = math.degrees(math.atan2(tip[1] - 66, tip[0] - 64))
    left_col, right_col = GOLD_H, GOLD
    if 20 < ang < 160:  # lower arms
        left_col, right_col = GOLD, GOLD_S
    elif -30 < ang <= 20:  # right arm
        left_col, right_col = GOLD, GOLD_S
    facets += f'<path d="{poly([(64, 66), inner_prev, tip])}" fill="{left_col}" stroke="none"/>\n'
    facets += f'<path d="{poly([(64, 66), tip, inner_next])}" fill="{right_col}" stroke="none"/>\n'
ART["sym_wild"] = doc(
    ring
    + '<circle cx="64" cy="64" r="54" fill="none" stroke-width="3.5"/>\n'
    + '<circle cx="64" cy="64" r="44" fill="none" stroke-width="3.5"/>\n'
    + f'<path d="{poly(star)}" fill="{GOLD}"/>\n' + facets
    + f'<path d="{poly(star)}" fill="none"/>\n'
    + f'<ellipse cx="56" cy="64" rx="3.5" ry="5" fill="{INK}" stroke="none"/>\n'
    + f'<ellipse cx="72" cy="64" rx="3.5" ry="5" fill="{INK}" stroke="none"/>\n'
    + '<circle cx="57.2" cy="62.2" r="1.4" fill="#fff" stroke="none"/>\n'
    + '<circle cx="73.2" cy="62.2" r="1.4" fill="#fff" stroke="none"/>\n'
    + mouth(64, 73, 4)
    + sparkle(18, 18, 9, "#fff") + sparkle(110, 106, 8, GOLD_H) + sparkle(112, 20, 5, "#fff", 2.5)
    + sparkle(16, 108, 5, GOLD_H, 2.5)
)

SEVEN = "M20 12 L108 12 L108 40 L76 116 L38 116 L72 42 L20 42 Z"
ART["sym_seven"] = doc(
    f'<defs><clipPath id="s"><path d="{SEVEN}"/></clipPath></defs>\n'
    + f'<path d="{SEVEN}" fill="{RED}" stroke-width="12"/>\n'
    + f'<g clip-path="url(#s)">\n'
    + f'<path d="M108 12 L108 40 L76 116" stroke="{RED_S}" stroke-width="30" fill="none"/>\n'
    + f'<path d="M20 42 L72 42" stroke="{RED_S}" stroke-width="14" fill="none"/>\n'
    + f'<path d="{SEVEN}" fill="none" stroke="{GOLD}" stroke-width="13"/>\n'
    + f'<path d="{SEVEN}" fill="none" stroke="{INK}" stroke-width="6"/>\n'
    + '</g>\n'
    + shine("M30 22 L72 22", 4)
    + sparkle(108, 92, 9, "#fff") + sparkle(22, 92, 6, GOLD_H)
)

# ---------------------------------------------------------------- upgrades
ART["upg_startGold"] = doc(
    part("M44 30 C52 36 58 28 64 34 C70 28 76 36 84 30 L78 52 L50 52 Z", WOOD, "M74 34 L84 30 L78 52 L72 52 Z", WOOD_S)
    + part("M64 50 C40 50 20 72 20 94 C20 112 38 120 64 120 C90 120 108 112 108 94 C108 72 88 50 64 50 Z", WOOD,
           "M86 56 C100 66 108 80 108 94 C108 110 94 118 74 120 C96 108 100 80 86 56 Z", WOOD_S)
    + thick_line("M46 52 C56 56 72 56 82 52", GOLD, 6, 11)
    + f'<circle cx="62" cy="88" r="15" fill="{GOLD}" stroke-width="4"/>\n'
    + f'<path d="{poly(star_pts(62, 89, 8, 3.5))}" fill="{GOLD_H}" stroke="{GOLD_S}" stroke-width="2"/>\n'
    + shine("M32 84 C34 74 40 66 48 60")
    # spilled coins
    + f'<ellipse cx="98" cy="114" rx="14" ry="6" fill="{GOLD_S}"/>\n'
    + f'<ellipse cx="98" cy="111" rx="14" ry="6" fill="{GOLD}"/>\n'
    + f'<circle cx="108" cy="96" r="11" fill="{GOLD}"/>\n'
    + f'<circle cx="108" cy="96" r="5" fill="none" stroke="{GOLD_S}" stroke-width="3"/>\n'
    + f'<circle cx="22" cy="114" r="8" fill="{GOLD}" stroke-width="4"/>\n'
    + sparkle(100, 30, 7, "#fff")
)

TAG = "M14 64 L40 34 L112 34 L112 94 L40 94 Z M32 64 A6 6 0 1 0 32 64.1 Z"
ART["upg_spinDiscount"] = doc(
    '<g transform="rotate(-14 64 64)">\n'
    + '<path d="M28 63 C18 52 10 44 8 30" stroke-width="3" fill="none"/>\n'
    + f'<path d="{TAG}" fill="{PARCH}" fill-rule="evenodd"/>\n'
    + f'<path d="M112 34 L112 94 L98 94 C104 78 104 50 98 34 Z" fill="{PARCH_S}" stroke="none"/>\n'
    + f'<path d="{TAG}" fill="none"/>\n'
    + f'<circle cx="32" cy="64" r="6" fill="none" stroke="{GOLD}" stroke-width="2.5"/>\n'
    + part("M64 40 L84 40 L84 62 L96 62 L74 88 L52 62 L64 62 Z", GREEN, "M74 40 L84 40 L84 62 L96 62 L74 88 Z", GREEN_S, sw=4.5)
    + shine("M48 44 L44 49", 4)
    + '</g>\n'
)

ART["upg_pityReduce"] = doc(
    f'<defs><clipPath id="t"><circle cx="58" cy="70" r="48"/></clipPath></defs>\n'
    + f'<circle cx="58" cy="70" r="48" fill="{RED_S}"/>\n'
    + f'<circle cx="53" cy="65" r="47" fill="{RED}" stroke="none" clip-path="url(#t)"/>\n'
    + f'<circle cx="58" cy="70" r="48" fill="none"/>\n'
    + f'<circle cx="58" cy="70" r="35" fill="{PARCH}" stroke-width="3"/>\n'
    + f'<circle cx="58" cy="70" r="22" fill="{RED}" stroke-width="3"/>\n'
    + f'<circle cx="58" cy="70" r="10" fill="{PARCH}" stroke-width="3"/>\n'
    + shine("M20 56 C24 42 32 32 44 26", 5)
    # arrow stuck in center
    + '<g transform="rotate(-45 58 70)">\n'
    + thick_line("M58 70 L120 70", WOOD, 6, 12)
    + f'<path d="M104 70 L112 57 L128 57 L121 70 Z" fill="{GREEN}" stroke-width="4"/>\n'
    + f'<path d="M104 70 L112 83 L128 83 L121 70 Z" fill="{GREEN_S}" stroke-width="4"/>\n'
    + '</g>\n'
)
def coin_layer(cx, y, rx=24, ry=8, h=9):
    side = f"M{cx - rx} {y} L{cx - rx} {y + h} A{rx} {ry} 0 0 0 {cx + rx} {y + h} L{cx + rx} {y} Z"
    return (f'<path d="{side}" fill="{GOLD_S}" stroke-width="4"/>\n'
            f'<ellipse cx="{cx}" cy="{y}" rx="{rx}" ry="{ry}" fill="{GOLD}" stroke-width="4"/>\n')


stack1 = "".join(coin_layer(46, y) for y in (106, 96, 86, 76, 66))
stack2 = "".join(coin_layer(88, y) for y in (106, 96, 86))
ART["upg_coinBonus"] = doc(
    stack1 + f'<ellipse cx="46" cy="66" rx="12" ry="3.5" fill="none" stroke="{GOLD_S}" stroke-width="3"/>\n'
    + stack2 + f'<ellipse cx="88" cy="86" rx="12" ry="3.5" fill="none" stroke="{GOLD_S}" stroke-width="3"/>\n'
    + shine("M30 72 L30 108", 3.5)
    + f'<circle cx="92" cy="38" r="22" fill="{GREEN}"/>\n'
    + f'<path d="M106 26 C114 40 108 56 92 60 C104 52 108 40 106 26 Z" fill="{GREEN_S}" stroke="none"/>\n'
    + f'<circle cx="92" cy="38" r="22" fill="none"/>\n'
    + f'<path d="M92 26 L92 50 M80 38 L104 38" stroke="{INK}" stroke-width="11"/>\n'
    + f'<path d="M92 26 L92 50 M80 38 L104 38" stroke="#fff" stroke-width="5"/>\n'
)

# ---------------------------------------------------------------- projectiles (bold, outline 7)
ART["proj_arrow"] = doc(
    thick_line("M24 64 L92 64", WOOD, 9, 21)
    + f'<path d="M86 44 L120 64 L86 84 Z" fill="{STEEL}"/>\n'
    + f'<path d="M8 42 L30 42 L42 64 L30 86 L8 86 L20 64 Z" fill="{RED}"/>\n'
    + '<path d="M20 64 L42 64" stroke-width="4"/>\n', w=7)

ART["proj_orb"] = doc(
    f'<circle cx="64" cy="64" r="54" fill="{PURP}" opacity=".3" stroke="none"/>\n'
    + f'<circle cx="64" cy="64" r="40" fill="{PURP}"/>\n'
    + f'<path d="M92 36 C106 58 96 96 64 104 C88 92 96 64 92 36 Z" fill="{PURP_S}" stroke="none"/>\n'
    + f'<circle cx="64" cy="64" r="40" fill="none"/>\n'
    + f'<circle cx="60" cy="60" r="18" fill="{LILAC}" stroke="none"/>\n'
    + '<circle cx="55" cy="54" r="7" fill="#fff" stroke="none"/>\n', w=7)

ART["proj_bomb"] = doc(
    f'<circle cx="56" cy="74" r="40" fill="#524C63"/>\n'
    + f'<path d="M84 46 C100 68 92 104 60 114 C82 100 92 74 84 46 Z" fill="#322C3E" stroke="none"/>\n'
    + f'<circle cx="56" cy="74" r="40" fill="none"/>\n'
    + f'<rect x="64" y="28" width="22" height="14" rx="3" fill="{STEEL}" stroke-width="6" transform="rotate(40 75 35)"/>\n'
    + shine("M30 66 C32 56 38 48 46 44", 8)
    + f'<path d="M84 26 C90 18 98 18 102 22" stroke-width="7" fill="none"/>\n'
    + f'<path d="{poly(star_pts(106, 18, 14, 7, 8))}" fill="{GOLD}" stroke-width="5"/>\n'
    + f'<circle cx="106" cy="18" r="4" fill="{GOLD_H}" stroke="none"/>\n', w=7)

FIRE = ("M80 28 C102 28 118 44 118 64 C118 84 102 100 80 100 C64 100 52 94 42 88 L50 80 L14 82 L32 70 "
        "L6 60 L36 50 L22 40 L50 42 C58 34 68 28 80 28 Z")
FIRE_IN = ("M82 44 C96 44 104 52 104 64 C104 76 96 84 82 84 C72 84 64 80 56 76 L60 70 L40 70 L52 63 "
           "L36 56 L56 54 L50 46 L64 50 C70 46 76 44 82 44 Z")
ART["proj_fire"] = doc(
    f'<path d="{FIRE}" fill="{RED}"/>\n'
    + f'<path d="{FIRE_IN}" fill="{ORANGE}" stroke="none"/>\n'
    + f'<circle cx="86" cy="62" r="13" fill="{GOLD_H}" stroke="none"/>\n'
    + f'<path d="M80 38 C92 36 104 42 108 52" stroke="#fff" stroke-width="6" opacity=".55" fill="none"/>\n', w=7)

if __name__ == "__main__":
    for name, svg in ART.items():
        (OUT / f"{name}.svg").write_text(svg)
    print(len(ART), "written")
