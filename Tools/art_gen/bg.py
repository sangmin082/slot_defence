"""Battlefield backgrounds bg_field_1..10 (viewBox 0 0 360 300 = game coordinates)."""
import math, random
from common import OUT, K, f

PX0, PY0, PX1, PY1, PR = 18, 18, 342, 282, 10   # path centerline
ROAD_W = 26
GX, GY, CELL, COLS, ROWS = 42, 81, 46, 6, 3
SLAB = (37, 76, 323, 224)  # slab rect x0,y0,x1,y1

THEMES = {
    1: dict(ground="#86BC5E", g2="#7AB052", g3="#93C76A", road="#D9B47E", edge="#B38A57",
            slab="#8C8270", tile="#CFC7B6", hi="#E9E3D4", sh="#A39A88", deco="meadow"),
    2: dict(ground="#55804B", g2="#4B7442", g3="#5E8A54", road="#A58260", edge="#7C5E42",
            slab="#5A5044", tile="#ABA390", hi="#C8C1AF", sh="#827A69", deco="forest"),
    3: dict(ground="#D7A46C", g2="#CC9760", g3="#DFB07A", road="#EBCB98", edge="#C49A64",
            slab="#A06B48", tile="#E2BA8A", hi="#F2D4AA", sh="#BA8C60", deco="canyon"),
    4: dict(ground="#5A647C", g2="#505972", g3="#646E86", road="#858DA0", edge="#646C82",
            slab="#3E4558", tile="#9CA4B6", hi="#BAC1CF", sh="#767E92", deco="cave"),
    5: dict(ground="#A09E94", g2="#95938A", g3="#AAA89E", road="#CFC3A6", edge="#A3967A",
            slab="#6A6A72", tile="#B8BAC0", hi="#D6D8DC", sh="#8C8E96", deco="fortress"),
    6: dict(ground="#71875A", g2="#657B50", g3="#7C9264", road="#93805E", edge="#6E5E44",
            slab="#575842", tile="#A2A486", hi="#BCBEA2", sh="#7C7E64", deco="swamp"),
    7: dict(ground="#9CA0A8", g2="#90949D", g3="#A8ACB3", road="#BCB2A0", edge="#918878",
            slab="#62666F", tile="#C2C6CD", hi="#DEE1E6", sh="#959AA2", deco="mountain"),
    8: dict(ground="#7A6890", g2="#705E86", g3="#84729A", road="#A190B4", edge="#79688E",
            slab="#4B3F63", tile="#AA9AC0", hi="#C5B8D8", sh="#7F7098", deco="temple"),
    9: dict(ground="#A9B460", g2="#9DA855", g3="#B4BE6E", road="#AE9F80", edge="#85775E",
            slab="#5C604E", tile="#B9B79F", hi="#D2D0BA", sh="#8D8B74", deco="storm"),
    10: dict(ground="#553840", g2="#4C3138", g3="#5E4048", road="#755D5F", edge="#523F42",
             slab="#2F2228", tile="#8A6F73", hi="#A88C90", sh="#644E52", deco="demon"),
}


def dist_path(x, y):
    """distance from the road centerline (rect boundary)."""
    if PX0 <= x <= PX1 and PY0 <= y <= PY1:
        return min(x - PX0, PX1 - x, y - PY0, PY1 - y)
    dx = max(PX0 - x, 0, x - PX1)
    dy = max(PY0 - y, 0, y - PY1)
    return math.hypot(dx, dy)


SPOTS = [(GX + c * CELL + 23, GY + r * CELL + 23 + 15) for r in range(ROWS) for c in range(COLS)]


def free(x, y, r):
    if dist_path(x, y) < ROAD_W / 2 + 2 + r:
        return False
    # keep clear of where units stand (their body rises ~40px above the feet)
    for sx, sy in SPOTS:
        if abs(x - sx) < 17 + r and sy - 42 - r < y < sy + 7 + r:
            return False
    return True


