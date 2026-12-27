#!/usr/bin/env python3
"""새 콘텐츠 그림: 적 3종, 신화 유닛 2종, 기본 유닛 스킨 8종 + 게임센터 업적 배지 + 인앱 이벤트 이미지.

    python Tools/art_gen/gen_content.py            # SVG 쓰기 + 에셋 렌더 + 배지/이벤트 PNG
    python Tools/art_gen/gen_content.py --svg-only # Art/svg 만

출력
  Art/svg/{enemy_knight,enemy_wisp,enemy_scarab,unit_storm,unit_dragoon,unit_<base>_<skin>}.svg
  SlotDefense/Resources/Assets.xcassets/Art/<name>.imageset/
  docs/achievements/<id>.png         (1024x1024 RGB)
  docs/app_event/card_1920x1080.png, details_1080x1920.png
"""
import io, json, math, pathlib, random, re, sys

HERE = pathlib.Path(__file__).resolve().parent
ROOT = HERE.parents[1]
sys.path.insert(0, str(HERE))
sys.path.insert(0, str(ROOT / "Tools"))

from common import (Doc, K, GOLD, GOLD_S, GOLD_H, STEEL, STEEL_S, STEEL_H, RED, RED_S, BLUE, BLUE_S, PURP, PURP_S,
                    GREEN, GREEN_S, WOOD, WOOD_S, PARCH, PARCH_S, TEAL, TEAL_S, SKIN, SKIN_S, star_d, twinkle_d)

SVG_DIR = ROOT / "Art" / "svg"
ORANGE, ORANGE_S = "#F08A3C", "#C4612A"   # gen_art.py 의 주황(유닛용)
LILAC = "#D9C6F5"
DPURP, DPURP_S = "#5A3891", "#3B2363"


# ================================================================ helpers
def mirror_d(d, axis=64):
    """absolute-command path → mirrored around x=axis (numbers come in x,y pairs)."""
    toks = re.findall(r"[A-Za-z]|-?\d*\.?\d+", d)
    out, i, xy = [], 0, 0
    for t in toks:
        if t.isalpha():
            out.append(t)
            xy = 0
        else:
            v = float(t)
            if xy % 2 == 0:
                v = 2 * axis - v
            out.append(f"{v:g}")
            xy += 1
    return " ".join(out)


def eyes(d, lx, rx, y, rx_=4, ry=5.5):
    for x in (lx, rx):
        d.add(f'<ellipse cx="{x}" cy="{y}" rx="{rx_}" ry="{ry}" fill="{K}" stroke="none"/>')
        d.add(f'<circle cx="{x + 1.5}" cy="{y - 2}" r="1.6" fill="#fff" stroke="none"/>')


def mouth(d, cx, y, w=6, color=K):
    d.add(f'<path d="M{cx - w} {y} Q{cx} {y + 4} {cx + w} {y}" stroke="{color}" stroke-width="3" fill="none"/>')


def blush(d, lx, rx, y, color=RED, op=.35):
    for x in (lx, rx):
        d.add(f'<ellipse cx="{x}" cy="{y}" rx="4" ry="2.5" fill="{color}" opacity="{op}" stroke="none"/>')


def thick(d, path, color, w_in, w_out=None):
    w_out = w_out or w_in + 5
    d.add(f'<path d="{path}" stroke="{K}" stroke-width="{w_out}" fill="none"/>')
    d.add(f'<path d="{path}" stroke="{color}" stroke-width="{w_in}" fill="none"/>')


def sparkle(d, cx, cy, r, fill=GOLD_H, sw=3):
    d.add(f'<path d="{twinkle_d(cx, cy, r, .28)}" fill="{fill}" stroke-width="{sw}"/>')


def P(dstr):
    return f'path d="{dstr}"'


