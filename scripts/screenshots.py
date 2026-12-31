#!/usr/bin/env python3
"""시뮬레이터(6.9형 iPhone)에서 스크린샷 모드로 앱을 띄워 장면별 PNG 를 찍는다.

    python3 scripts/screenshots.py <derivedDataPath>

결과: build/screenshots/<순번>_<장면>.png (1320×2868). 스토어용은 docs/screenshots/iphone/ 에 복사해 쓴다.
"""
import json, pathlib, subprocess, sys, time

ROOT = pathlib.Path(__file__).resolve().parent.parent
OUT = ROOT / "build" / "screenshots"
BUNDLE = "com.slotdefense.game"
SCENES = [("battle", 9), ("merge", 7), ("jackpot", 6), ("stagemap", 4), ("upgrade", 4), ("lobby", 4), ("boss", 7), ("shop", 4), ("missions", 4), ("unitinfo", 4), ("blessing", 6), ("fever", 6), ("checkin", 4), ("event", 4), ("codex", 4), ("codexenemies", 4), ("achievements", 4), ("skins", 4)]

# docs/screenshots/store 와 같은 순서
STORE_SCENES = ["battle", "event", "blessing", "merge", "fever", "codexenemies", "skins", "boss", "jackpot", "lobby"]
# (AppleLanguages, AppleLocale, App Store Connect 언어 폴더)
LANGS = [("en", "en_US", "en-US"), ("ja", "ja_JP", "ja"), ("zh-Hant", "zh_TW", "zh-Hant"),
         ("de", "de_DE", "de-DE"), ("fr", "fr_FR", "fr-FR"), ("es", "es_ES", "es-ES"), ("pt-BR", "pt_BR", "pt-BR")]



def sh(*args, check=True):
    return subprocess.run(args, check=check, capture_output=True, text=True).stdout


def main():
    derived = pathlib.Path(sys.argv[1])
    app = next(derived.glob("Build/Products/Debug-iphonesimulator/*.app"))
    devices = json.loads(sh("xcrun", "simctl", "list", "devices", "available", "-j"))["devices"]
    candidates = [(runtime, d) for runtime, items in devices.items() if "iOS" in runtime for d in items]
    preferred = [c for c in candidates if "Pro Max" in c[1]["name"]] or [c for c in candidates if "Plus" in c[1]["name"]] or candidates
    preferred.sort(key=lambda c: (c[0], c[1]["name"]))
    runtime, device = preferred[-1]
    udid = device["udid"]
    print(f"시뮬레이터: {device['name']} ({runtime})")
    sh("xcrun", "simctl", "boot", udid, check=False)
    sh("xcrun", "simctl", "bootstatus", udid, "-b")
    # 상태 막대를 깔끔하게
    sh("xcrun", "simctl", "status_bar", udid, "override", "--time", "9:41", "--batteryState", "charged",
       "--batteryLevel", "100", "--cellularBars", "4", "--wifiBars", "3", check=False)
    sh("xcrun", "simctl", "install", udid, str(app))
    OUT.mkdir(parents=True, exist_ok=True)
    for index, (scene, wait) in enumerate(SCENES, start=1):
        sh("xcrun", "simctl", "terminate", udid, BUNDLE, check=False)
        sh("xcrun", "simctl", "launch", udid, BUNDLE, "-screenshot", scene, "-AppleLanguages", "(ko)", "-AppleLocale", "ko_KR")
        time.sleep(wait)
        path = OUT / f"{index}_{scene}.png"
        sh("xcrun", "simctl", "io", udid, "screenshot", str(path))
        print("찍음:", path.name)
    # 다른 언어: 스토어 스크린샷 순서 그대로 (store_<언어>/01_battle.png …)
    for lang, locale, folder in LANGS:
        target = OUT / f"store_{folder}"
        target.mkdir(parents=True, exist_ok=True)
        for index, scene in enumerate(STORE_SCENES, start=1):
            wait = dict(SCENES).get(scene, 5)
            sh("xcrun", "simctl", "terminate", udid, BUNDLE, check=False)
            sh("xcrun", "simctl", "launch", udid, BUNDLE, "-screenshot", scene, "-AppleLanguages", f"({lang})", "-AppleLocale", locale)
            time.sleep(wait)
            sh("xcrun", "simctl", "io", udid, "screenshot", str(target / f"{index:02d}_{scene}.png"))
        print(f"{folder} 스토어 스크린샷 {len(STORE_SCENES)}장")
    sh("xcrun", "simctl", "terminate", udid, BUNDLE, check=False)


if __name__ == "__main__":
    main()