def scatter(rnd, n, r, tries=4000, inside=True):
    pts = []
    for _ in range(tries):
        if len(pts) >= n:
            break
        x, y = rnd.uniform(0, 360), rnd.uniform(0, 300)
        if inside and not (PX0 < x < PX1 and PY0 < y < PY1):
            continue
        if not free(x, y, r):
            continue
        if any(math.hypot(x - a, y - b) < r * 2.2 for a, b in pts):
            continue
        pts.append((x, y))
    return pts


def blob_d(cx, cy, rx, ry, rnd, n=9, j=.18):
    pts = []
    for i in range(n):
        a = 2 * math.pi * i / n
        k = 1 + rnd.uniform(-j, j)
        pts.append((cx + rx * k * math.cos(a), cy + ry * k * math.sin(a)))
    # smooth closed curve via midpoints quadratic
    s = ""
    m = [((pts[i][0] + pts[(i + 1) % n][0]) / 2, (pts[i][1] + pts[(i + 1) % n][1]) / 2) for i in range(n)]
    s = f"M{f(m[-1][0])} {f(m[-1][1])}"
    for i in range(n):
        s += f" Q{f(pts[i][0])} {f(pts[i][1])} {f(m[i][0])} {f(m[i][1])}"
    return s + " Z"


# ---------- decoration primitives (no ink, low contrast) ----------

def tuft(x, y, s, c):
    return (f'<path d="M{f(x - 4 * s)} {f(y)} L{f(x - 5 * s)} {f(y - 6 * s)} M{f(x)} {f(y)} L{f(x)} {f(y - 8 * s)} '
            f'M{f(x + 4 * s)} {f(y)} L{f(x + 5.5 * s)} {f(y - 6 * s)}" stroke="{c}" stroke-width="{f(1.8 * s)}" '
            f'stroke-linecap="round" fill="none"/>')


def flower(x, y, s, petal, center):
    out = []
    for i in range(5):
        a = 2 * math.pi * i / 5
        out.append(f'<circle cx="{f(x + 2.2 * s * math.cos(a))}" cy="{f(y + 2.2 * s * math.sin(a))}" r="{f(1.6 * s)}" fill="{petal}"/>')
    out.append(f'<circle cx="{f(x)}" cy="{f(y)}" r="{f(1.3 * s)}" fill="{center}"/>')
    return "".join(out)


def pine(x, y, s, c1, c2):
    d1 = f"M{f(x)} {f(y - 14 * s)} L{f(x + 7 * s)} {f(y - 3 * s)} H{f(x - 7 * s)} Z"
    d2 = f"M{f(x)} {f(y - 9 * s)} L{f(x + 9 * s)} {f(y + 4 * s)} H{f(x - 9 * s)} Z"
    d3 = f"M{f(x)} {f(y - 9 * s)} L{f(x + 9 * s)} {f(y + 4 * s)} H{f(x)} Z"
    return (f'<ellipse cx="{f(x + 2 * s)}" cy="{f(y + 5 * s)}" rx="{f(9 * s)}" ry="{f(3 * s)}" fill="{c2}" opacity=".6"/>'
            f'<path d="{d2}" fill="{c1}"/><path d="{d3}" fill="{c2}"/><path d="{d1}" fill="{c1}"/>')


def rock(x, y, s, c1, c2, rnd):
    d = blob_d(x, y, 7 * s, 5 * s, rnd, n=7, j=.2)
    return (f'<path d="{d}" fill="{c2}" transform="translate(1.5 1.5)"/><path d="{d}" fill="{c1}"/>')


def crystal(x, y, s, c1, c2):
    a = f"M{f(x)} {f(y - 13 * s)} L{f(x + 4 * s)} {f(y - 6 * s)} L{f(x + 3 * s)} {f(y + 3 * s)} H{f(x - 3 * s)} L{f(x - 4 * s)} {f(y - 6 * s)} Z"
    b = f"M{f(x)} {f(y - 13 * s)} L{f(x + 4 * s)} {f(y - 6 * s)} L{f(x + 3 * s)} {f(y + 3 * s)} H{f(x)} Z"
    sm = f"M{f(x + 7 * s)} {f(y - 6 * s)} L{f(x + 10 * s)} {f(y - 1 * s)} L{f(x + 9 * s)} {f(y + 3 * s)} H{f(x + 5 * s)} L{f(x + 4.5 * s)} {f(y - 1 * s)} Z"
    return f'<path d="{a}" fill="{c1}"/><path d="{b}" fill="{c2}"/><path d="{sm}" fill="{c1}"/>'