# ================================================================ enemies
def enemy_knight():
    d = Doc(sw=5, prefix="kn")
    AR, AR_S, AR_H = "#6E6890", "#46405F", "#A9A3C6"
    DK, DK_S = "#3E3456", "#271F38"
    # body / cuirass
    d.shaded(P("M22 122 C22 102 38 94 64 94 C90 94 106 102 106 122 Z"), DK, DK_S, -10, -4)
    d.add('<path d="M64 96 L64 122" stroke-width="3"/>')
    # right pauldron (left one hidden by shield)
    d.shaded(P("M114 112 C116 98 104 92 92 96 C86 100 86 110 90 118 Z"), AR, AR_S, -4, -4)
    # horns
    horn = "M36 44 C22 40 14 28 14 12 C22 22 32 26 44 30 Z"
    d.add(f'<path d="{horn}" fill="{LILAC}"/>')
    d.add(f'<path d="{mirror_d(horn)}" fill="#B9A6D8"/>')
    # plume
    d.add(f'<path d="M60 20 C56 8 66 0 80 4 C72 6 70 12 68 20 Z" fill="{PURP}"/>')
    # helmet
    helm = "M30 60 C30 34 44 18 64 18 C84 18 98 34 98 60 L98 80 C98 96 84 104 64 104 C44 104 30 96 30 80 Z"
    d.shaded(P(helm), AR, AR_S, -10, -8)
    d.add('<path d="M64 20 L64 50" stroke-width="3"/>')
    # visor slot with glowing angry eyes
    d.add('<path d="M38 58 C38 53 44 51 64 51 C84 51 90 53 90 58 L90 68 C90 73 84 75 64 75 C44 75 38 73 38 68 Z" fill="#1E1426" stroke-width="4"/>')
    d.add('<path d="M44 58 L59 63 L57 68 L46 67 Z" fill="#FF6B5E" stroke="none"/>')
    d.add('<path d="M84 58 L69 63 L71 68 L82 67 Z" fill="#FF6B5E" stroke="none"/>')
    d.add('<path d="M48 63 L52 64 M80 63 L76 64" stroke="#FFD2C8" stroke-width="2.5"/>')
    for x in (52, 64, 76):
        d.add(f'<path d="M{x} 84 L{x} 92" stroke-width="3.5"/>')
    for cx, cy in ((38, 44), (90, 44)):
        d.add(f'<circle cx="{cx}" cy="{cy}" r="3" fill="{AR_H}" stroke-width="2"/>')
    d.hl("M38 42 C42 32 48 26 56 23", 5)
    # big shield in front (left)
    shield = "M4 70 C18 64 36 64 50 70 L50 96 C50 110 40 120 27 126 C14 120 4 110 4 96 Z"
    d.shaded(P(shield), PURP, PURP_S, -8, -6)
    d.add('<path d="M11 75 C22 71 32 71 43 75 L43 96 C43 106 36 114 27 118 C18 114 11 106 11 96 Z" fill="none" '
          f'stroke="{GOLD}" stroke-width="3.5"/>')
    d.add(f'<path d="M15 84 L27 96 L39 84" stroke="{K}" stroke-width="9" fill="none"/>')
    d.add(f'<path d="M15 84 L27 96 L39 84" stroke="{GOLD}" stroke-width="4.5" fill="none"/>')
    d.add(f'<path d="M27 100 L33 106 L27 113 L21 106 Z" fill="#FF6B5E" stroke-width="3"/>')
    d.hl("M10 78 C14 74 20 72 26 71", 4)
    d.save("enemy_knight")


def enemy_wisp():
    d = Doc(sw=5, prefix="wi")
    B, S, L, GL = "#9FF3E6", "#4FBFB3", "#E6FFFB", "#7BE8D8"
    # wispy body: flame tips on top, tail streaming back (left)
    body = ("M66 6 C74 18 82 22 92 18 C90 28 98 36 104 44 C108 52 108 58 106 64 C106 84 92 98 72 98 "
            "C60 98 52 94 46 88 C38 98 24 104 8 98 C22 94 28 88 30 80 C20 82 12 78 8 70 C18 72 28 70 34 62 "
            "C34 46 42 34 54 28 C60 24 64 16 66 6 Z")
    d.shaded(P(body), B, S, -8, -8)
    d.add(f'<path d="M72 34 C88 34 96 48 96 62 C96 78 86 88 72 88 C60 88 50 80 48 68 C48 50 58 34 72 34 Z" fill="{L}" opacity=".7" stroke="none"/>')
    # face
    for x in (62, 84):
        d.add(f'<ellipse cx="{x}" cy="60" rx="6" ry="8" fill="{K}" stroke="none"/>')
        d.add(f'<circle cx="{x + 2}" cy="57" r="2.4" fill="#fff" stroke="none"/>')
    d.add('<path d="M52 48 L66 52 M94 48 L80 52" stroke-width="4"/>')
    d.add(f'<ellipse cx="73" cy="76" rx="4" ry="4.5" fill="{K}" stroke="none"/>')
    blush(d, 54, 92, 70, "#5FA8E8", .45)
    d.hl("M44 52 C46 42 52 34 60 30", 5)
    # regen sparks
    for cx, cy, r in ((112, 86, 6), (20, 40, 5), (104, 110, 4)):
        d.add(f'<path d="M{cx - r} {cy} L{cx + r} {cy} M{cx} {cy - r} L{cx} {cy + r}" stroke="{K}" stroke-width="{r + 3}"/>')
        d.add(f'<path d="M{cx - r} {cy} L{cx + r} {cy} M{cx} {cy - r} L{cx} {cy + r}" stroke="#7CF09A" stroke-width="{r * .55:.1f}"/>')
    sparkle(d, 30, 16, 6, L, 2.5)
    d.save("enemy_wisp")


