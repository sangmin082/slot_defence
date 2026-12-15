import math, pathlib

OUT = pathlib.Path(__file__).resolve().parents[2] / "Art" / "svg"
K = "#2A1D2E"

GOLD, GOLD_S, GOLD_H = "#F2B53B", "#C7821F", "#FFE08A"
STEEL, STEEL_S, STEEL_H = "#C9D3DB", "#8E9BA8", "#F4F7FA"
RED, RED_S = "#E0483E", "#A8302C"
BLUE, BLUE_S = "#3E8ED0", "#2B5F99"
PURP, PURP_S = "#8A5CD6", "#5E3AA0"
GREEN, GREEN_S = "#7BBE4A", "#4F8A2E"
WOOD, WOOD_S = "#B5733F", "#7E4A25"
PARCH, PARCH_S = "#F4E6C8", "#D9C39A"
TEAL, TEAL_S = "#2FA39A", "#1F7069"
ORANGE, ORANGE_S = "#F0913A", "#C9602A"
SKIN, SKIN_S = "#F2C19B", "#D99A78"


def f(v):
    return f"{v:.1f}".rstrip("0").rstrip(".")


class Doc:
    def __init__(self, vb="0 0 128 128", sw=7, prefix="c"):
        self.parts, self.defs, self.n, self.vb, self.sw, self.prefix = [], [], 0, vb, sw, prefix

    def add(self, *xs):
        self.parts.extend(xs)

    def shaded(self, shape, base, shadow, dx=-9, dy=-9, outline=True, sw=None, extra=""):
        """shape = 'tag attr=..' without fill. Shadow appears on the lower-right rim."""
        self.n += 1
        cid = f"{self.prefix}{self.n}"
        self.defs.append(f'<clipPath id="{cid}"><{shape}{extra}/></clipPath>')
        self.add(f'<{shape}{extra} fill="{shadow}" stroke="none"/>')
        self.add(f'<g clip-path="url(#{cid})"><g transform="translate({dx} {dy})"><{shape}{extra} fill="{base}" stroke="none"/></g></g>')
        if outline:
            w = f' stroke-width="{sw}"' if sw else ""
            self.add(f'<{shape}{extra} fill="none"{w}/>')

    def hl(self, d, w=6, op=.55):
        self.add(f'<path d="{d}" stroke="#fff" stroke-width="{w}" fill="none" opacity="{op}"/>')

    def svg(self, extra_root=""):
        defs = f"<defs>{''.join(self.defs)}</defs>" if self.defs else ""
        body = "\n    ".join(self.parts)
        return (f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="{self.vb}"{extra_root}>\n  {defs}\n'
                f'  <g stroke="{K}" stroke-width="{self.sw}" stroke-linejoin="round" stroke-linecap="round">\n    {body}\n  </g>\n</svg>\n')

    def save(self, name):
        (OUT / f"{name}.svg").write_text(self.svg())


def star_d(cx, cy, R, r, n=5, rot=-90):
    pts = []
    for i in range(n * 2):
        a = math.radians(rot + i * 180 / n)
        rr = R if i % 2 == 0 else r
        pts.append(f"{f(cx + rr * math.cos(a))} {f(cy + rr * math.sin(a))}")
    return "M" + " L".join(pts) + " Z"


def twinkle_d(cx, cy, R, k=0.18):
    """4-point twinkle with concave sides."""
    c = R * k
    return (f"M{f(cx)} {f(cy - R)} Q{f(cx + c)} {f(cy - c)} {f(cx + R)} {f(cy)} "
            f"Q{f(cx + c)} {f(cy + c)} {f(cx)} {f(cy + R)} Q{f(cx - c)} {f(cy + c)} {f(cx - R)} {f(cy)} "
            f"Q{f(cx - c)} {f(cy - c)} {f(cx)} {f(cy - R)} Z")


def poly_d(pts):
    return "M" + " L".join(f"{f(x)} {f(y)}" for x, y in pts) + " Z"
