#!/usr/bin/env python3
"""BalanceSim CSV → docs/balance_report.md (챕터별 요약 + 스테이지별 표)
    python3 report.py out/report.csv ../../docs/balance_report.md --seeds 200
"""
import csv, sys, collections, argparse

p = argparse.ArgumentParser()
p.add_argument("csv"); p.add_argument("md"); p.add_argument("--seeds", default="?")
a = p.parse_args()
rows = list(csv.DictReader(open(a.csv)))
by = collections.defaultdict(list)
for r in rows:
    by[(r["profile"], int(r["chapter"]))].append(r)
profiles = sorted({r["profile"] for r in rows}, key=lambda x: x != "none")
chapters = sorted({int(r["chapter"]) for r in rows})
avg = lambda xs: sum(xs) / len(xs) if xs else 0
out = ["# 밸런스 리포트", "",
       f"`Tools/BalanceSim` 로 스테이지마다 시드 {a.seeds}개를 AI 플레이어(골드 있으면 스핀, 합성 가능하면 즉시 합성)로 돌린 결과.",
       "- **none**: 강화 0 / **fair**: 챕터 진행에 맞는 적정 강화(보석 수입 추정치로 산출)",
       "- 목표(PLAN §5): 강화 0 기준 Ch1 95% → Ch4 50%, 적정 강화 시 각 챕터 70~85%", "",
       "## 챕터별 평균 클리어율", "",
       "| 챕터 | " + " | ".join(f"{p} 전체" for p in profiles) + " | " + " | ".join(f"{p} 챕터 보스(15)" for p in profiles) + " | 평균 플레이 시간(fair) | 777/100스핀 |",
       "|---|" + "---|" * (2 * len(profiles) + 2)]
for c in chapters:
    cells = [f"{avg([float(r['clear_rate']) for r in by[(p, c)]]):.0%}" for p in profiles]
    bosses = [f"{avg([float(r['clear_rate']) for r in by[(p, c)] if r['stage'] == '15']):.0%}" for p in profiles]
    ref = by[("fair", c)] or by[(profiles[0], c)]
    t = avg([float(r["avg_time_s"]) for r in ref]); j = avg([float(r["jackpot_per_100_spins"]) for r in ref])
    out.append(f"| {c} | " + " | ".join(cells) + " | " + " | ".join(bosses) + f" | {t/60:.1f}분 | {j:.2f} |")
out += ["", "## 스테이지별 클리어율", "", "| 스테이지 | " + " | ".join(profiles) + " | 남은 적(fair) | 최대 필드 비율(fair) |",
        "|---|" + "---|" * (len(profiles) + 2)]
for c in chapters:
    for s in range(1, 16):
        get = lambda p: next((r for r in by[(p, c)] if int(r["stage"]) == s), None)
        cells = [f"{float(get(p)['clear_rate']):.0%}" if get(p) else "-" for p in profiles]
        f = get("fair") or get(profiles[0])
        out.append(f"| {c}-{s} | " + " | ".join(cells) + f" | {float(f['avg_remaining_enemies']):.1f} | {float(f['avg_max_field_ratio']):.2f} |")
open(a.md, "w").write("\n".join(out) + "\n")
print("\n".join(out[:20]))