def enemy_scarab():
    d = Doc(sw=5, prefix="sc")
    SH, SH_S, SH_L = "#2FA39A", "#1F6B66", "#86DCCF"
    BR, BR_S = "#8A5A3A", "#5E3B24"
    # speed lines (trailing left)
    for y, x0, x1 in ((52, 2, 18), (68, 0, 12), (84, 4, 16)):
        d.add(f'<path d="M{x0} {y} L{x1} {y}" stroke-width="5" opacity=".55"/>')
    # legs
    for path in ("M40 94 L28 108 L32 118", "M62 96 L58 112 L64 120", "M86 94 L96 108 L104 114"):
        thick(d, path, BR, 4.5, 10)
    # carapace
    shell = "M18 92 C14 58 36 32 64 32 C90 32 108 52 108 82 C108 92 104 96 96 96 L26 96 C20 96 18 94 18 92 Z"
    d.shaded(P(shell), SH, SH_S, -10, -8)
    d.add('<path d="M62 33 C56 52 54 74 58 96" stroke-width="4" fill="none"/>')
    d.add(f'<path d="M30 70 C30 54 40 44 52 42 C48 54 46 66 46 80 C38 82 30 78 30 70 Z" fill="{SH_L}" stroke="none" opacity=".75"/>')
    d.add(f'<path d="M72 44 C84 46 94 56 96 70 C88 70 80 66 74 60 Z" fill="{SH_L}" stroke="none" opacity=".55"/>')
    d.add(f'<path d="M20 90 L104 90" stroke="{GOLD}" stroke-width="3"/>')
    d.hl("M28 56 C32 46 40 40 48 37", 5)
    # head (right, facing travel direction)
    d.shaded(P("M106 58 C118 58 126 68 126 78 C126 90 118 98 106 98 C94 98 88 90 88 78 C88 68 94 58 106 58 Z"), BR, BR_S, -5, -5)
    # horn
    d.shaded(P("M110 60 C112 48 118 40 126 36 C126 48 122 58 116 64 Z"), GOLD, GOLD_S, -3, -3)
    # eyes + brows
    for x in (100, 116):
        d.add(f'<ellipse cx="{x}" cy="76" rx="4.5" ry="5.5" fill="#FFE08A" stroke-width="3"/>')
        d.add(f'<circle cx="{x + 1}" cy="77" r="2.4" fill="{K}" stroke="none"/>')
    d.add('<path d="M93 67 L104 71 M123 67 L112 71" stroke-width="4"/>')
    d.add('<path d="M100 88 Q108 93 116 88" stroke-width="3" fill="none"/>')
    d.add('<path d="M101 89 L103 94 L106 90 M115 89 L113 94 L110 90" fill="#fff" stroke-width="2"/>')
    d.save("enemy_scarab")


