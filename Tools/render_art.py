#!/usr/bin/env python3
"""Art/svg/*.svg → SlotDefense/Resources/Assets.xcassets/Art/<name>.imageset/<name>.png

    pip install cairosvg pillow
    python3 Tools/render_art.py                 # 전부 렌더
    python3 Tools/render_art.py --sheet out.png unit_ enemy_   # 이름 접두사로 골라 미리보기 시트만

이름 규칙(코드가 이 이름으로 불러온다):
  unit_<유닛 id>, enemy_<적 id>, sym_<심볼 id>, upg_<슬롯 강화 id>, ic_<UI 아이콘>, fx_<이펙트>,
  proj_<투사체>, bg_field_<챕터>, app_icon (→ AppIcon.appiconset)
"""
import argparse, io, json, pathlib, sys

import cairosvg
from PIL import Image

ROOT = pathlib.Path(__file__).resolve().parent.parent
SVG = ROOT / "Art" / "svg"
ASSETS = ROOT / "SlotDefense" / "Resources" / "Assets.xcassets"
ART = ASSETS / "Art"

# 접두사별 출력 픽셀(정사각형 기준 긴 변)
SIZES = {"unit_": 288, "enemy_": 288, "sym_": 240, "upg_": 192, "ic_": 144, "fx_": 192, "proj_": 96,
         "bg_": 1080, "deco_": 512}


def render(path, width=None):
    data = path.read_bytes()
    png = cairosvg.svg2png(bytestring=data, output_width=width) if width else cairosvg.svg2png(bytestring=data)
    return Image.open(io.BytesIO(png)).convert("RGBA")


def size_for(name):
    for prefix, size in SIZES.items():
        if name.startswith(prefix):
            return size
    return 256


def write_imageset(name, image):
    folder = ART / f"{name}.imageset"
    folder.mkdir(parents=True, exist_ok=True)
    image.save(folder / f"{name}.png", optimize=True)
    (folder / "Contents.json").write_text(json.dumps({
        "images": [{"idiom": "universal", "filename": f"{name}.png"}],
        "info": {"author": "xcode", "version": 1},
    }, indent=2) + "\n")


def write_app_icon(image):
    folder = ASSETS / "AppIcon.appiconset"
    folder.mkdir(parents=True, exist_ok=True)
    rgb = Image.new("RGB", image.size, (26, 34, 51))
    rgb.paste(image, mask=image.split()[3])
    rgb = rgb.resize((1024, 1024), Image.LANCZOS)
    for old in folder.glob("*.png"):
        old.unlink()
    rgb.save(folder / "AppIcon.png", optimize=True)
    (folder / "Contents.json").write_text(json.dumps({
        "images": [{"idiom": "universal", "platform": "ios", "size": "1024x1024", "filename": "AppIcon.png"}],
        "info": {"author": "xcode", "version": 1},
    }, indent=2) + "\n")


def sheet(names, out, cell=160, columns=8):
    rows = (len(names) + columns - 1) // columns
    canvas = Image.new("RGBA", (columns * cell, rows * (cell + 18)), (26, 34, 51, 255))
    try:
        from PIL import ImageDraw
        draw = ImageDraw.Draw(canvas)
    except Exception:
        draw = None
    for index, name in enumerate(names):
        image = render(SVG / f"{name}.svg", 512)
        image.thumbnail((cell - 16, cell - 16), Image.LANCZOS)
        x = (index % columns) * cell + (cell - image.width) // 2
        y = (index // columns) * (cell + 18) + 8
        # 밝은 배경과 어두운 배경 모두에서 보이는지 확인하려고 칸 절반은 양피지색
        if index % 2:
            canvas.paste((244, 230, 200, 255), ((index % columns) * cell, (index // columns) * (cell + 18),
                                               (index % columns + 1) * cell, (index // columns) * (cell + 18) + cell))
        canvas.alpha_composite(image, (x, y))
        if draw:
            draw.text(((index % columns) * cell + 4, (index // columns) * (cell + 18) + cell), name, fill=(220, 220, 220, 255))
    canvas.save(out)
    print(f"시트: {out} ({len(names)}개)")


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--sheet", help="미리보기 시트 PNG 경로 (이때는 에셋을 쓰지 않는다)")
    parser.add_argument("prefixes", nargs="*", help="이름 접두사 필터")
    args = parser.parse_args()
    names = sorted(p.stem for p in SVG.glob("*.svg"))
    if args.prefixes:
        names = [n for n in names if any(n.startswith(p) for p in args.prefixes)]
    if args.sheet:
        sheet(names, args.sheet)
        return
    ART.mkdir(parents=True, exist_ok=True)
    (ART / "Contents.json").write_text(json.dumps({"info": {"author": "xcode", "version": 1},
                                                    "properties": {"provides-namespace": False}}, indent=2) + "\n")
    for name in names:
        if name == "app_icon":
            write_app_icon(render(SVG / f"{name}.svg", 1024))
        else:
            write_imageset(name, render(SVG / f"{name}.svg", size_for(name)))
    print(f"{len(names)}개 렌더 → {ART}")


if __name__ == "__main__":
    sys.exit(main())
