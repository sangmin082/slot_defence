#!/usr/bin/env python3
"""Emit enemy SVGs for 슬롯디펜스 (style: Art/STYLE.md)."""
import pathlib, sys

OUT = pathlib.Path(__file__).resolve().parents[2] / "Art" / "svg"
INK = "#2A1D2E"
WHITE_HI = 'stroke="#fff" stroke-width="5" stroke-linecap="round" fill="none" opacity=".55"'


class Pic:
    def __init__(self, name):
        self.name = name
        self.parts = []
        self.defs = []
        self.n = 0

    def add(self, s):
        self.parts.append(s)

    def shaded(self, d, base, shade, off=(-8, -7), sw=5, extra=""):
        """base shape + lower-right shadow crescent (no outline) + ink outline."""
        self.n += 1
        cid = f"{self.name[:3]}{self.n}"
        self.defs.append(f'<clipPath id="{cid}"><path d="{d}"/></clipPath>')
        dx, dy = off
        self.add(f'<path d="{d}" fill="{shade}" stroke="none"{extra}/>')
        self.add(f'<path d="{d}" fill="{base}" stroke="none" clip-path="url(#{cid})" transform="translate({dx} {dy})"/>'
                 if False else
                 f'<g clip-path="url(#{cid})"><path d="{d}" fill="{base}" stroke="none" transform="translate({dx} {dy})"/></g>')
        self.add(f'<path d="{d}" fill="none" stroke="{INK}" stroke-width="{sw}"/>')

    def flat(self, d, fill, sw=5, extra=""):
        stroke = f'stroke="{INK}" stroke-width="{sw}"' if sw else 'stroke="none"'
        self.add(f'<path d="{d}" fill="{fill}" {stroke}{extra}/>')

    def line(self, d, color=INK, sw=3, extra=""):
        self.add(f'<path d="{d}" fill="none" stroke="{color}" stroke-width="{sw}"{extra}/>')

    def hi(self, d, sw=5):
        self.add(f'<path d="{d}" stroke="#fff" stroke-width="{sw}" stroke-linecap="round" fill="none" opacity=".55"/>')

    def eye(self, cx, cy, rx=6, ry=6.5, iris="#FFE08A", px=0, py=1, pr=2.8, sw=3):
        self.add(f'<ellipse cx="{cx}" cy="{cy}" rx="{rx}" ry="{ry}" fill="{iris}" stroke="{INK}" stroke-width="{sw}"/>')
        self.add(f'<circle cx="{cx + px}" cy="{cy + py}" r="{pr}" fill="{INK}"/>')

    def raw(self, s):
        self.add(s)

    def write(self):
        body = "\n  ".join(self.parts)
        defs = f"<defs>{''.join(self.defs)}</defs>\n  " if self.defs else ""
        svg = (f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 128 128">\n  {defs}'
               f'<g stroke-linejoin="round" stroke-linecap="round">\n  {body}\n  </g>\n</svg>\n')
        (OUT / f"{self.name}.svg").write_text(svg)


def mirror(d):
    """mirror a path horizontally around x=64 (absolute commands only, numbers in x,y pairs)."""
    import re
    toks = re.findall(r"[A-Za-z]|-?\d*\.?\d+", d)
    i, cmd, xy = 0, None, 0
    res = []
    for t in toks:
        if t[0].isalpha():
            cmd = t
            xy = 0
            res.append(t)
            continue
        v = float(t)
        if cmd in ("H",):
            v = 128 - v
        elif cmd in ("V",):
            pass
        elif cmd == "A":
            # rx ry rot large sweep x y
            idx = xy % 7
            if idx == 4:
                v = 1 - v
            if idx == 5:
                v = 128 - v
            xy += 1
            res.append(fmt(v))
            continue
        else:
            if xy % 2 == 0:
                v = 128 - v
            xy += 1
        res.append(fmt(v))
    return " ".join(res)


def fmt(v):
    return str(int(v)) if v == int(v) else f"{v:g}"


# ---------------------------------------------------------------- palette
SKIN, SKIN_S = "#F2C19B", "#D99A78"
GOLD, GOLD_S, GOLD_H = "#F2B53B", "#C7821F", "#FFE08A"
RED, RED_S = "#E0483E", "#A8302C"
PURP, PURP_S = "#8A5CD6", "#5E3AA0"
GRN, GRN_S = "#7BBE4A", "#4F8A2E"
WOOD, WOOD_S = "#B5733F", "#7E4A25"
PARCH, PARCH_S = "#F4E6C8", "#D9C39A"
STEEL, STEEL_S, STEEL_H = "#C9D3DB", "#8E9BA8", "#F4F7FA"
TEAL, TEAL_S = "#2FA39A", "#1F7069"
BLUE, BLUE_S = "#3E8ED0", "#2B5F99"


def brows(p, l, r, sw=5):
    p.line(l, sw=sw)
    p.line(r, sw=sw)