# ================================================================ mythic units
def unit_storm():
    d = Doc(sw=5, prefix="st")
    CL, CL_S, CL_D = "#CFE6FA", "#86AEDC", "#5B7FB5"
    # small bolt below
    bolt2 = "M40 92 L32 108 L41 108 L34 124 L52 103 L43 103 L49 92 Z"
    d.shaded(P(bolt2), GOLD, GOLD_S, -3, -3, sw=4)
    # big bolt held (right)
    bolt = "M108 4 L90 40 L103 40 L92 70 L122 30 L108 30 L118 4 Z"
    d.shaded(P(bolt), GOLD, GOLD_S, -4, -4)
    d.add(f'<path d="M106 10 L96 34" stroke="#fff" stroke-width="3" opacity=".7"/>')
    # cloud body
    cloud = ("M30 94 C14 94 6 78 14 66 C8 52 20 38 34 42 C38 26 56 18 70 26 C82 16 102 24 102 42 "
             "C116 44 122 62 112 72 C118 86 106 98 94 94 C88 102 74 104 64 98 C54 104 40 102 30 94 Z")
    d.shaded(P(cloud), CL, CL_S, -10, -9)
    d.add(f'<path d="M22 88 C34 96 48 96 58 92 C70 100 86 98 96 90 C104 94 110 90 112 84" stroke="{CL_D}" stroke-width="3.5" fill="none"/>')
    # face
    d.add('<path d="M42 54 L56 57 M86 54 L72 57" stroke-width="4"/>')
    eyes(d, 52, 76, 66, 4.5, 6)
    d.add(f'<path d="M58 78 Q64 85 70 78 Z" fill="{RED_S}" stroke-width="3"/>')
    blush(d, 42, 86, 76)
    d.hl("M24 54 C26 46 32 42 38 42", 5)
    d.hl("M44 34 C50 28 58 26 66 28", 5)
    # wind swirls
    d.add('<path d="M6 30 C14 22 26 26 22 34 C20 38 14 36 16 32" stroke="#fff" stroke-width="7" fill="none"/>')
    d.add(f'<path d="M6 30 C14 22 26 26 22 34 C20 38 14 36 16 32" stroke="{CL_D}" stroke-width="3" fill="none"/>')
    sparkle(d, 16, 112, 6)
    sparkle(d, 120, 100, 5, "#fff", 2.5)
    d.save("unit_storm")


def unit_dragoon():
    d = Doc(sw=5, prefix="dg")
    TL, TL_S = TEAL, TEAL_S
    # helmet wings (gold) behind head
    wing = "M34 52 C20 48 8 36 4 18 C12 24 18 26 24 26 C18 20 16 12 18 4 C28 16 38 26 44 38 Z"
    d.shaded(P(wing), GOLD, GOLD_S, -4, -4)
    d.add('<path d="M10 24 C18 34 26 40 36 44 M20 10 C26 22 32 30 40 38" stroke-width="3" fill="none"/>')
    d.add(f'<g transform="translate(120 0) scale(-1 1)">')
    d.shaded(P(wing), GOLD, GOLD_S, -4, -4)
    d.add('<path d="M10 24 C18 34 26 40 36 44 M20 10 C26 22 32 30 40 38" stroke-width="3" fill="none"/></g>')
    # body / armor
    d.shaded(P("M26 122 C26 100 40 90 60 90 C80 90 94 100 94 122 Z"), TL, TL_S, -9, -4)
    d.add(f'<path d="M46 92 L60 106 L74 92" fill="{GOLD}" stroke-width="4"/>')
    d.add('<path d="M60 106 L60 122" stroke-width="3"/>')
    d.add(f'<circle cx="30" cy="108" r="7" fill="{STEEL}"/>')
    # helmet
    helm = "M26 58 C26 32 40 18 60 18 C80 18 94 32 94 58 L94 70 C94 82 84 92 60 92 C36 92 26 82 26 70 Z"
    d.shaded(P(helm), STEEL, STEEL_S, -9, -8)
    d.shaded(P("M38 58 C38 50 44 48 60 48 C76 48 82 50 82 58 L82 70 C82 78 74 82 60 82 C46 82 38 78 38 70 Z"),
             SKIN, SKIN_S, -7, -4, sw=4)
    d.add(f'<path d="M28 46 C40 40 80 40 92 46 L92 52 C80 46 40 46 28 52 Z" fill="{GOLD}" stroke-width="4"/>')
    d.add(f'<path d="M60 30 L66 38 L60 46 L54 38 Z" fill="#6FE0D2" stroke-width="3.5"/>')
    eyes(d, 51, 69, 63)
    mouth(d, 60, 72)
    blush(d, 44, 76, 70)
    d.hl("M36 34 C40 28 46 24 52 23")
    # trident (in front, right)
    thick(d, "M108 124 L108 34", "#3F6F8E", 5, 11)
    d.add(f'<path d="M108 54 L108 64 M108 80 L108 90" stroke="{GOLD}" stroke-width="5"/>')
    d.shaded(P("M104 36 L104 14 L108 2 L112 14 L112 36 Z"), STEEL, STEEL_S, -3, -2, sw=4)
    d.add(f'<path d="M93 40 L91 20 L97 26 L99 40 Z" fill="{STEEL}" stroke-width="4"/>')
    d.add(f'<path d="M123 40 L125 20 L119 26 L117 40 Z" fill="{STEEL_S}" stroke-width="4"/>')
    d.add(f'<rect x="90" y="36" width="36" height="9" rx="4" fill="{GOLD}" stroke-width="4"/>')
    d.add(f'<path d="M111 48 L126 54 L111 61 Z" fill="{RED}" stroke-width="3.5"/>')
    d.add(f'<circle cx="108" cy="100" r="7.5" fill="{SKIN}" stroke-width="4"/>')
    sparkle(d, 14, 72, 6)
    d.save("unit_dragoon")