def lily(x, y, s, c1, c2, rnd):
    a = rnd.uniform(0, 360)
    r = 6 * s
    return (f'<g transform="rotate({f(a)} {f(x)} {f(y)})"><path d="M{f(x)} {f(y)} L{f(x + r)} {f(y - 1.2 * s)} '
            f'A{f(r)} {f(r)} 0 1 1 {f(x + r)} {f(y + 1.2 * s)} Z" fill="{c1}"/>'
            f'<path d="M{f(x - r * .6)} {f(y + r * .3)} Q{f(x)} {f(y + r * .9)} {f(x + r * .5)} {f(y + r * .55)}" '
            f'stroke="{c2}" stroke-width="1.4" fill="none" stroke-linecap="round"/></g>')


RUNES = ["M0 -5 L4.5 3 H-4.5 Z", "M0 5 L4.5 -3 H-4.5 Z M0 -0.5 V0.5", "M-4 0 H4 M0 -4 V4",
         "M-3 -3 V-2.9 M3 -3 V-2.9 M0 3 V3.1", "M2 -5 A5 5 0 1 0 2 5 A4 4 0 1 1 2 -5 Z", "M-4 -4 L4 4 M4 -4 L-4 4"]


def rune(x, y, s, c, rnd):
    d = rnd.choice(RUNES)
    return (f'<circle cx="{f(x)}" cy="{f(y)}" r="{f(9 * s)}" fill="none" stroke="{c}" stroke-width="1.3" opacity=".7"/>'
            f'<path d="{d}" transform="translate({f(x)} {f(y)}) scale({f(s)})" stroke="{c}" stroke-width="{f(1.8 / s)}" '
            f'fill="none" stroke-linecap="round" stroke-linejoin="round"/>')


def crack(x, y, s, rnd, c, w):
    pts = [(x, y)]
    a = rnd.uniform(0, math.pi * 2)
    for _ in range(rnd.randint(3, 5)):
        a += rnd.uniform(-0.9, 0.9)
        L = rnd.uniform(5, 10) * s
        pts.append((pts[-1][0] + L * math.cos(a), pts[-1][1] + L * math.sin(a)))
    d = "M" + " L".join(f"{f(px)} {f(py)}" for px, py in pts)
    return d, f'<path d="{d}" stroke="{c}" stroke-width="{w}" fill="none" stroke-linecap="round" stroke-linejoin="round"/>'


# ---------- layers ----------

def ground_patches(t, rnd, n=26):
    out = []
    for _ in range(n):
        x, y = rnd.uniform(-10, 370), rnd.uniform(-10, 310)
        c = rnd.choice([t["g2"], t["g3"]])
        out.append(f'<path d="{blob_d(x, y, rnd.uniform(14, 34), rnd.uniform(8, 20), rnd)}" fill="{c}"/>')
    return out