# ================================================================ normal enemies
def wolf():
    p = Pic("enemy_wolf")
    B, S, L = "#8193AE", "#57667F", "#DCE3EC"
    # tail streaming back (right) — reads "fast"
    p.shaded("M84 108 C98 110 112 100 122 80 C124 98 118 114 102 121 C96 123 88 122 82 119 Z", B, S, (-5, -6))
    p.flat("M110 98 C116 92 120 86 122 80 C123 90 121 98 116 104 Z", L, sw=0)
    p.line("M84 108 C98 110 112 100 122 80 C124 98 118 114 102 121 C96 123 88 122 82 119 Z", sw=5)
    # body
    p.shaded("M40 122 C40 104 50 96 64 96 C78 96 88 104 88 122 Z", B, S, (-8, -4))
    p.flat("M54 122 C54 110 58 104 64 104 C70 104 74 110 74 122 Z", L, sw=3)
    # ears (swept up/out)
    for d, fill in (("M38 52 L22 6 L58 34 Z", B), (mirror("M38 52 L22 6 L58 34 Z"), S)):
        p.flat(d, fill)
    p.flat("M37 42 L28 16 L48 34 Z", "#3E4A5E", sw=0)
    p.flat(mirror("M37 42 L28 16 L48 34 Z"), "#3E4A5E", sw=0)
    # head with spiky cheek ruff
    head = ("M64 28 C82 28 96 38 100 54 L118 62 L102 70 L112 82 L92 84 C86 96 76 102 64 102 "
            "C52 102 42 96 36 84 L16 82 L26 70 L10 62 L28 54 C32 38 46 28 64 28 Z")
    p.shaded(head, B, S, (-9, -8))
    # muzzle
    muz = "M46 78 C46 68 54 62 64 62 C74 62 82 68 82 78 C82 90 74 96 64 96 C54 96 46 90 46 78 Z"
    p.shaded(muz, L, "#B4C0CF", (-4, -4), sw=3)
    p.flat("M56 66 C56 62 72 62 72 66 C72 70 66 74 64 74 C62 74 56 70 56 66 Z", INK, sw=0)
    p.line("M64 74 L64 80")
    p.line("M54 82 Q59 87 64 80 Q69 87 74 82")
    p.flat("M57 84 L59 91 L62 84 Z", "#fff", sw=2)
    p.flat("M71 84 L69 91 L66 84 Z", "#fff", sw=2)
    # eyes
    p.eye(48, 56, 6, 5.5, px=1)
    p.eye(80, 56, 6, 5.5, px=-1)
    brows(p, "M36 46 L56 54", "M92 46 L72 54")
    p.hi("M34 44 C38 38 44 34 52 32")
    p.write()


def orc():
    p = Pic("enemy_orc")
    B, S = "#4E8E72", "#33644F"
    # shoulders / body (leather + pauldron)
    p.shaded("M22 122 C22 102 38 94 64 94 C90 94 106 102 106 122 Z", "#8A5A3A", "#5E3B24", (-10, -4))
    p.shaded("M14 112 C12 98 24 92 36 96 C42 100 42 110 38 118 Z", STEEL, STEEL_S, (-4, -4), extra="")
    p.shaded(mirror("M14 112 C12 98 24 92 36 96 C42 100 42 110 38 118 Z"), STEEL_S, "#6B7785", (-4, -4))
    # ears
    p.flat("M26 58 L8 48 L16 72 Z", B)
    p.flat(mirror("M26 58 L8 48 L16 72 Z"), S)
    # head: big square jaw
    head = ("M28 56 C28 40 42 30 64 30 C86 30 100 40 100 56 L106 82 C106 98 90 108 64 108 "
            "C38 108 22 98 22 82 Z")
    p.shaded(head, B, S, (-10, -8))
    # helmet
    helm = "M24 58 C24 30 42 12 64 12 C86 12 104 30 104 58 C92 52 78 50 64 50 C50 50 36 52 24 58 Z"
    p.shaded(helm, "#7D8B99", "#56616E", (-8, -6))
    p.flat("M58 13 L64 2 L70 13 Z", STEEL)  # spike
    p.flat("M58 48 L64 66 L70 48 Z", "#7D8B99", sw=4)  # nasal guard
    for cx, cy in ((36, 46), (50, 42), (78, 42), (92, 46)):
        p.raw(f'<circle cx="{cx}" cy="{cy}" r="3" fill="{STEEL}" stroke="{INK}" stroke-width="2"/>')
    # eyes under heavy brow
    p.eye(48, 68, 5, 5, iris="#F2655A", px=1, pr=2.4)
    p.eye(80, 68, 5, 5, iris="#F2655A", px=-1, pr=2.4)
    brows(p, "M36 58 L56 64", "M92 58 L72 64", sw=6)
    # nose
    p.line("M58 78 Q64 82 70 78", color=S, sw=3)
    # wide mouth + tusks up
    p.line("M38 90 Q64 100 90 90", sw=4)
    p.flat("M42 92 L40 72 L52 90 Z", PARCH, sw=3)
    p.flat("M86 92 L88 72 L76 90 Z", PARCH, sw=3)
    p.hi("M30 44 C34 32 42 24 52 20")
    p.write()


def bat():
    p = Pic("enemy_bat")
    B, S = PURP, PURP_S
    W, WS = "#6B45B5", "#4A2D85"
    wing = ("M50 56 C40 36 24 26 6 30 C10 42 10 54 6 64 C16 58 24 62 24 72 C30 64 38 66 40 76 "
            "C44 68 50 68 52 72 Z")
    p.flat(wing, W)
    p.flat(mirror(wing), WS)
    for d in ("M48 54 L12 34", "M46 58 L22 62", "M48 62 L36 70"):
        p.line(d, sw=3)
        p.line(mirror(d), sw=3)
    # ears
    p.flat("M46 40 L40 12 L60 32 Z", B)
    p.flat(mirror("M46 40 L40 12 L60 32 Z"), S)
    p.flat("M46 34 L43 20 L54 31 Z", "#C79BEB", sw=0)
    # body
    body = "M64 28 C82 28 92 42 92 60 C92 80 80 94 64 94 C48 94 36 80 36 60 C36 42 46 28 64 28 Z"
    p.shaded(body, B, S, (-8, -6))
    # little feet
    p.flat("M56 94 L54 102 M72 94 L74 102", "none", sw=4)
    p.eye(54, 56, 5.5, 6, px=1)
    p.eye(74, 56, 5.5, 6, px=-1)
    brows(p, "M44 46 L60 52", "M84 46 L68 52")
    p.line("M54 72 Q64 78 74 72", sw=3)
    p.flat("M57 73 L59 80 L62 74 Z", "#fff", sw=2)
    p.flat("M71 73 L69 80 L66 74 Z", "#fff", sw=2)
    p.hi("M44 46 C46 40 50 36 56 34")
    p.write()