# ================================================================ skins (palette swaps of base units)
def _swap(svg, mapping):
    """replace colours (case-insensitive) everywhere except blush ellipses."""
    m = {k.upper(): v for k, v in mapping.items()}
    out = []
    for chunk in re.split(r"(<[^>]+>)", svg):
        if chunk.startswith("<ellipse") and 'rx="4" ry="2.5"' in chunk:
            out.append(chunk)
            continue
        out.append(re.sub(r"#[0-9A-Fa-f]{6}\b", lambda mo: m.get(mo.group(0).upper(), mo.group(0)), chunk))
    return "".join(out)


def _extra(svg, body):
    i = svg.rfind("</g>")
    return svg[:i] + body + "\n" + svg[i:]


def _sp(cx, cy, r, fill, sw=3):
    return f'<path d="{twinkle_d(cx, cy, r, .28)}" fill="{fill}" stroke-width="{sw}"/>'


def _star(cx, cy, R, fill=GOLD_H, sw=3):
    return f'<path d="{star_d(cx, cy, R, R * .45)}" fill="{fill}" stroke-width="{sw}"/>'


SKINS = {
    # base, palette map, extra svg
    "unit_sword_shadow": ("unit_sword", {
        BLUE: "#3A2F52", BLUE_S: "#231B36", STEEL: "#5E5480", STEEL_S: "#3C3458", STEEL_H: "#8F84B8",
        RED: "#A97CF0", GOLD: "#8A5CD6", WOOD: "#3B2363"},
        _sp(14, 22, 7, "#C9B0FF") + _sp(28, 8, 4, "#C9B0FF", 2.5) +
        '<path d="M8 70 C2 60 8 50 14 48 C12 56 16 60 20 62" stroke="#A97CF0" stroke-width="4" fill="none" opacity=".8"/>'),
    "unit_sword_gold": ("unit_sword", {
        BLUE: "#C8343A", BLUE_S: "#8E2129", STEEL: GOLD, STEEL_S: GOLD_S, STEEL_H: GOLD_H,
        RED: "#FFFFFF", GOLD: "#FFE08A", WOOD: "#8E2129"},
        _sp(14, 20, 7, GOLD_H) + _sp(116, 120, 5, "#fff", 2.5)),
    "unit_archer_frost": ("unit_archer", {
        GREEN: "#9ED8F5", GREEN_S: "#5C9FD0", WOOD: "#E9F5FB", WOOD_S: "#A9CBE0", RED: "#4FB6EE", GOLD: "#BFE9FF"},
        '<g stroke-width="3">'
        + "".join(f'<path d="M{116 + 8 * math.cos(math.radians(a)):.1f} {110 + 8 * math.sin(math.radians(a)):.1f} '
                  f'L{116 - 8 * math.cos(math.radians(a)):.1f} {110 - 8 * math.sin(math.radians(a)):.1f}" stroke="{K}" stroke-width="6"/>'
                  for a in (90, 30, 150))
        + "".join(f'<path d="M{116 + 8 * math.cos(math.radians(a)):.1f} {110 + 8 * math.sin(math.radians(a)):.1f} '
                  f'L{116 - 8 * math.cos(math.radians(a)):.1f} {110 - 8 * math.sin(math.radians(a)):.1f}" stroke="#fff" stroke-width="2.5"/>'
                  for a in (90, 30, 150))
        + '</g>' + _sp(14, 8, 5, "#fff", 2.5)),
    "unit_archer_forest": ("unit_archer", {
        GREEN: "#2F6B3A", GREEN_S: "#1D4526", WOOD: "#6B4226", WOOD_S: "#45291A", RED: "#E8A33A", GOLD: "#E8A33A"},
        # leaf on the hood
        '<path d="M70 22 C74 8 88 2 100 6 C96 18 84 26 70 22 Z" fill="#7BBE4A" stroke-width="3.5"/>'
        '<path d="M72 20 C80 14 88 10 96 8" stroke-width="2.5" fill="none"/>'),
    "unit_mage_flame": ("unit_mage", {
        PURP: "#D8402F", PURP_S: "#97251E", LILAC: GOLD_H, GOLD: "#FFB347", GOLD_H: "#FFF1B8"},
        '<path d="M24 28 C14 22 16 8 24 2 C24 10 30 12 32 8 C38 16 34 26 24 28 Z" fill="#F0913A" stroke-width="3"/>'
        '<path d="M24 25 C19 21 20 14 24 10 C25 15 28 16 29 14 C31 19 29 24 24 25 Z" fill="#FFE08A" stroke="none"/>'
        + _sp(110, 112, 5, "#FFB347", 2.5)),
    "unit_mage_star": ("unit_mage", {
        PURP: "#27346E", PURP_S: "#161E47", LILAC: "#FFF1B8", GOLD: "#F2B53B", GOLD_H: "#FFE08A"},
        _star(88, 30, 5, GOLD_H, 2.5) + _star(48, 112, 5, GOLD_H, 2.5) + _star(86, 112, 4, GOLD_H, 2.5)
        + _star(104, 50, 4, GOLD_H, 2.5) + _sp(116, 16, 6, GOLD_H)),
    "unit_bomber_toxic": ("unit_bomber", {
        ORANGE: "#8FD14F", ORANGE_S: "#5A9A2A", WOOD: "#6B45B5", WOOD_S: "#4A2D85", GOLD: "#B48CF0",
        "#BFE6F5": "#D9FF8A", "#524C63": "#4A3A6B", "#322C3E": "#2C2142", RED: "#9BE34A", RED_S: "#5E3AA0"},
        '<circle cx="114" cy="78" r="5" fill="#B6F06A" stroke-width="3"/>'
        '<circle cx="120" cy="66" r="3.5" fill="#B6F06A" stroke-width="2.5"/>'
        '<circle cx="12" cy="96" r="4.5" fill="#B6F06A" stroke-width="3"/>'
        '<circle cx="12.5" cy="94.5" r="1.4" fill="#fff" stroke="none"/>'),
    "unit_bomber_royal": ("unit_bomber", {
        ORANGE: "#C8343A", ORANGE_S: "#8E2129", WOOD: GOLD, WOOD_S: GOLD_S, "#524C63": "#2E3A66", "#322C3E": "#1C2445",
        "#BFE6F5": "#FFFFFF"},
        # little crown on the cap
        '<path d="M40 22 L38 8 L46 14 L54 4 L62 14 L70 8 L68 22 Z" fill="#FFE08A" stroke-width="3.5"/>'
        f'<circle cx="54" cy="16" r="2.6" fill="{RED}" stroke-width="2"/>'
        + _sp(12, 22, 6, GOLD_H)),
}