def decorate(t, rnd):
    kind = t["deco"]
    out = []
    if kind == "meadow":
        for x, y in scatter(rnd, 34, 4):
            out.append(tuft(x, y + 3, rnd.uniform(.8, 1.2), "#6E9F48"))
        for x, y in scatter(rnd, 22, 4):
            p, c = rnd.choice([("#E4EBCB", "#D8C060"), ("#DDA8A8", "#E8D08A"), ("#E2D274", "#C99A44")])
            out.append(flower(x, y, rnd.uniform(.9, 1.2), p, c))
    elif kind == "forest":
        for x, y in scatter(rnd, 22, 7):
            out.append(pine(x, y, rnd.uniform(.8, 1.15), "#3F6838", "#355A30"))
        for x, y in scatter(rnd, 16, 3):
            out.append(tuft(x, y, .9, "#46703F"))
        for x, y in scatter(rnd, 5, 3):
            out.append(f'<path d="M{f(x - 3.5)} {f(y)} A3.5 3 0 0 1 {f(x + 3.5)} {f(y)} Z" fill="#B65A4C"/>'
                       f'<rect x="{f(x - 1)}" y="{f(y)}" width="2" height="3" fill="#D9C9A8"/>')
    elif kind == "canyon":
        for x, y in scatter(rnd, 14, 8):
            out.append(rock(x, y, rnd.uniform(.9, 1.4), "#C0694A", "#A3553B", rnd))
        for x, y in scatter(rnd, 16, 4):
            out.append(crack(x, y, .8, rnd, "#BC8A56", 1.4)[1])
        for x, y in scatter(rnd, 10, 3):
            out.append(f'<circle cx="{f(x)}" cy="{f(y)}" r="{f(rnd.uniform(1.5, 2.6))}" fill="#C98F5A"/>')
    elif kind == "cave":
        for x, y in scatter(rnd, 12, 7):
            c1, c2 = rnd.choice([("#62B3C0", "#4A8F9E"), ("#9C82C9", "#7A62A6")])
            out.append(crystal(x, y + 4, rnd.uniform(.8, 1.2), c1, c2))
        for x, y in scatter(rnd, 16, 5):
            out.append(rock(x, y, rnd.uniform(.6, 1.0), "#4A536A", "#3F475C", rnd))
    elif kind == "fortress":
        # flagstone floor
        for row in range(0, 300, 12):
            off = 0 if (row // 12) % 2 == 0 else 12
            out.append(f'<path d="M0 {row} H360" stroke="#8E8C83" stroke-width="1"/>')
            for x in range(-24 + off, 372, 24):
                out.append(f'<path d="M{x} {row} V{row + 12}" stroke="#8E8C83" stroke-width="1"/>')
        # moat channels in the top/bottom strips
        for y0 in (42, 236):
            out.append(f'<rect x="44" y="{y0}" width="272" height="22" rx="6" fill="#4E8F8B"/>')
            out.append(f'<rect x="44" y="{y0}" width="272" height="5" rx="2.5" fill="#3E7774"/>')
            for i in range(8):
                x = 60 + i * 33 + rnd.uniform(-6, 6)
                y = y0 + 12 + rnd.uniform(-2, 3)
                out.append(f'<path d="M{f(x)} {f(y)} q4 -3 8 0 q4 3 8 0" stroke="#7DBDB6" stroke-width="1.5" fill="none" stroke-linecap="round"/>')
            out.append(f'<rect x="44" y="{y0}" width="272" height="22" rx="6" fill="none" stroke="#7A786F" stroke-width="2"/>')
    elif kind == "swamp":
        for _ in range(9):
            pts = scatter(rnd, 1, 14)
            if pts:
                x, y = pts[0]
                out.append(f'<path d="{blob_d(x, y, rnd.uniform(14, 22), rnd.uniform(6, 9), rnd)}" fill="#557560"/>')
        for x, y in scatter(rnd, 16, 6):
            out.append(lily(x, y, rnd.uniform(.8, 1.1), "#88AC5A", "#62873E", rnd))
        for x, y in scatter(rnd, 14, 3):
            out.append(tuft(x, y, 1.0, "#5A7344"))
    elif kind == "mountain":
        for _ in range(12):
            pts = scatter(rnd, 1, 9)
            if pts:
                x, y = pts[0]
                d = blob_d(x, y, rnd.uniform(10, 18), rnd.uniform(5, 8), rnd)
                out.append(f'<path d="{d}" fill="#B9C0CA" transform="translate(0 1.5)"/><path d="{d}" fill="#CED3DB"/>')
        for x, y in scatter(rnd, 14, 7):
            out.append(rock(x, y, rnd.uniform(.8, 1.3), "#868A94", "#737782", rnd))
    elif kind == "temple":
        for row in range(0, 300, 20):
            out.append(f'<path d="M0 {row} H360" stroke="#6A5880" stroke-width="1.2"/>')
            off = 0 if (row // 20) % 2 == 0 else 20
            for x in range(-40 + off, 380, 40):
                out.append(f'<path d="M{x} {row} V{row + 20}" stroke="#6A5880" stroke-width="1.2"/>')
        for x, y in scatter(rnd, 10, 9):
            c = rnd.choice(["#A48DCC", "#6FB9B0"])
            out.append(rune(x, y, rnd.uniform(.8, 1.0), c, rnd))
        for x, y in scatter(rnd, 8, 4):
            out.append(rock(x, y, .6, "#67557C", "#5A4A70", rnd))
    elif kind == "storm":
        for x, y in scatter(rnd, 40, 4):
            s = rnd.uniform(.8, 1.2)
            out.append(f'<path d="M{f(x)} {f(y + 4)} Q{f(x + 2 * s)} {f(y - 2)} {f(x + 8 * s)} {f(y - 6 * s)} '
                       f'M{f(x - 4)} {f(y + 4)} Q{f(x - 2)} {f(y)} {f(x + 3 * s)} {f(y - 5 * s)}" stroke="#8D9946" '
                       f'stroke-width="1.7" fill="none" stroke-linecap="round"/>')
        for _ in range(9):
            x, y = rnd.uniform(30, 330), rnd.uniform(25, 280)
            out.append(f'<path d="M{f(x)} {f(y)} q14 -6 30 -2 q10 2 18 -3" stroke="#C9D08F" stroke-width="1.6" '
                       f'fill="none" stroke-linecap="round" opacity=".7"/>')
    elif kind == "demon":
        for x, y in scatter(rnd, 10, 6):
            out.append(rock(x, y, rnd.uniform(.8, 1.2), "#3E262C", "#331F25", rnd))
        for x, y in scatter(rnd, 14, 8):
            d, _ = crack(x, y, 1.0, rnd, "", 0)
            out.append(f'<path d="{d}" stroke="#7E2A26" stroke-width="4" fill="none" stroke-linecap="round" stroke-linejoin="round"/>')
            out.append(f'<path d="{d}" stroke="#E2672F" stroke-width="1.7" fill="none" stroke-linecap="round" stroke-linejoin="round"/>')
        for x, y in scatter(rnd, 8, 2):
            out.append(f'<circle cx="{f(x)}" cy="{f(y)}" r="1.4" fill="#F2B53B" opacity=".8"/>')
    return out


def road(t):
    d = f'M{PX0 + PR} {PY0} H{PX1 - PR} A{PR} {PR} 0 0 1 {PX1} {PY0 + PR} V{PY1 - PR} A{PR} {PR} 0 0 1 {PX1 - PR} {PY1} H{PX0 + PR} A{PR} {PR} 0 0 1 {PX0} {PY1 - PR} V{PY0 + PR} A{PR} {PR} 0 0 1 {PX0 + PR} {PY0} Z'
    return [f'<path d="{d}" fill="none" stroke="#000" stroke-opacity=".12" stroke-width="{ROAD_W + 8}" transform="translate(0 2)"/>',
            f'<path d="{d}" fill="none" stroke="{K}" stroke-width="{ROAD_W + 3}" stroke-linejoin="round"/>',
            f'<path d="{d}" fill="none" stroke="{t["edge"]}" stroke-width="{ROAD_W - 1}" stroke-linejoin="round"/>',
            f'<path d="{d}" fill="none" stroke="{t["road"]}" stroke-width="{ROAD_W - 8}" stroke-linejoin="round"/>']


def mix(a, b, k):
    """hex colour a→b by k (0..1)."""
    ca = [int(a[i:i + 2], 16) for i in (1, 3, 5)]
    cb = [int(b[i:i + 2], 16) for i in (1, 3, 5)]
    return "#" + "".join(f"{round(x + (y - x) * k):02X}" for x, y in zip(ca, cb))


def clearing_d(rnd):
    """wobbly rounded-rect outline around the unit area (no ink: it is ground, not a board)."""
    x0, y0, x1, y1 = SLAB
    x0, y0, x1, y1 = x0 - 4, y0 - 4, x1 + 4, y1 + 4
    r = 26
    pts = []
    def corner(cx, cy, a0):
        for k in range(5):
            a = math.radians(a0 + k * 22.5)
            pts.append((cx + math.cos(a) * r, cy + math.sin(a) * r))
    # walk clockwise (svg y down): top edge, right, bottom, left
    for x in range(int(x0 + r), int(x1 - r), 24):
        pts.append((x, y0))
    corner(x1 - r, y0 + r, -90)
    for y in range(int(y0 + r), int(y1 - r), 24):
        pts.append((x1, y))
    corner(x1 - r, y1 - r, 0)
    for x in range(int(x1 - r), int(x0 + r), -24):
        pts.append((x, y1))
    corner(x0 + r, y1 - r, 90)
    for y in range(int(y1 - r), int(y0 + r), -24):
        pts.append((x0, y))
    corner(x0 + r, y0 + r, 180)
    pts = [(x + rnd.uniform(-3, 3), y + rnd.uniform(-3, 3)) for x, y in pts]
    d = f"M{f((pts[0][0] + pts[-1][0]) / 2)} {f((pts[0][1] + pts[-1][1]) / 2)} "
    for i, (x, y) in enumerate(pts):
        nx, ny = pts[(i + 1) % len(pts)]
        d += f"Q{f(x)} {f(y)} {f((x + nx) / 2)} {f((y + ny) / 2)} "
    return d + "Z"


def grid(t, rnd):
    """standing spots only: a soft trodden patch + faint dashed ring under each unit's feet. No board, no tiles."""
    out = []
    worn = mix(t["ground"], t["road"], 0.5)
    for sx, sy in SPOTS:
        out.append(f'<ellipse cx="{sx}" cy="{sy}" rx="19" ry="7.5" fill="{worn}" opacity=".7"/>')
        out.append(f'<ellipse cx="{sx}" cy="{sy}" rx="15" ry="5.5" fill="#000" opacity=".08"/>')
        out.append(f'<ellipse cx="{sx}" cy="{sy}" rx="15" ry="5.5" fill="none" stroke="{t["hi"]}" '
                   f'stroke-width="1.2" stroke-dasharray="3 3" opacity=".5"/>')
    return out


def build_one(n):
    t = THEMES[n]
    rnd = random.Random(1000 + n)
    parts = [f'<rect width="360" height="300" fill="{t["ground"]}"/>']
    parts += ground_patches(t, rnd)
    parts += decorate(t, rnd)
    if t["deco"] == "storm":
        parts.append('<rect width="360" height="300" fill="#1A2233" opacity=".16"/>')
    parts += road(t)
    for _ in range(140):
        side = rnd.randrange(4)
        u = rnd.uniform(0.04, 0.96)
        off = rnd.uniform(-7, 7)
        if side == 0: x, y = PX0 + u * (PX1 - PX0), PY0 + off
        elif side == 1: x, y = PX0 + u * (PX1 - PX0), PY1 + off
        elif side == 2: x, y = PX0 + off, PY0 + u * (PY1 - PY0)
        else: x, y = PX1 + off, PY0 + u * (PY1 - PY0)
        parts.append(f'<ellipse cx="{f(x)}" cy="{f(y)}" rx="{f(rnd.uniform(1, 2.2))}" ry="{f(rnd.uniform(.8, 1.5))}" fill="{t["edge"]}" opacity=".35"/>')
    parts += grid(t, rnd)
    svg = ('<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 360 300">\n  '
           + "\n  ".join(parts) + "\n</svg>\n")
    (OUT / f"bg_field_{n}.svg").write_text(svg)


def build():
    for n in THEMES:
        build_one(n)


if __name__ == "__main__":
    build()