def turtle():
    p = Pic("enemy_turtle")
    SK, SKS = "#A9C86A", "#748F3F"
    SH, SHS, SHL = "#5F87B0", "#3F5F84", "#8FB0CF"
    # legs
    for d in ("M40 98 L38 116 C38 120 52 120 52 116 L52 98 Z", "M90 98 L90 116 C90 120 104 120 104 116 L102 98 Z"):
        p.shaded(d, SK, SKS, (-4, -3))
    # tail
    p.flat("M112 84 L124 92 L110 94 Z", SKS)
    # shell dome
    shell = "M30 90 C28 52 48 26 76 26 C104 26 120 52 118 90 Z"
    p.shaded(shell, SH, SHS, (-10, -8))
    # hex plates (lighter, ink 3)
    def hexa(cx, cy, r):
        import math
        pts = [(cx + r * math.cos(math.radians(a)), cy + r * math.sin(math.radians(a))) for a in range(0, 360, 60)]
        return "M" + " L".join(f"{x:.1f} {y:.1f}" for x, y in pts) + " Z"
    p.defs.append(f'<clipPath id="shellclip"><path d="{shell}"/></clipPath>')
    plates = [(75, 56, 13), (52, 72, 11), (98, 72, 11), (75, 82, 9), (60, 40, 8), (91, 40, 8)]
    inner = "".join(f'<path d="{hexa(*h)}" fill="{SHL}" stroke="{INK}" stroke-width="3"/>' for h in plates)
    p.raw(f'<g clip-path="url(#shellclip)">{inner}'
          f'<path d="{hexa(75, 56, 13)}" fill="none"/></g>')
    p.raw(f'<path d="{shell}" fill="none" stroke="{INK}" stroke-width="5"/>')
    # rim band (armored)
    rim = "M24 88 C24 84 28 82 34 82 L114 82 C120 82 124 84 124 88 L124 94 C124 98 120 100 114 100 L34 100 C28 100 24 98 24 94 Z"
    p.shaded(rim, STEEL, STEEL_S, (-6, -3))
    for x in (38, 56, 74, 92, 110):
        p.raw(f'<circle cx="{x}" cy="91" r="2.5" fill="{INK}"/>')
    # head (left), sticking out
    head = "M46 64 C40 50 18 46 8 58 C0 68 2 88 14 94 C26 100 42 96 48 86 Z"
    p.shaded(head, SK, SKS, (-5, -6))
    p.eye(18, 70, 5, 5.5, px=-1, pr=2.5)
    p.eye(34, 70, 4.5, 5.5, px=-1, pr=2.3)
    p.line("M10 60 L22 64", sw=4)
    p.line("M42 60 L30 64", sw=4)
    p.line("M12 84 Q22 90 34 84", sw=3)
    p.hi("M48 40 C54 34 62 30 70 30")
    p.write()


BLOB, BLOB_S, BLOB_L = "#E0569B", "#A8356F", "#F59AC6"


def blob():
    p = Pic("enemy_blob")
    body = ("M64 14 C68 24 74 30 82 34 C102 42 114 62 116 88 C118 102 114 112 104 112 "
            "C100 112 100 118 94 118 C88 118 88 112 82 112 L48 112 C42 112 42 120 34 120 "
            "C26 120 26 112 22 110 C12 106 10 98 12 88 C14 62 26 42 46 34 C54 30 60 24 64 14 Z")
    p.shaded(body, BLOB, BLOB_S, (-10, -9))
    # bubbles inside
    for cx, cy, r in ((92, 92, 5), (100, 78, 3), (30, 96, 3)):
        p.raw(f'<circle cx="{cx}" cy="{cy}" r="{r}" fill="{BLOB_L}" opacity=".8"/>')
    p.eye(50, 70, 7, 8, iris="#fff", px=1, py=2, pr=3.6)
    p.eye(78, 70, 7, 8, iris="#fff", px=-1, py=2, pr=3.6)
    brows(p, "M38 56 L58 62", "M90 56 L70 62")
    p.line("M54 92 Q64 82 74 92", sw=4)
    p.flat("M67 87 L69 94 L72 89 Z", "#fff", sw=2)
    p.raw(f'<ellipse cx="40" cy="84" rx="5" ry="3" fill="#fff" opacity=".35"/>')
    p.raw(f'<ellipse cx="88" cy="84" rx="5" ry="3" fill="#fff" opacity=".35"/>')
    p.hi("M34 58 C38 48 44 42 52 38")
    p.write()


def spore():
    p = Pic("enemy_spore")
    # little bumps
    import math
    nubs = [(64 + 38 * math.cos(math.radians(a)), 74 + 38 * math.sin(math.radians(a)), 8) for a in (-90, -140, -40, 175, 5, 135, 45)]
    for cx, cy, r in [(round(x, 1), round(y, 1), r) for x, y, r in nubs]:
        p.flat(f"M{cx - r} {cy} A{r} {r} 0 1 1 {cx + r} {cy} A{r} {r} 0 1 1 {cx - r} {cy} Z", BLOB_S if cx > 64 else BLOB)
    body = "M64 38 C86 38 100 54 100 76 C100 98 84 110 64 110 C44 110 28 98 28 76 C28 54 42 38 64 38 Z"
    p.shaded(body, BLOB, BLOB_S, (-8, -8))
    p.raw(f'<circle cx="86" cy="94" r="4" fill="{BLOB_L}" opacity=".8"/>')
    p.eye(52, 76, 5, 6, iris="#fff", px=1, py=1.5, pr=3)
    p.eye(76, 76, 5, 6, iris="#fff", px=-1, py=1.5, pr=3)
    brows(p, "M42 64 L58 70", "M86 64 L70 70")
    p.line("M58 94 Q64 90 70 94", sw=3)
    p.hi("M40 64 C42 56 48 50 54 47")
    p.write()