def skins():
    for name, (base, mapping, extra) in SKINS.items():
        svg = (SVG_DIR / f"{base}.svg").read_text()
        svg = _swap(svg, mapping)
        if extra:
            svg = _extra(svg, extra)
        (SVG_DIR / f"{name}.svg").write_text(svg)


ALL_SVG = ["enemy_knight", "enemy_wisp", "enemy_scarab", "unit_storm", "unit_dragoon"] + list(SKINS)


def write_svgs():
    enemy_knight(); enemy_wisp(); enemy_scarab(); unit_storm(); unit_dragoon(); skins()
    print(len(ALL_SVG), "SVG →", SVG_DIR)


# ================================================================ PNG output
def _png(name, width):
    import cairosvg
    from PIL import Image
    data = (SVG_DIR / f"{name}.svg").read_bytes()
    return Image.open(io.BytesIO(cairosvg.svg2png(bytestring=data, output_width=width))).convert("RGBA")


def render_assets():
    import render_art
    for name in ALL_SVG:
        render_art.write_imageset(name, render_art.render(SVG_DIR / f"{name}.svg", render_art.size_for(name)))
    print(len(ALL_SVG), "imagesets →", render_art.ART)


def _hex(c):
    c = c.lstrip("#")
    return tuple(int(c[i:i + 2], 16) for i in (0, 2, 4))


