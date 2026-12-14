#!/usr/bin/env python3
"""stages.json 의 챕터별 hpMultiplier·bossHpMultiplier 를 이분 탐색으로 맞춘다.

목표(적정 강화 'fair' 기준): 일반 스테이지 평균 클리어율 TARGET[챕터], 챕터 보스(15스테이지) BOSS_TARGET.
벽 챕터(4·7·9)는 조금 낮게 둔다 → 강화·광고 보상 동기.
    python3 tune.py [--seeds 40] [--chapters 1-10]
"""
import argparse, csv, json, math, pathlib, shutil, subprocess, tempfile

HERE = pathlib.Path(__file__).resolve().parent
DATA = HERE.parent.parent / "SlotDefenseCore/Sources/SlotDefenseCore/Resources/Data"
SIM = HERE / ".build/release/BalanceSim"
# 1~4챕터는 PLAN §5 '강화 0 기준 Ch1 95% → Ch4 50%' 를 강화 0(none)으로 맞추고,
# 5챕터부터는 적정 강화(fair) 기준 70~85% 로 맞춘다
TARGET = {1: 0.95, 2: 0.80, 3: 0.65, 4: 0.50, 5: 0.80, 6: 0.80, 7: 0.72, 8: 0.80, 9: 0.72, 10: 0.78}
PROFILE = {c: ("none" if c <= 4 else "fair") for c in range(1, 11)}
BOSS_TARGET = 0.55
BOSS_HP = 0.25  # 보스 체력 = 기본 체력 × 스테이지 배율 × 0.25 (일반 적 약 15마리분)

def run(tmp, chapter, seeds):
    out = tmp / "r.csv"
    subprocess.run([str(SIM), "--seeds", str(seeds), "--chapters", f"{chapter}-{chapter}", "--profile", PROFILE[chapter],
                    "--data", str(tmp / "Data"), "--out", str(out)], check=True, capture_output=True)
    rows = list(csv.DictReader(open(out)))
    # 튜토리얼 보정(overrides)이 걸린 1-1~1-3 은 평균에서 뺀다
    normal = [float(r["clear_rate"]) for r in rows if int(r["stage"]) % 5 != 0
              and not (chapter == 1 and int(r["stage"]) <= 3)]
    # 보스 기준은 가장 어려운 챕터 보스(15스테이지). 5·10 보스는 자연히 더 쉽다
    boss = [float(r["clear_rate"]) for r in rows if int(r["stage"]) == 15]
    return sum(normal) / len(normal), sum(boss) / len(boss)

def main():
    p = argparse.ArgumentParser()
    p.add_argument("--seeds", type=int, default=40)
    p.add_argument("--chapters", default="1-10")
    p.add_argument("--span", type=float, default=2.0, help="현재 값의 1/span ~ span 배 범위에서 찾는다")
    p.add_argument("--iters", type=int, default=5)
    p.add_argument("--out", default=None, help="결과 stages.json 경로 (기본: 원본 덮어쓰기)")
    a = p.parse_args()
    lo_c, hi_c = map(int, a.chapters.split("-"))
    tmp = pathlib.Path(tempfile.mkdtemp())
    shutil.copytree(DATA, tmp / "Data")
    stages_path = tmp / "Data/stages.json"
    stages = json.load(open(stages_path))
    for chapter in range(lo_c, hi_c + 1):
        ch = stages["chapters"][chapter - 1]
        def set_and_run(hp=None, boss=None):
            if hp is not None: ch["hpMultiplier"] = round(hp, 3)
            if boss is not None: ch["bossHpMultiplier"] = round(boss, 3)
            json.dump(stages, open(stages_path, "w"), ensure_ascii=False, indent=1)
            return run(tmp, chapter, a.seeds)
        # 1) 일반 스테이지: hp 이분 탐색 (로그 스케일)
        lo, hi = math.log(ch["hpMultiplier"] / a.span), math.log(ch["hpMultiplier"] * a.span)
        for _ in range(a.iters):
            mid = (lo + hi) / 2
            normal, boss = set_and_run(hp=math.exp(mid))
            if normal > TARGET[chapter]: lo = mid
            else: hi = mid
        set_and_run(hp=math.exp((lo + hi) / 2))
        # 2) 챕터 보스 스테이지(15): 보스 배율은 고정(BOSS_HP)하고 15스테이지 전체 체력 배율(override hpScale)을 맞춘다
        ch["bossHpMultiplier"] = BOSS_HP
        ov = next((o for o in stages["overrides"] if o["chapter"] == chapter and o["stage"] == 15), None)
        if ov is None:
            ov = {"chapter": chapter, "stage": 15, "hpScale": 1.0}
            stages["overrides"].append(ov)
        def set_scale(x):
            ov["hpScale"] = round(x, 3)
            json.dump(stages, open(stages_path, "w"), ensure_ascii=False, indent=1)
            return run(tmp, chapter, a.seeds)
        lo, hi = math.log(0.3), math.log(1.5)
        for _ in range(a.iters):
            mid = (lo + hi) / 2
            normal, boss = set_scale(math.exp(mid))
            if boss > min(BOSS_TARGET, TARGET[chapter] - 0.1): lo = mid
            else: hi = mid
        normal, boss = set_scale(math.exp((lo + hi) / 2))
        print(f"ch{chapter}: hp {ch['hpMultiplier']} 15스테이지 배율 {ov['hpScale']} → 일반 {normal:.0%} 보스 {boss:.0%}", flush=True)
        # 원본에 반영
        json.dump(stages, open(a.out or DATA / "stages.json", "w"), ensure_ascii=False, indent=1)

if __name__ == "__main__":
    main()