def imp():
    p = Pic("enemy_imp")
    B, S = RED, RED_S
    # pitchfork tail
    p.line("M84 112 C104 116 116 104 110 88 C106 78 112 68 116 62", sw=9)
    p.line("M84 112 C104 116 116 104 110 88 C106 78 112 68 116 62", color=S, sw=3)
    p.flat("M116 50 L108 66 L124 66 Z", S)
    # body
    p.shaded("M42 122 C42 106 50 98 64 98 C78 98 86 106 86 122 Z", B, S, (-7, -4))
    # horns
    p.flat("M42 38 C32 30 28 18 34 6 C40 18 48 24 56 28 Z", PARCH)
    p.flat(mirror("M42 38 C32 30 28 18 34 6 C40 18 48 24 56 28 Z"), PARCH_S)
    # ears
    p.flat("M28 62 L6 54 L24 76 Z", B)
    p.flat(mirror("M28 62 L6 54 L24 76 Z"), S)
    head = "M24 64 C24 40 42 26 64 26 C86 26 104 40 104 64 C104 88 88 102 64 102 C40 102 24 88 24 64 Z"
    p.shaded(head, B, S, (-10, -8))
    p.eye(50, 62, 6, 6.5, px=1)
    p.eye(78, 62, 6, 6.5, px=-1)
    brows(p, "M38 48 L58 56", "M90 48 L70 56")
    # big grin
    p.flat("M44 78 Q64 98 84 78 Q64 86 44 78 Z", INK, sw=3)
    p.flat("M52 81 L55 87 L58 83 Z", "#fff", sw=0)
    p.flat("M76 81 L73 87 L70 83 Z", "#fff", sw=0)
    p.hi("M36 46 C40 38 46 33 53 31")
    p.write()


OGRE, OGRE_S = "#CF9B66", "#9A6A3E"


def ogre():
    p = Pic("enemy_ogre")
    # club behind (right, raised)
    club = "M90 70 L98 16 C100 0 128 2 122 20 L102 76 Z"
    p.raw('<g>')
    p.shaded(club, WOOD, WOOD_S, (-4, -3))
    for cx, cy in ((104, 12), (116, 14), (110, 30), (101, 44)):
        p.flat(f"M{cx-3} {cy} L{cx} {cy-6} L{cx+3} {cy} Z", PARCH, sw=2)
    p.raw('</g>')
    # body: huge shoulders
    body = "M8 122 C8 96 28 84 64 84 C100 84 120 96 120 122 Z"
    p.shaded(body, OGRE, OGRE_S, (-12, -4))
    p.flat("M30 122 C32 108 44 102 64 102 C84 102 96 108 98 122 Z", "#8A6A4A", sw=4)  # loincloth/vest
    p.line("M26 92 L70 122", color=WOOD_S, sw=6)
    # hand on club
    p.shaded("M92 66 C86 66 82 72 84 78 C86 86 96 88 102 82 C106 76 102 66 92 66 Z", OGRE, OGRE_S, (-3, -3))
    # ears
    p.flat("M28 56 C18 50 12 58 16 66 C20 72 26 72 30 68 Z", OGRE)
    p.flat(mirror("M28 56 C18 50 12 58 16 66 C20 72 26 72 30 68 Z"), OGRE_S)
    head = ("M30 50 C30 30 44 20 64 20 C84 20 98 30 98 50 L100 74 C100 92 86 100 64 100 "
            "C42 100 28 92 28 74 Z")
    p.shaded(head, OGRE, OGRE_S, (-10, -8))
    # heavy brow ridge
    brows(p, "M36 50 L58 58", "M92 50 L70 58", sw=8)
    p.eye(48, 64, 4.5, 4.5, iris="#FFE08A", px=1, pr=2.2)
    p.eye(80, 64, 4.5, 4.5, iris="#FFE08A", px=-1, pr=2.2)
    # scar over right eye
    p.line("M74 50 L88 76", color="#B8475A", sw=4)
    p.line("M77 58 L84 56 M80 66 L87 64", color="#B8475A", sw=2)
    # nose
    p.flat("M58 70 C58 66 70 66 70 70 C70 76 58 76 58 70 Z", OGRE_S, sw=3)
    # underbite with one tooth
    p.flat("M44 84 C52 92 76 92 84 84 C76 88 52 88 44 84 Z", INK, sw=4)
    p.flat("M60 88 L62 76 L68 88 Z", PARCH, sw=3)
    p.hi("M38 40 C40 32 46 26 54 24")
    p.write()


# ================================================================ bosses
def crown(p, x0, y0, w, h, n=3, jewel=RED):
    """gold crown, base at y0+h."""
    step = w / (2 * n)
    pts = [f"M{x0} {y0 + h}", f"L{x0} {y0 + h * 0.3}"]
    for i in range(n):
        pts.append(f"L{x0 + step * (2 * i + 1):.1f} {y0}")
        pts.append(f"L{x0 + step * (2 * i + 2):.1f} {y0 + h * 0.35 if i < n - 1 else y0 + h * 0.3}")
    pts.append(f"L{x0 + w} {y0 + h} Z")
    d = " ".join(pts)
    p.shaded(d, GOLD, GOLD_S, (-5, -4))
    for i in range(n):
        cx = x0 + step * (2 * i + 1)
        p.raw(f'<circle cx="{cx:.1f}" cy="{y0}" r="3.5" fill="{GOLD_H}" stroke="{INK}" stroke-width="3"/>')
    p.raw(f'<circle cx="{x0 + w / 2:.1f}" cy="{y0 + h * 0.68:.1f}" r="4" fill="{jewel}" stroke="{INK}" stroke-width="2.5"/>')


