import math
from common import *

HELMET = f'''
<path d="M60 20 C52 4 70 -2 80 6 C72 8 68 14 66 20 Z" fill="{RED}"/>
<path d="M28 58 C28 32 44 18 64 18 C84 18 100 32 100 58 L100 70 C100 82 90 92 64 92 C38 92 28 82 28 70 Z" fill="{STEEL}"/>
<path d="M86 26 C96 34 100 46 100 58 L100 70 C100 80 94 88 80 91 C90 80 92 60 86 26 Z" fill="{STEEL_S}" stroke="none"/>
<path d="M28 58 C28 32 44 18 64 18 C84 18 100 32 100 58 L100 70 C100 82 90 92 64 92 C38 92 28 82 28 70 Z" fill="none"/>
<path d="M40 56 C40 50 46 48 64 48 C82 48 88 50 88 56 L88 70 C88 78 80 82 64 82 C48 82 40 78 40 70 Z" fill="{SKIN}" stroke-width="6"/>
<path d="M76 49 C84 50 88 52 88 56 L88 70 C88 76 84 80 76 81 C80 72 80 58 76 49 Z" fill="{SKIN_S}" stroke="none"/>
<path d="M40 56 C40 50 46 48 64 48 C82 48 88 50 88 56 L88 70 C88 78 80 82 64 82 C48 82 40 78 40 70 Z" fill="none" stroke-width="6"/>
<path d="M64 18 L64 46" stroke-width="5"/>
<ellipse cx="54" cy="64" rx="4.5" ry="6" fill="{K}" stroke="none"/>
<ellipse cx="74" cy="64" rx="4.5" ry="6" fill="{K}" stroke="none"/>
<circle cx="55.5" cy="61.5" r="1.8" fill="#fff" stroke="none"/>
<circle cx="75.5" cy="61.5" r="1.8" fill="#fff" stroke="none"/>
<path d="M58 74 Q64 78 70 74" stroke-width="4" fill="none"/>
<path d="M40 34 C44 28 50 24 56 23" stroke="#fff" stroke-width="6" fill="none" opacity=".55"/>
'''

BOW = f'''
<path d="M40 12 C86 26 86 102 40 116" fill="none" stroke-width="26"/>
<path d="M40 12 C86 26 86 102 40 116" fill="none" stroke="{WOOD}" stroke-width="12"/>
<path d="M58 26 C74 44 74 84 58 102" fill="none" stroke="{WOOD_S}" stroke-width="5" transform="translate(4 0)"/>
<path d="M40 12 L40 116" stroke="{PARCH}" stroke-width="4" fill="none"/>
<path d="M18 64 H100" fill="none" stroke-width="18"/>
<path d="M18 64 H100" fill="none" stroke="{WOOD}" stroke-width="6"/>
<path d="M96 50 L122 64 L96 78 Z" fill="{STEEL}"/>
<path d="M12 52 L30 64 L12 76 L20 64 Z" fill="{RED}" stroke-width="7"/>
<circle cx="40" cy="12" r="6" fill="{GOLD}" stroke-width="6"/>
<circle cx="40" cy="116" r="6" fill="{GOLD}" stroke-width="6"/>
'''

ORB = f'''
<path d="M38 116 L48 92 H80 L90 116 Z" fill="{GOLD}"/>
<path d="M70 92 H80 L90 116 H76 Z" fill="{GOLD_S}" stroke="none"/>
<path d="M38 116 L48 92 H80 L90 116 Z" fill="none"/>
<circle cx="64" cy="56" r="40" fill="{PURP_S}"/>
<circle cx="58" cy="50" r="33" fill="{PURP}" stroke="none"/>
<path d="M44 66 C36 50 48 34 64 38 C76 42 76 56 66 58 C58 60 56 52 62 50" fill="none" stroke="#C7AEF5" stroke-width="7"/>
<circle cx="64" cy="56" r="40" fill="none"/>
<path d="M40 40 C44 32 50 28 58 26" stroke="#fff" stroke-width="7" fill="none" opacity=".7"/>
<path d="{twinkle_d(92, 22, 14)}" fill="{GOLD_H}" stroke-width="5"/>
'''


def sym(body, cx, cy, s, sw=9):
    return (f'<g transform="translate({f(cx - 64 * s)} {f(cy - 64 * s)}) scale({s})" stroke-width="{sw}">{body}</g>')


