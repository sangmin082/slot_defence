#!/usr/bin/env python3
"""stages.json 의 챕터별 hpMultiplier·bossHpMultiplier 를 이분 탐색으로 맞춘다.

목표(적정 강화 'fair' 기준): 일반 스테이지 평균 클리어율 TARGET[챕터], 보스 스테이지(5·10·15) BOSS_TARGET.
벽 챕터(4·7·9)는 조금 낮게 둔다 → 강화·광고 보상 동기.
    python3 tune.py [--seeds 40] [--chapters 1-10]
"""
import argparse, csv, json, math, pathlib, shutil, subprocess, tempfile

HERE = pathlib.Path(__file__).resolve().parent
DATA = HERE.parent.parent / "SlotDefenseCore/Sources/SlotDefenseCore/Resources/Data"
SIM = HERE / ".build/release/BalanceSim"
TARGET = {1: 0.95, 2: 0.85, 3: 0.82, 4: 0.72, 5: 0.80, 6: 0.80, 7: 0.72, 8: 0.80, 9: 0.72, 10: 0.78}
BOSS_TARGET = 0.6

def run(tmp, chapter, seeds):
    out = tmp / "r.csv"
    subprocess.run([str(SIM), "--seeds", str(seeds), "--chapters", f"{chapter}-{chapter}", "--profile", "fair",
                    "--data", str(tmp / "Data"), "--out", str(out)], check=True, capture_output=True)
    rows = list(csv.DictReader(open(out)))
    normal = [float(r["clear_rate"]) for r in rows if int(r["stage"]) % 5 != 0]
    boss = [float(r["clear_rate"]) for r in rows if int(r["stage"]) % 5 == 0]
    return sum(normal) / len(normal), sum(boss) / len(boss)

def main():
    p = argparse.ArgumentParser()
    p.add_argument("--seeds", type=int, default=40)
    p.add_argument("--chapters", default="1-10")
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
        lo, hi = math.log(ch["hpMultiplier"] / 8), math.log(ch["hpMultiplier"] * 8)
        for _ in range(7):
            mid = (lo + hi) / 2
            normal, boss = set_and_run(hp=math.exp(mid))
            if normal > TARGET[chapter]: lo = mid
            else: hi = mid
        set_and_run(hp=math.exp((lo + hi) / 2))
        # 2) 보스 스테이지
        lo, hi = math.log(0.1), math.log(4)
        for _ in range(6):
            mid = (lo + hi) / 2
            normal, boss = set_and_run(boss=math.exp(mid))
            if boss > BOSS_TARGET: lo = mid
            else: hi = mid
        normal, boss = set_and_run(boss=math.exp((lo + hi) / 2))
        print(f"ch{chapter}: hp {ch['hpMultiplier']} boss {ch['bossHpMultiplier']} → 일반 {normal:.0%} 보스 {boss:.0%}", flush=True)
        # 원본에 반영
        json.dump(stages, open(DATA / "stages.json", "w"), ensure_ascii=False, indent=1)

if __name__ == "__main__":
    main()