def boss_ogre_king():
    p = Pic("enemy_bossOgreKing")
    K, KS = "#D79A5E", "#A06A38"
    CAPE, CAPE_S = "#7A3FB8", "#52297F"
    # cape behind
    cape = "M4 122 C6 98 14 74 30 66 L98 66 C114 74 122 98 124 122 Z"
    p.shaded(cape, CAPE, CAPE_S, (-14, -4))
    # body
    body = "M18 122 C18 98 36 86 64 86 C92 86 110 98 110 122 Z"
    p.shaded(body, K, KS, (-12, -4))
    # ermine collar
    collar = "M22 96 C36 84 92 84 106 96 C100 104 28 104 22 96 Z"
    p.flat(collar, PARCH, sw=4)
    for x in (40, 56, 72, 88):
        p.raw(f'<path d="M{x} 93 l0 5" stroke="{INK}" stroke-width="3"/>')
    # belt w buckle
    p.flat("M26 110 L102 110 L104 122 L24 122 Z", WOOD_S, sw=4)
    p.flat("M56 108 L72 108 L72 122 L56 122 Z", GOLD, sw=4)
    # ears
    p.flat("M20 52 C8 46 2 56 8 64 C12 70 20 70 24 66 Z", K)
    p.flat(mirror("M20 52 C8 46 2 56 8 64 C12 70 20 70 24 66 Z"), KS)
    head = ("M22 50 C22 32 40 26 64 26 C88 26 106 32 106 50 L108 72 C108 88 90 96 64 96 "
            "C38 96 20 88 20 72 Z")
    p.shaded(head, K, KS, (-11, -8))
    # crown
    crown(p, 34, 6, 60, 26, 3, jewel=RED)
    # brow
    brows(p, "M34 46 L58 54", "M94 46 L70 54", sw=8)
    p.eye(48, 58, 5, 5, px=1, pr=2.5)
    p.eye(80, 58, 5, 5, px=-1, pr=2.5)
    # nose
    p.flat("M56 64 C56 58 72 58 72 64 C72 72 56 72 56 64 Z", KS, sw=3)
    # mustache
    p.flat("M64 72 C56 68 42 70 34 80 C44 78 54 80 64 76 C74 80 84 78 94 80 C86 70 72 68 64 72 Z", "#6B4426", sw=3)
    # mouth + tusks
    p.line("M46 84 Q64 92 82 84", sw=4)
    p.flat("M46 86 L42 72 L54 86 Z", PARCH, sw=3)
    p.flat("M82 86 L86 72 L74 86 Z", PARCH, sw=3)
    p.hi("M30 40 C32 34 38 30 44 28")
    p.write()


def boss_demon():
    p = Pic("enemy_bossDemon")
    B, S = RED, RED_S
    H, HS = PARCH, PARCH_S
    # big curved horns
    hornL = "M36 42 C20 40 8 28 7 8 C16 20 24 24 38 24 C44 26 48 32 46 38 Z"
    p.shaded(hornL, H, HS, (-4, -4))
    p.shaded(mirror(hornL), HS, "#B8A276", (-4, -4))

    # shoulders with dark armor
    body = "M10 122 C10 98 30 86 64 86 C98 86 118 98 118 122 Z"
    p.shaded(body, "#4A3550", "#2F2238", (-12, -4))
    pau = "M6 112 C2 96 14 84 30 86 L40 100 C34 108 24 114 6 112 Z"
    p.shaded(pau, "#5D4466", "#3A2A44", (-4, -4))
    p.shaded(mirror(pau), "#3A2A44", "#2F2238", (-4, -4))
    p.flat("M14 90 L8 78 L20 86 Z", H, sw=3)
    p.flat(mirror("M14 90 L8 78 L20 86 Z"), HS, sw=3)
    # gold chest gem
    p.flat("M64 96 L72 106 L64 116 L56 106 Z", GOLD, sw=4)
    # ears
    p.flat("M26 56 L4 48 L22 72 Z", B)
    p.flat(mirror("M26 56 L4 48 L22 72 Z"), S)
    head = "M24 58 C24 34 42 22 64 22 C86 22 104 34 104 58 C104 84 88 100 64 100 C40 100 24 84 24 58 Z"
    p.shaded(head, B, S, (-11, -9))
    # glowing eyes
    for cx in (48, 80):
        p.raw(f'<ellipse cx="{cx}" cy="58" rx="13" ry="11" fill="{GOLD}" opacity=".35"/>')
    p.flat("M38 54 L58 60 C58 66 50 68 44 66 C40 64 38 60 38 54 Z", GOLD_H, sw=3)
    p.flat(mirror("M38 54 L58 60 C58 66 50 68 44 66 C40 64 38 60 38 54 Z"), GOLD_H, sw=3)
    p.raw('<ellipse cx="50" cy="62" rx="1.8" ry="3" fill="#2A1D2E"/>')
    p.raw('<ellipse cx="78" cy="62" rx="1.8" ry="3" fill="#2A1D2E"/>')
    brows(p, "M34 44 L58 54", "M94 44 L70 54", sw=6)
    # grin w fangs
    p.flat("M42 76 Q64 94 86 76 Q64 84 42 76 Z", INK, sw=3)
    p.flat("M50 79 L53 87 L57 81 Z", "#fff", sw=0)
    p.flat("M78 79 L75 87 L71 81 Z", "#fff", sw=0)
    # goatee
    p.flat("M56 96 L64 110 L72 96 Z", "#2A1D2E", sw=3)
    p.hi("M34 44 C36 36 42 30 50 27")
    p.write()