def badges():
    from PIL import Image, ImageDraw
    data = json.loads((ROOT / "SlotDefenseCore/Sources/SlotDefenseCore/Resources/Data/achievements.json").read_text())
    out = ROOT / "docs" / "achievements"
    out.mkdir(parents=True, exist_ok=True)
    S = 1024
    SS = 2  # supersample for smooth circles
    N = S * SS
    base = Image.new("RGB", (N, N), _hex("#141B29"))
    dr = ImageDraw.Draw(base)
    c = N // 2

    def circ(r, fill):
        dr.ellipse((c - r, c - r, c + r, c + r), fill=_hex(fill))
    circ(int(N * .49), K)          # outer ink
    circ(int(N * .475), GOLD_S)    # ring shadow tone
    dr.ellipse((c - int(N * .475), c - int(N * .475), c + int(N * .465), c + int(N * .465)), fill=_hex(GOLD))
    circ(int(N * .40), K)          # inner ink
    circ(int(N * .385), "#1A2233")  # navy field
    # soft inner glow
    glow = Image.new("L", (N, N), 0)
    ImageDraw.Draw(glow).ellipse((c - int(N * .30), c - int(N * .34), c + int(N * .30), c + int(N * .26)), fill=60)
    from PIL import ImageFilter
    glow = glow.filter(ImageFilter.GaussianBlur(N * .05))
    mask = Image.new("L", (N, N), 0)
    ImageDraw.Draw(mask).ellipse((c - int(N * .385), c - int(N * .385), c + int(N * .385), c + int(N * .385)), fill=255)
    from PIL import ImageChops
    base.paste(Image.new("RGB", (N, N), _hex("#3A4E78")), mask=ImageChops.multiply(glow, mask))
    # ring highlight arc + studs
    dr.arc((c - int(N * .455), c - int(N * .455), c + int(N * .455), c + int(N * .455)), 200, 250,
           fill=_hex(GOLD_H), width=int(N * .012))
    for i in range(8):
        a = math.radians(i * 45 + 22.5)
        x, y = c + N * .4375 * math.cos(a), c + N * .4375 * math.sin(a)
        r = N * .014
        dr.ellipse((x - r - 4, y - r - 4, x + r + 4, y + r + 4), fill=_hex(K))
        dr.ellipse((x - r, y - r, x + r, y + r), fill=_hex(GOLD_H))
    base = base.resize((S, S), Image.LANCZOS)
    cache = {}
    for a in data["achievements"]:
        icon = a["icon"]
        if icon not in cache:
            cache[icon] = _png(icon, 1200)
        art = cache[icon].copy()
        bbox = art.getbbox()
        art = art.crop(bbox)
        box = int(S * .56)
        art.thumbnail((box, box), Image.LANCZOS)
        img = base.copy()
        img.paste(art, ((S - art.width) // 2, (S - art.height) // 2), art)
        img.save(out / f"{a['id']}.png", optimize=True)
    print(len(data["achievements"]), "badges →", out)


def _event_bg(W, H, seed):
    from PIL import Image, ImageDraw, ImageFilter
    # meadow field: crop the inside of the board (skip the wooden frame) and cover the canvas
    field = _png("bg_field_1", 2400)
    fw, fh = field.size
    field = field.crop((int(fw * .09), int(fh * .11), int(fw * .91), int(fh * .89))).convert("RGB")
    scale = max(W / field.width, H / field.height)
    field = field.resize((math.ceil(field.width * scale), math.ceil(field.height * scale)), Image.LANCZOS)
    x0, y0 = (field.width - W) // 2, (field.height - H) // 2
    img = field.crop((x0, y0, x0 + W, y0 + H))
    img = img.filter(ImageFilter.GaussianBlur(3))
    # warm festive light from the top centre, darker corners/bottom so overlaid text reads
    glow = Image.new("L", (W, H), 0)
    gd = ImageDraw.Draw(glow)
    gd.ellipse((W * .1, -H * .35, W * .9, H * .55), fill=150)
    glow = glow.filter(ImageFilter.GaussianBlur(min(W, H) * .12))
    img.paste(Image.new("RGB", (W, H), _hex("#FFE7A6")), mask=glow)
    shade = Image.new("L", (W, H), 0)
    sd = ImageDraw.Draw(shade)
    for i in range(60):
        t = i / 59
        sd.rectangle((0, int(H * (.55 + .45 * t)), W, H), fill=int(4 * i ** .85))
    img.paste(Image.new("RGB", (W, H), _hex("#1A2233")), mask=shade)
    vig = Image.new("L", (W, H), 255)
    ImageDraw.Draw(vig).ellipse((-W * .15, -H * .15, W * 1.15, H * 1.15), fill=0)
    vig = vig.filter(ImageFilter.GaussianBlur(min(W, H) * .1))
    img.paste(Image.new("RGB", (W, H), _hex("#1A2233")), mask=vig.point(lambda v: v * .55))
    # light rays
    rays = Image.new("L", (W, H), 0)
    rd = ImageDraw.Draw(rays)
    cx, cy = W / 2, -H * .05
    for i in range(14):
        a0 = math.radians(20 + i * 10.5)
        a1 = a0 + math.radians(4)
        L = max(W, H) * 1.3
        rd.polygon([(cx, cy), (cx + L * math.cos(a0), cy + L * math.sin(a0)), (cx + L * math.cos(a1), cy + L * math.sin(a1))], fill=40)
    rays = rays.filter(ImageFilter.GaussianBlur(min(W, H) * .02))
    img.paste(Image.new("RGB", (W, H), (255, 255, 255)), mask=rays)
    return img.convert("RGBA")


def _place(img, name, cx, cy, size, flip=False, shadow=True):
    from PIL import Image, ImageDraw, ImageFilter
    art = _png(name, int(size * 1.1))
    art = art.crop(art.getbbox())
    art.thumbnail((size, size), Image.LANCZOS)
    if flip:
        art = art.transpose(Image.FLIP_LEFT_RIGHT)
    x, y = int(cx - art.width / 2), int(cy - art.height / 2)
    if shadow:
        sh = Image.new("RGBA", img.size, (0, 0, 0, 0))
        ImageDraw.Draw(sh).ellipse((cx - art.width * .38, y + art.height - art.height * .06,
                                    cx + art.width * .38, y + art.height + art.height * .07), fill=(20, 24, 40, 110))
        sh = sh.filter(ImageFilter.GaussianBlur(size * .04))
        img.alpha_composite(sh)
    img.alpha_composite(art, (x, y))


def _sparkles(img, spots):
    for name, cx, cy, s in spots:
        _place(img, name, cx, cy, s, shadow=False)


def event_images():
    out = ROOT / "docs" / "app_event"
    out.mkdir(parents=True, exist_ok=True)

    # ---- card 1920x1080: heroes left, enemies right, centre + bottom third kept quiet
    W, H = 1920, 1080
    img = _event_bg(W, H, 1)
    _sparkles(img, [("fx_sparkle", 760, 120, 90), ("fx_star", 1180, 90, 80), ("fx_sparkle", 1400, 230, 60),
                    ("fx_star", 520, 250, 56), ("fx_sparkle", 960, 60, 50), ("fx_star", 300, 90, 60),
                    ("fx_sparkle", 1650, 80, 70)])
    for name, cx, cy, s, fl in (("unit_dragoon", 380, 360, 360, False), ("unit_storm", 150, 220, 260, False),
                                ("unit_archer", 140, 560, 280, False), ("unit_mage", 600, 520, 250, False),
                                ("unit_sword", 380, 650, 260, False)):
        _place(img, name, cx, cy, s, fl)
    for name, cx, cy, s, fl in (("enemy_knight", 1560, 380, 340, False), ("enemy_wisp", 1790, 210, 240, False),
                                ("enemy_scarab", 1350, 560, 230, True), ("enemy_goldGoblin", 1790, 590, 260, False),
                                ("enemy_bat", 1300, 230, 190, False)):
        _place(img, name, cx, cy, s, fl)
    img.convert("RGB").save(out / "card_1920x1080.png", optimize=True)

    # ---- details 1080x1920: heroes along the top, enemies mid-sides, centre column + bottom third open
    W, H = 1080, 1920
    img = _event_bg(W, H, 2)
    _sparkles(img, [("fx_sparkle", 540, 90, 90), ("fx_star", 860, 150, 70), ("fx_star", 200, 140, 70),
                    ("fx_sparkle", 120, 700, 60), ("fx_sparkle", 960, 760, 60), ("fx_star", 540, 560, 60)])
    for name, cx, cy, s, fl in (("unit_storm", 170, 330, 270, False), ("unit_dragoon", 540, 300, 330, False),
                                ("unit_mage", 900, 340, 260, False), ("unit_archer", 330, 520, 250, False),
                                ("unit_sword", 760, 520, 250, False)):
        _place(img, name, cx, cy, s, fl)
    for name, cx, cy, s, fl in (("enemy_knight", 170, 930, 280, False), ("enemy_wisp", 920, 900, 230, False),
                                ("enemy_scarab", 150, 1170, 200, True), ("enemy_goldGoblin", 930, 1150, 230, False)):
        _place(img, name, cx, cy, s, fl)
    img.convert("RGB").save(out / "details_1080x1920.png", optimize=True)
    print("event images →", out)


if __name__ == "__main__":
    write_svgs()
    if "--svg-only" not in sys.argv:
        render_assets()
        badges()
        event_images()
