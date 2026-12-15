# 그림 생성기

`Art/svg/*.svg` 를 만드는 파이썬 스크립트. SVG 를 고친 뒤 `Tools/render_art.py` 로 에셋(PNG)을 다시 만든다.

- `gen_art.py` — 유닛·심볼·강화·투사체
- `gen_enemies.py` — 적·보스
- `icons.py`, `fx.py`, `bg.py`, `app.py` (+ `common.py`) — UI 아이콘, 효과, 필드 배경, 앱 아이콘

```
python Tools/art_gen/gen_art.py      # Art/svg 덮어씀
python Tools/render_art.py           # cairosvg 필요
```