def boss_wyvern():
    p = Pic("enemy_bossWyvern")
    B, S, L = TEAL, TEAL_S, "#F2D98A"
    M, MS = "#5FC4B8", "#3A9A8F"
    wing = ("M44 66 C34 44 20 26 4 18 C6 36 4 56 6 74 C12 68 18 70 20 78 C26 72 32 74 34 82 "
            "C38 76 44 76 46 80 Z")
    p.flat(wing, M)
    p.flat(mirror(wing), MS)
    for d in ("M44 66 L6 20", "M44 70 L14 72", "M45 74 L28 80"):
        p.line(d, sw=3)
        p.line(mirror(d), sw=3)
    p.flat("M4 18 L2 8 L12 16 Z", PARCH, sw=3)
    p.flat(mirror("M4 18 L2 8 L12 16 Z"), PARCH_S, sw=3)
    # tail curling at bottom
    p.flat("M76 112 C96 122 112 116 116 104 L124 110 L118 96 L108 102 C104 110 92 110 82 104 Z", S)
    # body
    body = "M40 122 C36 100 44 80 64 80 C84 80 92 100 88 122 Z"
    p.shaded(body, B, S, (-9, -4))
    p.flat("M52 122 C50 106 54 92 64 92 C74 92 78 106 76 122 Z", L, sw=3)
    for y in (100, 108, 116):
        p.line(f"M54 {y} L74 {y}", sw=2)
    # legs
    p.shaded("M38 108 C32 112 30 120 34 122 L50 122 C48 116 46 112 38 108 Z", B, S, (-3, -2))
    p.shaded(mirror("M38 108 C32 112 30 120 34 122 L50 122 C48 116 46 112 38 108 Z"), S, "#174F4A", (-3, -2))
    # horns
    p.flat("M46 30 C40 20 40 10 44 2 C50 12 56 18 58 24 Z", PARCH)
    p.flat(mirror("M46 30 C40 20 40 10 44 2 C50 12 56 18 58 24 Z"), PARCH_S)
    # head + snout
    head = ("M64 18 C82 18 94 30 94 46 C94 54 92 58 88 62 C90 72 82 86 64 86 C46 86 38 72 40 62 "
            "C36 58 34 54 34 46 C34 30 46 18 64 18 Z")
    p.shaded(head, B, S, (-9, -7))
    # snout plate
    p.line("M56 62 L59 66 M72 62 L69 66", sw=3)
    p.line("M46 74 Q64 84 82 74", sw=4)
    p.flat("M52 77 L54 84 L57 78 Z", "#fff", sw=2)
    p.flat("M76 77 L74 84 L71 78 Z", "#fff", sw=2)
    # crest spikes
    p.flat("M58 18 L64 6 L70 18 Z", "#F2B53B", sw=4)
    p.eye(48, 44, 5.5, 6, iris="#FFE08A", px=1)
    p.eye(80, 44, 5.5, 6, iris="#FFE08A", px=-1)
    brows(p, "M38 34 L56 40", "M90 34 L72 40", sw=5)
    p.hi("M42 30 C46 26 50 23 56 21")
    p.write()


def boss_golem():
    p = Pic("enemy_bossGolem")
    B, S, L = "#9CA1AA", "#686E79", "#C3C7CE"
    RUNE = "#6FF0E6"
    # arms (boulder fists)
    arm = "M22 60 C8 62 2 80 6 98 C8 112 22 118 32 110 L36 70 Z"
    p.shaded(arm, B, S, (-5, -5))
    p.shaded(mirror(arm), S, "#4C515B", (-5, -5))
    # body block
    body = "M28 50 L100 50 L110 72 L106 120 L22 120 L18 72 Z"
    p.shaded(body, B, S, (-12, -8))
    # shield-like chest slab
    slab = "M40 60 L88 60 L92 86 L64 108 L36 86 Z"
    p.shaded(slab, L, B, (-6, -5), sw=4)
    # runes (glow + core)
    runes = "M64 66 L64 98 M52 74 L64 82 L76 74 M50 88 L58 92 M78 88 L70 92"
    p.line(runes, color=RUNE, sw=9, extra=' opacity=".35"')
    p.line(runes, color=RUNE, sw=3)
    # cracks on body
    cracks = "M24 92 L32 98 L28 108 M104 82 L96 90 L100 100"
    p.line(cracks, color=RUNE, sw=7, extra=' opacity=".35"')
    p.line(cracks, color=RUNE, sw=2.5)
    # head (small, sunk between shoulders)
    head = "M44 18 L56 8 L76 9 L86 20 L89 46 L80 56 L48 56 L39 46 Z"
    p.shaded(head, B, S, (-8, -6))
    # brow slab
    p.flat("M41 28 L87 28 L86 36 L42 36 Z", S, sw=4)
    for cx in (54, 74):
        p.raw(f'<ellipse cx="{cx}" cy="43" rx="8" ry="6" fill="{RUNE}" opacity=".35"/>')
        p.raw(f'<ellipse cx="{cx}" cy="43" rx="4.5" ry="3.5" fill="{RUNE}" stroke="{INK}" stroke-width="3"/>')
    brows(p, "M46 34 L60 40", "M82 34 L68 40")
    # moss tufts
    p.flat("M50 12 C52 6 60 4 66 8 C60 10 54 12 50 12 Z", GRN, sw=3)
    p.flat("M96 52 C102 48 108 52 108 58 C104 56 100 56 96 52 Z", GRN, sw=3)
    p.hi("M50 16 L57 12")
    p.line("M96 62 L102 66 M28 76 L34 80 M86 108 L94 110", color=S, sw=3)
    p.hi("M32 56 L52 56")
    p.write()


def boss_kraken():
    p = Pic("enemy_bossKraken")
    B, S = "#A257C9", "#6F3592"
    SUCK = "#F2B4D8"
    # tentacles: thick curling strokes outlined (ink under, colour over)
    tents = [
        ("M44 78 C30 86 14 82 10 66 C8 58 14 52 20 56", B),
        ("M48 86 C40 104 22 114 10 108", B),
        ("M56 90 C54 108 46 118 34 120", B),
        (mirror("M56 90 C54 108 46 118 34 120"), S),
        (mirror("M48 86 C40 104 22 114 10 108"), S),
        (mirror("M44 78 C30 86 14 82 10 66 C8 58 14 52 20 56"), S),
        ("M64 90 C64 104 66 114 72 122", B),
    ]
    for d, c in tents:
        p.line(d, sw=17)
        p.line(d, color=c, sw=9)
    for cx, cy in ((18, 74), (28, 106), (44, 116), (100, 106), (110, 74), (84, 116)):
        p.raw(f'<circle cx="{cx}" cy="{cy}" r="2.6" fill="{SUCK}"/>')
    # mantle
    head = ("M64 18 C92 18 108 36 108 60 C108 80 94 92 64 92 C34 92 20 80 20 60 C20 36 36 18 64 18 Z")
    p.shaded(head, B, S, (-12, -9))
    for cx, cy, r in ((40, 36, 4), (88, 40, 5), (96, 60, 3), (32, 58, 3)):
        p.raw(f'<circle cx="{cx}" cy="{cy}" r="{r}" fill="{SUCK}" opacity=".85"/>')
    # small tilted crown
    p.raw('<g transform="rotate(-12 64 20)">')
    crown(p, 48, 9, 32, 18, 3, jewel="#3E8ED0")
    p.raw('</g>')
    p.eye(48, 62, 8, 9, iris="#FFE08A", px=1, py=1, pr=4)
    p.eye(80, 62, 8, 9, iris="#FFE08A", px=-1, py=1, pr=4)
    brows(p, "M34 46 L58 54", "M94 46 L70 54", sw=6)
    p.line("M56 80 Q64 76 72 80", sw=4)
    p.hi("M32 44 C36 34 44 26 54 23")
    p.write()