def build():
    d = Doc(vb="0 0 1024 1024", sw=28, prefix="ap")
    d.defs.append('<radialGradient id="bgr" cx="512" cy="480" r="720" gradientUnits="userSpaceOnUse">'
                  '<stop offset="0" stop-color="#1E6A6C"/><stop offset=".55" stop-color="#1A3A48"/>'
                  '<stop offset="1" stop-color="#1A2233"/></radialGradient>')
    d.add('<rect width="1024" height="1024" fill="url(#bgr)" stroke="none"/>')
    # sunburst rays
    rays = []
    for i in range(16):
        a0 = math.radians(i * 22.5 - 5.5)
        a1 = math.radians(i * 22.5 + 5.5)
        R = 900
        rays.append(f"M512 500 L{f(512 + R * math.cos(a0))} {f(500 + R * math.sin(a0))} L{f(512 + R * math.cos(a1))} {f(500 + R * math.sin(a1))} Z")
    d.add(f'<path d="{" ".join(rays)}" fill="#9FEBDF" opacity=".07" stroke="none"/>')
    for r, op in ((470, .07), (380, .08), (300, .1)):
        d.add(f'<circle cx="512" cy="500" r="{r}" fill="#9FEBDF" opacity="{op}" stroke="none"/>')
    # shield
    shield = "M512 92 C640 150 770 160 892 140 V500 C892 730 730 870 512 952 C294 870 132 730 132 500 V140 C254 160 384 150 512 92 Z"
    d.add(f'<path d="{shield}" fill="#000" opacity=".25" stroke="none" transform="translate(0 22)"/>')
    d.shaded(f'path d="{shield}"', GOLD, GOLD_S, dx=-26, dy=-26)
    inner = "M512 150 C624 198 736 208 840 192 V500 C840 700 700 820 512 892 C324 820 184 700 184 500 V192 C288 208 400 198 512 150 Z"
    d.shaded(f'path d="{inner}"', "#2B5F99", "#1E4677", dx=-30, dy=-30, sw=18)
    d.add(f'<path d="M230 240 C300 250 380 240 450 214" stroke="#fff" stroke-width="22" fill="none" opacity=".3"/>')
    # reel window
    d.add('<rect x="166" y="318" width="692" height="372" rx="52" fill="#1A2233"/>')
    for i, x in enumerate((198, 417, 636)):
        w, y0, h = 190, 348, 312
        d.n += 1
        cid = f"reel{i}"
        d.defs.append(f'<clipPath id="{cid}"><rect x="{x}" y="{y0}" width="{w}" height="{h}" rx="26"/></clipPath>')
        d.add(f'<g clip-path="url(#{cid})" stroke="none">'
              f'<rect x="{x}" y="{y0}" width="{w}" height="{h}" fill="{PARCH}"/>'
              f'<rect x="{x}" y="{y0}" width="{w}" height="52" fill="{PARCH_S}"/>'
              f'<rect x="{x}" y="{y0 + h - 52}" width="{w}" height="52" fill="{PARCH_S}"/>'
              f'<rect x="{x + w - 30}" y="{y0}" width="30" height="{h}" fill="#000" opacity=".08"/>'
              f'</g>')
        d.add(f'<rect x="{x}" y="{y0}" width="{w}" height="{h}" rx="26" fill="none" stroke-width="18"/>')
    d.add(f'<g clip-path="url(#reel1)"><circle cx="512" cy="504" r="112" fill="{GOLD_H}" opacity=".6" stroke="none"/></g>')
    d.add('<rect x="417" y="348" width="190" height="312" rx="26" fill="none" stroke-width="34"/>')
    d.add(f'<rect x="417" y="348" width="190" height="312" rx="26" fill="none" stroke="{GOLD}" stroke-width="12"/>')
    d.add(sym(BOW, 293, 504, 1.42))
    d.add(sym(HELMET, 512, 500, 2.3, sw=9))
    d.add(sym(ORB, 731, 504, 1.42))
    d.add('<rect x="166" y="318" width="692" height="372" rx="52" fill="none"/>')
    # crown emblem on top
    d.add(f'<path d="M402 300 L380 196 L450 244 L512 166 L574 244 L644 196 L622 300 Z" fill="{GOLD}" stroke-width="22"/>')
    d.add(f'<path d="M574 244 L644 196 L622 300 H560 Z" fill="{GOLD_S}" stroke="none"/>')
    d.add(f'<path d="M402 300 L380 196 L450 244 L512 166 L574 244 L644 196 L622 300 Z" fill="none" stroke-width="22"/>')
    for x, y in ((380, 194), (512, 162), (644, 194)):
        d.add(f'<circle cx="{x}" cy="{y}" r="18" fill="{GOLD_H}" stroke-width="16"/>')
    d.add(f'<circle cx="512" cy="262" r="20" fill="{RED}" stroke-width="14"/>')
    # gem at bottom point
    gem = "M512 724 L572 774 L512 844 L452 774 Z"
    d.add(f'<path d="{gem}" fill="{TEAL}" stroke-width="22"/>')
    d.add(f'<path d="M512 724 L572 774 L512 844 Z" fill="{TEAL_S}" stroke="none"/>')
    d.add(f'<path d="M452 774 L512 724 L512 774 Z" fill="#7FE0D2" stroke="none"/>')
    d.add(f'<path d="{gem}" fill="none" stroke-width="22"/>')
    # sparkles
    for x, y, r in ((120, 150, 44), (920, 260, 36), (96, 760, 30), (930, 820, 46), (300, 950, 22), (760, 70, 24)):
        d.add(f'<path d="{twinkle_d(x, y, r, .2)}" fill="{GOLD_H}" stroke-width="10"/>')
    (OUT / "app_icon.svg").write_text(d.svg())


if __name__ == "__main__":
    build()