def boss_troll():
    p = Pic("enemy_bossTroll")
    B, S = "#7FA08C", "#557562"
    MOSS, MOSS_S = GRN, GRN_S
    GLOW = "#B6F27A"
    # regen aura
    p.raw(f'<ellipse cx="64" cy="70" rx="60" ry="56" fill="none" stroke="{GLOW}" stroke-width="4" opacity=".45" stroke-dasharray="10 12"/>')
    # log club (left, raised)
    log = "M8 74 L28 6 C30 0 44 4 42 10 L24 80 Z"
    p.shaded(log, WOOD, WOOD_S, (-4, -3))
    p.raw(f'<ellipse cx="35" cy="7" rx="7" ry="4" fill="{PARCH_S}" stroke="{INK}" stroke-width="3" transform="rotate(16 35 7)"/>')
    p.line("M30 30 L36 32 M24 52 L30 54", color=WOOD_S, sw=3)
    p.flat("M38 20 C44 18 46 22 44 26 Z", MOSS, sw=3)
    # body
    body = "M10 122 C10 96 30 84 64 84 C98 84 118 96 118 122 Z"
    p.shaded(body, B, S, (-12, -4))
    p.flat("M14 100 C20 90 34 86 40 92 C34 96 24 98 14 100 Z", MOSS, sw=3)
    p.flat(mirror("M14 100 C20 90 34 86 40 92 C34 96 24 98 14 100 Z"), MOSS_S, sw=3)
    p.flat("M38 122 C40 112 50 106 64 106 C78 106 88 112 90 122 Z", WOOD_S, sw=4)
    # hand gripping log
    p.shaded("M16 64 C8 66 6 76 10 82 C16 88 26 86 28 78 C30 70 24 62 16 64 Z", B, S, (-3, -3))
    # ears
    p.flat("M28 52 L8 40 L22 66 Z", B)
    p.flat(mirror("M28 52 L8 40 L22 66 Z"), S)
    head = ("M30 48 C30 28 44 18 64 18 C84 18 98 28 98 48 L102 76 C102 92 86 100 64 100 "
            "C42 100 26 92 26 76 Z")
    p.shaded(head, B, S, (-10, -8))
    # mossy hair cap
    p.flat("M28 50 C26 26 44 12 64 12 C84 12 102 26 100 50 L96 42 L92 50 L86 36 L80 44 L74 34 L68 42 L62 32 L56 42 L50 34 L44 44 L38 36 L34 48 Z", MOSS)
    p.flat("M84 16 C96 24 102 36 100 50 L96 42 L92 50 L86 36 C88 30 88 22 84 16 Z", MOSS_S, sw=0)
    p.flat("M28 50 C26 26 44 12 64 12 C84 12 102 26 100 50 L96 42 L92 50 L86 36 L80 44 L74 34 L68 42 L62 32 L56 42 L50 34 L44 44 L38 36 L34 48 Z", "none")
    p.eye(48, 56, 4.5, 5, iris="#FFE08A", px=1, pr=2.3)
    p.eye(80, 56, 4.5, 5, iris="#FFE08A", px=-1, pr=2.3)
    brows(p, "M38 46 L56 52", "M90 46 L72 52")
    # long droopy nose
    p.shaded("M58 56 C58 52 70 52 70 56 L74 74 C74 80 54 80 54 74 Z", B, S, (-3, -3), sw=4)
    # underbite + tusks
    p.flat("M42 86 C52 92 76 92 86 86 C76 84 52 84 42 86 Z", INK, sw=4)
    p.flat("M48 88 L46 76 L56 88 Z", PARCH, sw=3)
    p.flat("M80 88 L82 76 L72 88 Z", PARCH, sw=3)
    # regen sparkles
    def spark(cx, cy, r):
        return (f"M{cx} {cy - r} Q{cx} {cy} {cx + r} {cy} Q{cx} {cy} {cx} {cy + r} "
                f"Q{cx} {cy} {cx - r} {cy} Q{cx} {cy} {cx} {cy - r} Z")
    for cx, cy, r in ((112, 30, 8), (100, 10, 5), (118, 56, 4)):
        p.flat(spark(cx, cy, r), GLOW, sw=2.5)
    p.hi("M36 52 C36 58 36 62 38 66")
    p.write()


def boss_lich():
    p = Pic("enemy_bossLich")
    R, RS = "#4B3878", "#2F2252"
    SOUL, SOUL_L = "#B48CFF", "#EBDDFF"
    BONE, BONE_S = PARCH, PARCH_S
    # floating shadow
    p.raw('<ellipse cx="64" cy="122" rx="28" ry="4" fill="#2A1D2E" opacity=".35"/>')
    # robe with tattered hem
    robe = ("M30 52 C24 70 18 92 14 110 L26 104 L32 114 L44 106 L54 116 L64 108 L74 116 L84 106 "
            "L96 114 L102 104 L114 110 C110 92 104 70 98 52 Z")
    p.shaded(robe, R, RS, (-12, -4))
    # gold trim / clasp
    p.line("M64 64 L64 106", color=GOLD, sw=4)
    # sleeves + bony hands holding soul flames
    def flame(cx, by, h):
        return (f"M{cx} {by} C{cx - h * .5} {by} {cx - h * .55} {by - h * .45} {cx - h * .3} {by - h * .7} "
                f"C{cx - h * .2} {by - h * .55} {cx - h * .1} {by - h * .6} {cx - h * .1} {by - h * .8} "
                f"C{cx + h * .1} {by - h * .7} {cx} {by - h * .9} {cx + h * .05} {by - h} "
                f"C{cx + h * .3} {by - h * .7} {cx + h * .55} {by - h * .45} {cx + h * .45} {by - h * .25} "
                f"C{cx + h * .4} {by - h * .05} {cx + h * .2} {by} {cx} {by} Z")
    for cx, sleeve, flip in ((18, "M34 60 C24 68 18 78 16 88 L32 90 C34 80 38 74 42 70 Z", False),):
        pass
    sleeve = "M36 58 C24 66 16 78 14 90 L32 92 C34 82 38 74 44 70 Z"
    p.shaded(sleeve, R, RS, (-4, -4))
    p.shaded(mirror(sleeve), RS, "#21183D", (-4, -4))
    for cx in (22, 106):
        p.raw(f'<circle cx="{cx}" cy="92" r="5" fill="{BONE}" stroke="{INK}" stroke-width="3"/>')
        p.raw(f'<ellipse cx="{cx}" cy="76" rx="16" ry="18" fill="{SOUL}" opacity=".3"/>')
        p.flat(flame(cx, 90, 30), SOUL, sw=4)
        p.flat(flame(cx, 88, 16), SOUL_L, sw=0)
    # hood
    hood = ("M64 12 C88 12 104 30 104 54 C104 64 100 70 94 72 L34 72 C28 70 24 64 24 54 "
            "C24 30 40 12 64 12 Z")
    p.shaded(hood, R, RS, (-10, -6))
    # dark hood opening
    p.flat("M64 26 C80 26 90 38 90 54 C90 64 84 70 64 70 C44 70 38 64 38 54 C38 38 48 26 64 26 Z", "#1C1428", sw=3)
    # skull
    skull = "M64 32 C78 32 86 42 86 54 C86 60 82 64 78 66 L78 72 L50 72 L50 66 C46 64 42 60 42 54 C42 42 50 32 64 32 Z"
    p.shaded(skull, BONE, BONE_S, (-6, -5), sw=4)
    # glowing eye sockets
    for cx in (55, 73):
        p.raw(f'<ellipse cx="{cx}" cy="53" rx="9" ry="8" fill="{SOUL}" opacity=".4"/>')
    p.flat("M48 50 C48 46 52 45 56 47 L61 50 C61 56 58 59 54 59 C50 59 48 56 48 50 Z", INK, sw=0)
    p.flat(mirror("M48 50 C48 46 52 45 56 47 L61 50 C61 56 58 59 54 59 C50 59 48 56 48 50 Z"), INK, sw=0)
    p.raw(f'<circle cx="55" cy="53" r="2.6" fill="{SOUL_L}"/><circle cx="73" cy="53" r="2.6" fill="{SOUL_L}"/>')
    p.flat("M62 60 L64 64 L66 60 Z", INK, sw=0)
    for x in (56, 61, 66, 71):
        p.line(f"M{x + 1} 66 L{x + 1} 72", sw=2)
    # crown on hood
    crown(p, 42, 0, 44, 22, 3, jewel="#8A5CD6")
    p.hi("M34 40 C38 30 44 24 52 20")
    p.write()


def gold_goblin():
    """황금 고블린: 고블린을 금빛으로 칠하고 보물 자루와 반짝임을 더한다 (동전 그림 없음)."""
    src = (OUT / "enemy_goblin.svg").read_text()
    src = (src.replace("#7BBE4A", "#FFD45E").replace("#4F8A2E", "#D99A1E")
              .replace("#B5733F", "#8A5CD6").replace("#7E4A25", "#5E3AA0"))
    head, tail = src.split("<g ", 1)
    sack = (
        '<g stroke="#2A1D2E" stroke-width="5" stroke-linejoin="round" stroke-linecap="round">'
        # 등에 멘 보물 자루
        '<path d="M92 118 C84 104 88 88 100 84 L106 78 L114 84 C126 92 128 108 120 120 Z" fill="#C98A4B"/>'
        '<path d="M114 90 C124 98 126 110 120 120 L108 120 C116 110 118 100 114 90 Z" fill="#9A6230" stroke="none"/>'
        '<path d="M92 118 C84 104 88 88 100 84 L106 78 L114 84 C126 92 128 108 120 120 Z" fill="none"/>'
        '<path d="M99 84 Q107 89 115 84" fill="none" stroke-width="4"/>'
        '<path d="M100 98 L106 92 L112 98 L106 104 Z" fill="#FFE08A" stroke-width="3"/>'
        '</g>')
    sparkle = ('<path d="M{x} {y0} Q{x1} {y1} {x2} {y} Q{x1} {y3} {x} {y4} Q{xm} {y3} {xn} {y} Q{xm} {y1} {x} {y0} Z" '
               'fill="#FFF6C8" stroke="#C7821F" stroke-width="2.5" stroke-linejoin="round"/>')
    stars = ""
    for x, y, r in ((18, 24, 9), (112, 18, 7), (12, 96, 6)):
        stars += sparkle.format(x=x, y=y, y0=y - r, y4=y + r, x1=x + r * .25, x2=x + r, y1=y - r * .25,
                                y3=y + r * .25, xm=x - r * .25, xn=x - r)
    crown = ('<path d="M48 30 L46 14 L56 22 L64 10 L72 22 L82 14 L80 30 Z" fill="#FFE08A" stroke="#2A1D2E" '
             'stroke-width="4" stroke-linejoin="round"/>'
             '<circle cx="64" cy="24" r="3" fill="#E0483E" stroke="#2A1D2E" stroke-width="2"/>')
    body = "<g " + tail
    out = head + sack + body.replace("</svg>", crown + stars + "</svg>")
    (OUT / "enemy_goldGoblin.svg").write_text(out)


ALL = [gold_goblin, wolf, orc, bat, turtle, blob, spore, imp, ogre, boss_ogre_king, boss_demon, boss_wyvern,
       boss_golem, boss_kraken, boss_troll, boss_lich]

if __name__ == "__main__":
    for f in ALL:
        f()
    print("ok", len(ALL))
