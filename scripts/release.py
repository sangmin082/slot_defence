#!/usr/bin/env python3
"""App Store 출시 준비: 스토어 정보·가격·판매 지역·연령 등급·스크린샷·인앱결제 심사 정보를
App Store Connect에 올리고, --submit이면 심사에 제출한다.

    python3 scripts/release.py --bundle-id com.slotdefense.game [--submit]

스토어 스크린샷은 docs/screenshots/store/ 의 PNG(1320×2868, 6.9형, 최대 10장)를 이름 순서대로 올린다.
(docs/screenshots/iphone/ 은 CI 가 찍은 전체 장면 모음)
환경 변수: ASC_KEY_ID, ASC_ISSUER_ID, ASC_KEY_PATH
"""

import argparse
import base64
import hashlib
import json
import pathlib
import re
import urllib.error
import urllib.request

import asc
from asc import ApiError, EXCLUDED_TERRITORIES

ROOT = pathlib.Path(__file__).resolve().parent.parent
REPO = "https://github.com/sangmin082/slot_defence"
DOCS = REPO + "/blob/main/docs"
PRIVACY_URL = DOCS + "/privacy_policy.md"
SUPPORT_URL = DOCS + "/support.md"
MARKETING_URL = "https://sangmin082.github.io"
COPYRIGHT = "2026 sangmin082"
STORE_NAME = "슬롯디펜스"

# 문구 원본: docs/store_listing.md
LOCALES = {
    "ko": {
        "name": STORE_NAME,
        "subtitle": '랜덤 디펜스 · 합성 · 운빨 전략',
        # 업데이트할 때마다 바꾼다 (첫 버전에는 쓰이지 않음)
        "whatsNew": """1.1.0 업데이트
- 보스 러시: 매 웨이브 보스가 나오는 새 모드! 쓰러뜨린 보스 수로 순위 경쟁
- 각성: 최대 레벨 유닛을 3단계까지 더 강하게
- 오늘의 시드: 모두 같은 슬롯 결과로 겨루는 데일리 챌린지와 오늘의 순위
- 사계절 한정 이벤트와 한정 스킨 (벚꽃·여름·할로윈·겨울)
- 영웅 스킨 팩: 한정 스킨 3종 (꾸미기 전용)
- 독일어·프랑스어·스페인어·포르투갈어(브라질) 지원""",
        "promotionalText": '슬롯을 돌려 영웅을 소환하고 합성해 신화 등급까지! 축복 3택1, 피버 타임, 황금 고블린으로 매 판이 달라지는 랜덤 디펜스. 150스테이지·엔드리스·일일 도전을 오프라인에서!',
        "keywords": '랜덤디펜스,합성,디펜스,운빨,타워디펜스,슬롯,방치,전략,오프라인,합성디펜스,신화,엔드리스',
        "description": """돌려라, 소환하라, 합성하라!
슬롯 한 번에 운명이 바뀌는 판타지 랜덤 디펜스, 슬롯디펜스!

3칸짜리 마법 슬롯을 돌리면 나온 심볼대로 검사, 궁수, 마법사, 폭탄병이 전장에 소환됩니다. 같은 유닛 3개를 모아 더 강한 등급으로 합성하고, 성을 둘러싼 길을 끝없이 달려오는 적들을 막아내세요!

■ 쉬워요
- 버튼 한 번으로 슬롯을 돌리면 유닛이 자동 소환!
- 같은 종류·같은 등급 유닛 3개를 모으면 한 단계 위 등급으로 합성
- 세로 화면 한 손 플레이, 한 판이 짧아 틈틈이 즐기기 좋아요

■ 운빨 + 전략
- 검사, 궁수, 마법사, 폭탄병 — 개성 넘치는 4종 유닛
- WILD와 럭키 세븐으로 짜릿한 역전의 한 방!
- 6×3 칸을 어떻게 채우고 비울지가 승패를 가르는 핵심
- 필드 위 적이 100마리를 넘으면 패배 — 끝까지 방심은 금물!

■ 일반부터 신화까지, 5단계 등급
- 일반(회색) → 희귀(파랑) → 영웅(보라) → 전설(주황) → 신화(빨강)
- 등급이 오를수록 화려해지는 공격과 이펙트

■ 매 판이 달라요
- 축복 3택1: 웨이브를 넘길 때마다 나타나는 축복 중 하나를 골라 나만의 빌드 완성
- 피버 타임: 적을 쓰러뜨려 불꽃 게이지를 채우면 공격 속도 폭발!
- 황금 고블린: 가끔 나타나 도망치는 보물 고블린을 잡고 골드 대박
- 조합 보너스: 같은 유닛을 많이 모을수록 더 강해져요
- 영웅 특성: 영웅 등급부터 검사 회전 베기, 궁수 연사, 마법사 대폭발, 폭탄병 기절탄
- 콤보: 연속 처치로 콤보를 쌓고 보너스 골드 획득
- 주간 이벤트: 매주 바뀌는 특별 규칙과 마일스톤 보상

■ 즐길 거리 가득
- 캠페인: 10개 챕터 × 15스테이지, 총 150스테이지
- 엔드리스 모드: 몇 웨이브까지 버틸 수 있을까? Game Center 리더보드에 도전!
- 보스 러시: 매 웨이브 보스가 나오는 도전 모드, 쓰러뜨린 보스 수로 순위 경쟁
- 오늘의 시드: 매일 모두가 똑같은 슬롯 결과로 겨루는 도전, 오늘의 순위 경쟁
- 일일 미션·출석 보상: 매일 미션을 깨고 출석해서 보석 받기
- 도감·업적: 유닛과 몬스터를 모으고 Game Center 업적 30종 달성
- iCloud 동기화: 기기를 바꿔도 진행 상황 그대로
- 스킨: 보석으로 유닛의 모습을 바꾸고, 시즌 이벤트에서 한정 스킨을 받아 보세요

■ 꾸준히 강해지는 재미
- 보석으로 유닛과 슬롯을 영구 강화, 최대 레벨 유닛은 각성으로 한 번 더
- 보석은 플레이로만 얻을 수 있어요 — 현금으로 팔지 않습니다

■ 부담 없이
- 서버·회원가입 없이 오프라인에서도 플레이 가능
- 진행 데이터는 기기와 내 iCloud 에만 저장돼요
- 보상형 광고는 원할 때만 선택해서 시청
- "광고 제거" 1회 구매로 전면·배너 광고 없이 쾌적하게

※ 슬롯디펜스의 슬롯은 유닛을 소환하는 판타지 게임 장치이며, 실제 돈이나 경품을 걸거나 얻을 수 없습니다. 슬롯 스핀은 현금으로 판매하지 않습니다.
※ 진행 상황은 기기와 iCloud 에 저장됩니다. iCloud 를 끄고 앱을 삭제하면 진행 데이터도 삭제됩니다.

문의: https://github.com/sangmin082/slot_defence/issues""",
    },
    "en-US": {
        "name": 'Slot Defense: Merge & Spin',
        "subtitle": 'Random Defense · Merge · Luck',
        "whatsNew": """Version 1.1.0
- Boss Rush: a new mode with a boss every wave. Compete by bosses defeated
- Awakening: power up max-level units through 3 more stages
- Daily Seed: everyone plays the same spins, with a daily leaderboard
- Seasonal limited events and skins (spring, summer, Halloween, winter)
- Hero Skin Pack: 3 exclusive skins (cosmetic only)
- German, French, Spanish and Portuguese (Brazil) support""",
        "promotionalText": 'Spin to summon heroes and merge your way to Mythic! Blessings, Fever Time and Golden Goblins make every run different. 150 stages, Endless and Daily modes — offline.',
        "keywords": 'random defense,merge,tower defense,td,luck,strategy,offline,idle,spin,fantasy,hero,mage,archer',
        "description": """Spin. Summon. Merge!
Slot Defense is a fantasy random-defense game where every spin can turn the tide.

Spin the 3-reel magic slot and the symbols you land summon Swordsmen, Archers, Mages and Bombers onto the battlefield. Merge three identical units into a stronger grade and hold back the endless march of enemies circling your castle!

■ EASY TO PLAY
- One tap to spin — units are summoned automatically
- Merge 3 units of the same type and grade into the next grade
- Portrait, one-handed play with short, snackable runs

■ LUCK MEETS STRATEGY
- Swordsman, Archer, Mage, Bomber — four distinct unit types
- WILD and Lucky Seven symbols for thrilling comebacks
- Managing your 6×3 grid is the key to victory
- More than 100 enemies on the field and it's game over — stay sharp!

■ FIVE GRADES, FROM COMMON TO MYTHIC
- Common (gray) → Rare (blue) → Hero (purple) → Legend (orange) → Mythic (red)
- Higher grades unlock flashier attacks and effects

■ EVERY RUN IS DIFFERENT
- Blessings: pick 1 of 3 blessings as you clear waves and craft your own build
- Fever Time: fill the flame gauge by defeating enemies for a burst of attack speed
- Golden Goblin: catch the treasure goblin before it runs away for bonus gold
- Squad Bonus: field more of the same unit to make them stronger
- Hero Traits: from Hero grade, Swordsman Whirlwind, Archer Volley, Mage Big Blast, Bomber Stun Shell
- Combos: chain kills for combo bonus gold
- Weekly Events: special rules that change every week, with milestone rewards

■ PLENTY TO PLAY
- Campaign: 10 chapters × 15 stages — 150 stages in total
- Endless mode: how many waves can you survive? Compete on Game Center
- Boss Rush: a boss every wave — compete by bosses defeated
- Daily Seed: everyone gets the exact same spins each day, with a daily leaderboard
- Daily Missions & Check-in: clear missions and check in every day to earn gems
- Codex & Achievements: collect units and monsters, earn 30 Game Center achievements
- iCloud sync: keep your progress across devices
- Skins: change your heroes' look with gems, and earn limited skins in seasonal events

■ GROW STRONGER
- Spend gems on permanent unit and slot upgrades, then Awaken max-level units
- Gems are earned through play only — never sold for money

■ PLAY YOUR WAY
- No account, no server — play offline
- Your progress stays on your device and your own iCloud
- Rewarded ads are always optional
- One-time "Remove Ads" purchase removes interstitial and banner ads

Note: The slot in Slot Defense is a fantasy summoning device. There is no real-money wagering and nothing of real-world value can be won. Slot spins are never sold for money.
Note: Progress is stored on your device and in iCloud. If iCloud is off, deleting the app also deletes your progress.

Support: https://github.com/sangmin082/slot_defence/issues""",
    },
}

# 일본어·번체 중국어 스토어 문구 (scripts/store_l10n.json)
for _locale, _text in json.loads((pathlib.Path(__file__).resolve().parent / "store_l10n.json").read_text()).items():
    LOCALES[_locale] = {key: _text[key] for key in
                        ("name", "subtitle", "whatsNew", "promotionalText", "keywords", "description")}

REVIEW_NOTES = """No account or login is needed. The app works fully offline.

How to play: tap "▶ 플레이" (Play) on the home screen to start stage 1-1. A short tutorial explains the game. Tap the big "SPIN" button at the bottom to spin the 3-reel slot; the symbols summon units onto the 6x3 grid. Drag a unit onto another unit of the same type and grade to merge three into a higher grade. Units attack enemies walking around the path. The stage is lost if more than 100 enemies are on the field.

About the slot (age rating "Simulated Gambling: None"): it is not a casino game. It is a fantasy summoning mechanic only (sword, bow, staff, bomb, WILD and seven symbols). There is no real-money wagering, nothing of real-world value can be won, and spins are never sold for money. Spins cost in-game gold earned during the battle only. Gems (meta currency) are earned through play only and are not sold. There is no betting, no wager amount, no payout table, no casino games, chips or coins; the result of a spin only decides which defender units appear on the battlefield (similar to a random unit draw in a tower-defense game).

In-app purchase (non-consumable): "광고 제거" (Remove Ads) in the "상점" (Shop) screen on the home screen. "구매 복원" (Restore Purchases) is in the Shop screen and in "설정" (Settings).

Ads: rewarded ads are always optional (revive, double reward, free spin, extra daily attempt). Interstitial ads appear at most once every 3 games, never before the 4th cleared stage. A small banner is shown on menu screens only (never during battle). Remove Ads removes interstitial and banner ads.

Tracking: the App Tracking Transparency permission request is shown right after the first launch (after the Google consent form in the EEA/UK, if required), before the Google Mobile Ads SDK is started and before any ad is requested. No tracking data is collected before the user answers.

Other in-battle features: every few waves the battle pauses and offers a choice of 3 "blessings" (temporary in-run bonuses; tap one to continue). A once-per-day check-in popup on the home screen grants free gems (earned only, never sold).

New in 1.0.1: "주간 이벤트" (Weekly Event) card on the home screen (unlocks after clearing chapter 1) with weekly special rules and gem milestones; "도감" (Codex) tile on the home screen with units, monsters and achievements; unit skins bought with earned gems only (Upgrade screen → tap a unit), never sold for money and never random; Game Center achievements; a "기록 자랑하기" (Share) button on the result screen that shares an image through the system share sheet. Local notifications (check-in reminder, weekly event) are only scheduled after the user allows them; permission is requested after the 3rd victory and can be turned off in Settings."""

SCREENSHOT_DIR = ROOT / "docs" / "screenshots" / "iphone"
STORE_SCREENSHOT_DIR = ROOT / "docs" / "screenshots" / "store"
IAP_SCREENSHOT = SCREENSHOT_DIR / "8_shop.png"

AGE_RATING = {
    "alcoholTobaccoOrDrugUseOrReferences": "NONE", "contests": "NONE", "gamblingSimulated": "NONE",
    "gunsOrOtherWeapons": "NONE", "medicalOrTreatmentInformation": "NONE", "profanityOrCrudeHumor": "NONE",
    "sexualContentGraphicAndNudity": "NONE", "sexualContentOrNudity": "NONE", "horrorOrFearThemes": "NONE",
    "matureOrSuggestiveThemes": "NONE", "violenceCartoonOrFantasy": "INFREQUENT_OR_MILD", "violenceRealistic": "NONE",
    "violenceRealisticProlongedGraphicOrSadistic": "NONE",
    "gambling": False, "unrestrictedWebAccess": False, "lootBox": False, "advertising": True,
    "ageAssurance": False, "healthOrWellnessTopics": False, "messagingAndChat": False,
    "parentalControls": False, "userGeneratedContent": False,
}

done, failed = [], []


def call(method, path, params=None, body=None):
    return asc.call(method, path, params, body, soft=True)


def step(label, fn):
    try:
        result = fn()
        done.append(label)
        print(f"완료: {label}")
        return result
    except ApiError as e:
        failed.append(label)
        print(f"::warning::{label} 실패: {str(e)[:500]}")
        if "associated" in str(e):
            for found in sorted(set(re.findall(r'"(?:code|detail)" : "([^"]+)"', str(e)))):
                print(f"  원인: {found}")
    except Exception as e:  # 한 단계가 죽어도 나머지는 계속한다
        failed.append(label)
        print(f"::warning::{label} 실패: {type(e).__name__}: {str(e)[:300]}")
    return None


def ref(kind, ident):
    return {"data": {"type": kind, "id": ident}}


# ---------------------------------------------------------------- 파일 올리기

def upload(kind, attributes, relationships, path):
    """예약 → 조각 올리기 → 확정"""
    data = path.read_bytes()
    made = call("POST", f"/v1/{kind}", body={"data": {
        "type": kind,
        "attributes": {"fileName": path.name, "fileSize": len(data), **attributes},
        "relationships": relationships,
    }})["data"]
    for op in made["attributes"]["uploadOperations"]:
        req = urllib.request.Request(op["url"], data=data[op["offset"]:op["offset"] + op["length"]],
                                     method=op["method"])
        for header in op.get("requestHeaders") or []:
            req.add_header(header["name"], header["value"])
        try:
            urllib.request.urlopen(req).read()
        except urllib.error.HTTPError as e:
            raise ApiError(f"{path.name} 올리기 실패 ({e.code})")
    call("PATCH", f"/v1/{kind}/{made['id']}", body={"data": {
        "type": kind, "id": made["id"],
        "attributes": {"uploaded": True, "sourceFileChecksum": hashlib.md5(data).hexdigest()},
    }})
    return made["id"]


# ---------------------------------------------------------------- 단계들

def app_version():
    """project.yml 의 MARKETING_VERSION"""
    text = (ROOT / "project.yml").read_text()
    return re.search(r'MARKETING_VERSION:\s*"?([0-9.]+)', text).group(1)


def editable_version(app_id, target):
    """target 버전을 고칠 수 있는 상태로 돌려준다. 없으면 만든다. 돌려주는 값: (버전, 첫 버전인지)"""
    versions = call("GET", f"/v1/apps/{app_id}/appStoreVersions",
                    {"filter[platform]": "IOS", "limit": 20})["data"]
    states = ("PREPARE_FOR_SUBMISSION", "DEVELOPER_REJECTED", "REJECTED", "METADATA_REJECTED", "INVALID_BINARY")
    first = not any(v["attributes"].get("versionString") != target for v in versions)
    for version in versions:
        state = version["attributes"].get("appVersionState") or version["attributes"].get("appStoreState")
        if state in states:
            if version["attributes"].get("versionString") != target:
                call("PATCH", f"/v1/appStoreVersions/{version['id']}", body={"data": {
                    "type": "appStoreVersions", "id": version["id"], "attributes": {"versionString": target}}})
                print(f"고칠 수 있는 버전의 번호를 {target}(으)로 바꿨습니다")
            return version, first
    if any(v["attributes"].get("versionString") == target for v in versions):
        raise ApiError(f"버전 {target}은(는) 이미 심사 중이거나 출시됐습니다 — project.yml 의 MARKETING_VERSION 을 올리세요")
    made = call("POST", "/v1/appStoreVersions", body={"data": {
        "type": "appStoreVersions",
        "attributes": {"platform": "IOS", "versionString": target},
        "relationships": {"app": ref("apps", app_id)},
    }})["data"]
    print(f"새 버전 {target}을(를) 만들었습니다")
    return made, first


def set_version_texts(version_id, first):
    """버전 현지화(설명·키워드·지원 URL). 돌려주는 값: locale → 현지화 ID"""
    existing = {loc["attributes"]["locale"]: loc["id"] for loc in call(
        "GET", f"/v1/appStoreVersions/{version_id}/appStoreVersionLocalizations", {"limit": 50})["data"]}
    ids = {}
    for locale, text in LOCALES.items():
        attributes = {"description": text["description"], "keywords": text["keywords"],
                      "promotionalText": text["promotionalText"], "supportUrl": SUPPORT_URL,
                      # AdMob 이 app-ads.txt 를 찾는 개발자 웹사이트
                      "marketingUrl": MARKETING_URL}
        if not first:
            attributes["whatsNew"] = text["whatsNew"]
        # 계정의 기본 한국어 로케일이 ko가 아니라 ko-KR로 잡혀 있을 수도 있다
        match = next((key for key in existing if key == locale or key.split("-")[0] == locale), None)

        def apply(locale=locale, attributes=attributes, match=match):
            if match:
                call("PATCH", f"/v1/appStoreVersionLocalizations/{existing[match]}", body={"data": {
                    "type": "appStoreVersionLocalizations", "id": existing[match], "attributes": attributes}})
                return existing[match]
            return call("POST", "/v1/appStoreVersionLocalizations", body={"data": {
                "type": "appStoreVersionLocalizations",
                "attributes": {"locale": locale, **attributes},
                "relationships": {"appStoreVersion": ref("appStoreVersions", version_id)},
            }})["data"]["id"]

        ids[locale] = step(f"스토어 설명({locale})", apply)
    return ids


def set_app_info(app_id):
    infos = call("GET", f"/v1/apps/{app_id}/appInfos")["data"]
    info = next((i for i in infos if (i["attributes"].get("state") or i["attributes"].get("appStoreState"))
                 not in ("READY_FOR_DISTRIBUTION", "READY_FOR_SALE")), infos[0])
    info_id = info["id"]

    step("카테고리(게임 › 전략·캐주얼)", lambda: call("PATCH", f"/v1/appInfos/{info_id}", body={"data": {
        "type": "appInfos", "id": info_id,
        "relationships": {
            "primaryCategory": ref("appCategories", "GAMES"),
            "primarySubcategoryOne": ref("appCategories", "GAMES_STRATEGY"),
            "primarySubcategoryTwo": ref("appCategories", "GAMES_CASUAL"),
        }}}))

    def localizations():
        locs = call("GET", f"/v1/appInfos/{info_id}/appInfoLocalizations", {"limit": 50})["data"]
        for loc in locs:
            locale = loc["attributes"]["locale"]
            text = LOCALES.get(locale) or LOCALES.get(locale.split("-")[0])
            if not text:
                continue
            wanted = text.get("name", STORE_NAME)
            print(f"{locale} 현재 앱 이름: '{loc['attributes'].get('name')}' / 원하는 이름: '{wanted}'")
            attributes = {"subtitle": text["subtitle"], "privacyPolicyUrl": PRIVACY_URL, "name": wanted}
            try:
                call("PATCH", f"/v1/appInfoLocalizations/{loc['id']}", body={"data": {
                    "type": "appInfoLocalizations", "id": loc["id"], "attributes": attributes}})
            except ApiError:
                # 영어 이름이 이미 쓰이고 있으면 이름만 빼고 다시
                if "name" not in attributes:
                    raise
                attributes.pop("name")
                call("PATCH", f"/v1/appInfoLocalizations/{loc['id']}", body={"data": {
                    "type": "appInfoLocalizations", "id": loc["id"], "attributes": attributes}})
                print(f"::warning::{locale} 앱 이름 '{wanted}'은 쓸 수 없어 기존 이름 '{loc['attributes'].get('name')}'을 둡니다")
        # 영어(미국) 등 아직 없는 언어는 새로 만든다
        have = {loc["attributes"]["locale"].split("-")[0] for loc in locs}
        for locale, text in LOCALES.items():
            if locale.split("-")[0] in have:
                continue
            body = {"locale": locale, "subtitle": text["subtitle"], "privacyPolicyUrl": PRIVACY_URL,
                    "name": text.get("name", STORE_NAME)}
            try:
                call("POST", "/v1/appInfoLocalizations", body={"data": {
                    "type": "appInfoLocalizations", "attributes": body,
                    "relationships": {"appInfo": ref("appInfos", info_id)}}})
            except ApiError:
                body["name"] = text.get("name", STORE_NAME) + " Game"
                call("POST", "/v1/appInfoLocalizations", body={"data": {
                    "type": "appInfoLocalizations", "attributes": body,
                    "relationships": {"appInfo": ref("appInfos", info_id)}}})
            print(f"{locale} 언어를 추가했습니다")
    step("앱 이름·부제·개인정보 처리방침 URL", localizations)

    def age_rating():
        declaration = call("GET", f"/v1/appInfos/{info_id}/ageRatingDeclaration")["data"]
        attributes = dict(AGE_RATING)
        for _ in range(len(AGE_RATING) + 20):
            try:
                call("PATCH", f"/v1/ageRatingDeclarations/{declaration['id']}", body={"data": {
                    "type": "ageRatingDeclarations", "id": declaration["id"], "attributes": attributes}})
                return
            except ApiError as e:
                text = str(e)
                # 새로 생긴 필수 항목은 '아니오'로 채우고, 이 API 버전에 없는 항목은 빼고 다시 보낸다
                required = [key for key in re.findall(r"value for the attribute '(\w+)'", text)
                            if key not in attributes]
                unknown = [key for key in attributes if re.search(rf"['\"/]{key}['\"]", text)]
                if required:
                    for key in required:
                        attributes[key] = False
                elif unknown:
                    for key in unknown:
                        # 예/아니오로 넣었는데 틀렸다면 단계형 항목이다
                        if attributes[key] is False and key not in AGE_RATING:
                            attributes[key] = "NONE"
                        else:
                            attributes.pop(key)
                else:
                    raise
        raise ApiError("연령 등급 항목을 맞추지 못했습니다")
    step("연령 등급 설문(해당 없음, 광고 있음)", age_rating)


def set_free_price(app_id):
    points = call("GET", f"/v1/apps/{app_id}/appPricePoints", {"filter[territory]": "KOR", "limit": 200})["data"]
    free = next(p for p in points if float(p["attributes"]["customerPrice"]) == 0)
    call("POST", "/v1/appPriceSchedules", body={
        "data": {"type": "appPriceSchedules", "relationships": {
            "app": ref("apps", app_id),
            "baseTerritory": ref("territories", "KOR"),
            "manualPrices": {"data": [{"type": "appPrices", "id": "${price}"}]},
        }},
        "included": [{"type": "appPrices", "id": "${price}", "attributes": {"startDate": None},
                      "relationships": {"appPricePoint": ref("appPricePoints", free["id"])}}],
    })


def territory_of(item):
    """territoryAvailability가 가리키는 지역 코드"""
    linked = ((item.get("relationships") or {}).get("territory") or {}).get("data")
    if linked:
        return linked["id"]
    try:
        raw = item["id"] + "=" * (-len(item["id"]) % 4)
        return json.loads(base64.b64decode(raw)).get("t")
    except Exception:
        return None


def set_availability(app_id, territories):
    """전 지역에서 팔되 EXCLUDED_TERRITORIES는 뺀다"""
    try:
        call("GET", f"/v1/apps/{app_id}/appAvailabilityV2")
        exists = True
    except ApiError:
        exists = False
    if not exists:
        call("POST", "/v2/appAvailabilities", body={
            "data": {"type": "appAvailabilities", "attributes": {"availableInNewTerritories": True},
                     "relationships": {
                         "app": ref("apps", app_id),
                         "territoryAvailabilities": {"data": [
                             {"type": "territoryAvailabilities", "id": "${" + t + "}"} for t in territories]},
                     }},
            "included": [{"type": "territoryAvailabilities", "id": "${" + t + "}",
                          "attributes": {"available": t not in EXCLUDED_TERRITORIES},
                          "relationships": {"territory": ref("territories", t)}} for t in territories],
        })
    # 만들어진 뒤의 실제 상태를 읽어서, 빠져야 할 지역이 켜져 있으면 끈다
    items = call("GET", f"/v2/appAvailabilities/{app_id}/territoryAvailabilities",
                 {"limit": 200, "include": "territory"})["data"]
    seen = set()
    for item in items:
        code = territory_of(item)
        if code in EXCLUDED_TERRITORIES:
            seen.add(code)
            if item["attributes"].get("available"):
                call("PATCH", f"/v1/territoryAvailabilities/{item['id']}", body={"data": {
                    "type": "territoryAvailabilities", "id": item["id"], "attributes": {"available": False}}})
    missing = EXCLUDED_TERRITORIES - seen
    if missing:
        raise ApiError(f"판매 지역 목록에서 {sorted(missing)}을(를) 확인하지 못했습니다 — 웹에서 확인해 주세요")
    after = call("GET", f"/v2/appAvailabilities/{app_id}/territoryAvailabilities",
                 {"limit": 200, "include": "territory"})["data"]
    on = [territory_of(i) for i in after if i["attributes"].get("available")]
    if EXCLUDED_TERRITORIES & set(on):
        raise ApiError("중국 본토가 아직 판매 지역에 있습니다")
    print(f"판매 지역 {len(on)}곳, 제외: {sorted(EXCLUDED_TERRITORIES)}")


def find_iaps(app_id, bundle_id):
    """IAPS 순서대로 인앱결제 ID 목록"""
    found = asc.find_iaps(app_id)
    ids = []
    for spec in asc.IAPS:
        product = found.get(bundle_id + spec["suffix"])
        if product is None:
            print(f"::warning::{spec['name']} 인앱결제가 아직 없습니다 (iOS TestFlight 워크플로가 만든다)")
            continue
        ids.append((spec, product["id"]))
    if not ids:
        raise ApiError("인앱결제가 하나도 없습니다")
    return ids


def set_iap_review(spec, iap):
    call("PATCH", f"/v2/inAppPurchases/{iap}", body={"data": {
        "type": "inAppPurchases", "id": iap,
        "attributes": {"reviewNote": f"Tap \"상점\" (Shop) on the home screen. "
                                     f"The product \"{spec['name']}\" is listed there with its price. "
                                     f"\"구매 복원\" (Restore Purchases) is on the same screen and in Settings."}}})
    try:
        old = call("GET", f"/v2/inAppPurchases/{iap}/appStoreReviewScreenshot")["data"]
        if old:
            return  # 이미 올렸다
    except ApiError:
        pass
    upload("inAppPurchaseAppStoreReviewScreenshots", {},
           {"inAppPurchaseV2": ref("inAppPurchases", iap)}, IAP_SCREENSHOT)


def attach_build(app_id, version_id, target):
    """target 버전으로 올라온, 처리가 끝난 가장 최근 빌드를 붙인다"""
    builds = call("GET", "/v1/builds", {"filter[app]": app_id, "filter[processingState]": "VALID",
                                        "filter[preReleaseVersion.version]": target,
                                        "sort": "-uploadedDate", "limit": 5})["data"]
    if not builds:
        recent = call("GET", "/v1/builds", {"filter[app]": app_id, "sort": "-uploadedDate", "limit": 5,
                                            "include": "preReleaseVersion"})
        versions = {i["id"]: i["attributes"].get("version") for i in recent.get("included") or []}
        for item in recent["data"]:
            pre = ((item.get("relationships") or {}).get("preReleaseVersion") or {}).get("data") or {}
            print(f"  최근 빌드 {item['attributes'].get('version')}: 버전 {versions.get(pre.get('id'), '?')}, "
                  f"처리 상태 {item['attributes'].get('processingState')}")
        raise ApiError(f"버전 {target}으로 처리가 끝난 빌드가 없습니다 — iOS TestFlight 를 돌리고 10~30분 뒤 다시 실행하세요")
    recent = call("GET", "/v1/builds", {"filter[app]": app_id, "sort": "-uploadedDate", "limit": 3})["data"]
    for item in recent:
        print(f"  최근 업로드 빌드 {item['attributes'].get('version')}: 처리 상태 {item['attributes'].get('processingState')}")
    build = builds[0]
    call("PATCH", f"/v1/appStoreVersions/{version_id}/relationships/build", body=ref("builds", build["id"]))
    print(f"빌드 {build['attributes'].get('version')}을 붙였습니다")


def enable_game_center(version_id):
    """이 버전에서 Game Center 를 켠다 (업적·리더보드가 이 버전과 함께 심사된다)"""
    try:
        current = call("GET", f"/v1/appStoreVersions/{version_id}/gameCenterAppVersion").get("data")
    except ApiError:
        current = None
    if current:
        print("이 버전에는 이미 Game Center 가 켜져 있습니다")
        return
    call("POST", "/v1/gameCenterAppVersions", body={"data": {
        "type": "gameCenterAppVersions",
        "relationships": {"appStoreVersion": ref("appStoreVersions", version_id)},
    }})
    print("이 버전의 Game Center 를 켰습니다")


def contact_from_other_apps(version_id):
    """같은 계정의 다른 앱에 저장된 심사 연락처를 가져온다(로그에는 찍지 않는다)"""
    keys = ("contactFirstName", "contactLastName", "contactPhone", "contactEmail")
    try:
        for app in call("GET", "/v1/apps", {"limit": 50})["data"]:
            for version in call("GET", f"/v1/apps/{app['id']}/appStoreVersions", {"limit": 5})["data"]:
                if version["id"] == version_id:
                    continue
                try:
                    found = call("GET", f"/v1/appStoreVersions/{version['id']}/appStoreReviewDetail")["data"]
                except ApiError:
                    continue
                if found and found["attributes"].get("contactPhone"):
                    print("심사 연락처는 계정의 다른 앱에 저장된 것을 그대로 씁니다")
                    return {key: found["attributes"][key] for key in keys if found["attributes"].get(key)}
    except ApiError:
        pass
    return {}


def set_review_detail(version_id):
    try:
        detail = call("GET", f"/v1/appStoreVersions/{version_id}/appStoreReviewDetail")["data"]
    except ApiError:
        detail = None
    attributes = {"demoAccountRequired": False, "notes": REVIEW_NOTES}
    if detail:
        call("PATCH", f"/v1/appStoreReviewDetails/{detail['id']}", body={"data": {
            "type": "appStoreReviewDetails", "id": detail["id"], "attributes": attributes}})
    else:
        # 연락처의 이름·이메일은 계정 소유자 것으로 채운다(로그에는 찍지 않는다). 전화번호는 웹에서 넣어야 한다
        users = call("GET", "/v1/users", {"limit": 200})["data"]
        owner = next((u["attributes"] for u in users if "ACCOUNT_HOLDER" in (u["attributes"].get("roles") or [])),
                     None)
        if owner:
            attributes.update({"contactFirstName": owner.get("firstName"), "contactLastName": owner.get("lastName"),
                               "contactEmail": owner.get("username")})
        attributes.update(contact_from_other_apps(version_id))
        if not attributes.get("contactPhone"):
            raise ApiError("심사 연락처 전화번호가 필요합니다 — App Store Connect의 '앱 심사 정보'에 연락처를 "
                           "한 번 저장한 뒤 이 워크플로를 다시 실행해 주세요")
        call("POST", "/v1/appStoreReviewDetails", body={"data": {
            "type": "appStoreReviewDetails", "attributes": attributes,
            "relationships": {"appStoreVersion": ref("appStoreVersions", version_id)},
        }})


def media_set(localization_id, kind, type_key, type_value, child):
    """스크린샷/미리보기 세트를 찾거나 만들고, 안에 든 것을 비운다"""
    sets = call("GET", f"/v1/appStoreVersionLocalizations/{localization_id}/{kind}", {"limit": 50})["data"]
    current = next((s for s in sets if s["attributes"].get(type_key) == type_value), None)
    if current is None:
        return call("POST", f"/v1/{kind}", body={"data": {
            "type": kind, "attributes": {type_key: type_value},
            "relationships": {"appStoreVersionLocalization": ref("appStoreVersionLocalizations", localization_id)},
        }})["data"]["id"]
    for old in call("GET", f"/v1/{kind}/{current['id']}/{child}", {"limit": 50})["data"]:
        call("DELETE", f"/v1/{child}/{old['id']}")
    return current["id"]


def upload_screenshots(localization_id, locale="ko"):
    folder = STORE_SCREENSHOT_DIR if locale == "ko" else ROOT / "docs" / "screenshots" / f"store_{locale}"
    shots = sorted(folder.glob("*.png"))[:10]
    if not shots:
        raise ApiError(f"{SCREENSHOT_DIR}에 스크린샷이 없습니다")
    set_id = media_set(localization_id, "appScreenshotSets", "screenshotDisplayType", "APP_IPHONE_67",
                       "appScreenshots")
    for shot in shots:
        upload("appScreenshots", {}, {"appScreenshotSet": ref("appScreenshotSets", set_id)}, shot)
    print(f"스크린샷 {len(shots)}장")


def report_media(localization_id):
    """올린 스크린샷·미리보기를 애플이 처리했는지 본다"""
    for kind, child in (("appScreenshotSets", "appScreenshots"), ("appPreviewSets", "appPreviews")):
        for group in call("GET", f"/v1/appStoreVersionLocalizations/{localization_id}/{kind}", {"limit": 50})["data"]:
            states = []
            for item in call("GET", f"/v1/{kind}/{group['id']}/{child}", {"limit": 50})["data"]:
                delivery = item["attributes"].get("assetDeliveryState") or {}
                states.append(delivery.get("state") or "?")
                for error in delivery.get("errors") or []:
                    print(f"::warning::{child} 처리 오류: {error}")
            print(f"{child}: {states}")


_STORE_L10N = json.loads((pathlib.Path(__file__).resolve().parent / "store_l10n.json").read_text())
IAP_EN = {
    "iap": {"name": "Remove Ads", "description": "Removes interstitial and banner ads"},
    "iap_skinpack": {"name": "Hero Skin Pack", "description": "3 exclusive skins (cosmetic only)"},
}


def iap_names(spec):
    key = spec.get("l10n_key", "iap")
    return {"en-US": IAP_EN[key], **{locale: text[key] for locale, text in _STORE_L10N.items() if key in text}}


def set_iap_localizations(spec, iap):
    have = {loc["attributes"]["locale"] for loc in
            call("GET", f"/v2/inAppPurchases/{iap}/inAppPurchaseLocalizations", {"limit": 50})["data"]}
    for locale, text in iap_names(spec).items():
        if locale in have:
            continue
        call("POST", "/v1/inAppPurchaseLocalizations", body={"data": {
            "type": "inAppPurchaseLocalizations",
            "attributes": {"locale": locale, "name": text["name"][:30], "description": text["description"][:45]},
            "relationships": {"inAppPurchaseV2": ref("inAppPurchases", iap)}}})
        print(f"인앱결제 {locale} 이름을 추가했습니다")


def submit_iap(iap):
    state = call("GET", f"/v2/inAppPurchases/{iap}")["data"]["attributes"].get("state")
    print(f"인앱결제 상태: {state}")
    if state in ("WAITING_FOR_REVIEW", "IN_REVIEW", "APPROVED"):
        return
    call("POST", "/v1/inAppPurchaseSubmissions", body={"data": {
        "type": "inAppPurchaseSubmissions",
        "relationships": {"inAppPurchaseV2": ref("inAppPurchases", iap)}}})


def draft_submission(app_id, version_id):
    """앱 버전을 넣은 심사 제출 초안(아직 제출 안 함)을 만들거나 찾는다"""
    open_states = "READY_FOR_REVIEW,UNRESOLVED_ISSUES"
    current = call("GET", "/v1/reviewSubmissions",
                   {"filter[app]": app_id, "filter[state]": open_states, "filter[platform]": "IOS"})["data"]
    if current:
        submission = current[0]["id"]
    else:
        submission = call("POST", "/v1/reviewSubmissions", body={"data": {
            "type": "reviewSubmissions", "attributes": {"platform": "IOS"},
            "relationships": {"app": ref("apps", app_id)}}})["data"]["id"]
    items = call("GET", f"/v1/reviewSubmissions/{submission}/items",
                 {"limit": 50, "include": "appStoreVersion,appEvent"})["data"]
    linked = {(kind, ((item.get("relationships") or {}).get(kind) or {}).get("data", {}).get("id"))
              for item in items for kind in ("appStoreVersion", "appEvent")
              if ((item.get("relationships") or {}).get(kind) or {}).get("data")}
    if ("appStoreVersion", version_id) not in linked:
        call("POST", "/v1/reviewSubmissionItems", body={"data": {
            "type": "reviewSubmissionItems",
            "relationships": {"reviewSubmission": ref("reviewSubmissions", submission),
                              "appStoreVersion": ref("appStoreVersions", version_id)}}})
    # 초안 상태의 앱 내 이벤트도 같은 제출에 넣는다 (앱이 한 번 승인된 뒤에만 된다).
    # 반려된 이벤트는 다시 넣지 않는다 (예: 매주 반복되는 '주간 이벤트'는 가이드라인 2.3.13 으로 반려됨)
    for event in call("GET", f"/v1/apps/{app_id}/appEvents", {"limit": 50})["data"]:
        if event["attributes"].get("eventState") not in ("DRAFT", "READY_FOR_REVIEW"):
            continue
        if event["attributes"].get("referenceName") == "Weekly Events":
            continue
        if ("appEvent", event["id"]) in linked:
            continue
        try:
            call("POST", "/v1/reviewSubmissionItems", body={"data": {
                "type": "reviewSubmissionItems",
                "relationships": {"reviewSubmission": ref("reviewSubmissions", submission),
                                  "appEvent": ref("appEvents", event["id"])}}})
            print(f"앱 내 이벤트 '{event['attributes'].get('referenceName')}' 를 제출에 넣었습니다")
        except ApiError as e:
            print(f"::warning::앱 내 이벤트를 제출에 넣지 못했습니다: {' '.join(str(e).split())[:800]}")
    return submission


def finish_submission(submission):
    result = call("PATCH", f"/v1/reviewSubmissions/{submission}", body={"data": {
        "type": "reviewSubmissions", "id": submission, "attributes": {"submitted": True}}})
    print(f"심사 제출 상태: {result['data']['attributes'].get('state')}")


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--bundle-id", required=True)
    parser.add_argument("--no-screenshots", action="store_true", help="스크린샷을 다시 올리지 않는다")
    parser.add_argument("--submit", action="store_true", help="준비가 끝나면 심사에 제출한다")
    parser.add_argument("--require-iaps", action="store_true",
                        help="인앱결제를 함께 넣지 못하면 앱 버전도 제출하지 않는다")
    args = parser.parse_args()

    app = asc.find_app(args.bundle_id)
    if app is None:
        raise SystemExit("::error::App Store Connect에 앱이 없습니다. 먼저 iOS TestFlight 워크플로의 안내를 따라 주세요")
    app_id = app["id"]

    target = app_version()
    version, first = step(f"버전 {target} 준비", lambda: editable_version(app_id, target)) or (None, True)
    territories = step("지역 목록", lambda: [t["id"] for t in call("GET", "/v1/territories", {"limit": 200})["data"]])

    step("콘텐츠 권리(제3자 콘텐츠 없음)", lambda: call("PATCH", f"/v1/apps/{app_id}", body={"data": {
        "type": "apps", "id": app_id,
        "attributes": {"contentRightsDeclaration": "DOES_NOT_USE_THIRD_PARTY_CONTENT"}}}))
    step("가격(무료)", lambda: set_free_price(app_id))
    if territories:
        step("판매 지역(중국 본토 제외)", lambda: set_availability(app_id, territories))
    set_app_info(app_id)

    iaps = step("인앱결제 찾기", lambda: find_iaps(app_id, args.bundle_id)) or []
    for spec, iap in iaps:
        step(f"인앱결제 심사 메모·스크린샷({spec['name']})", lambda spec=spec, iap=iap: set_iap_review(spec, iap))
        step(f"인앱결제 이름(언어별, {spec['name']})", lambda spec=spec, iap=iap: set_iap_localizations(spec, iap))

    localizations = {}
    if version:
        version_id = version["id"]
        step("저작권 표시", lambda: call("PATCH", f"/v1/appStoreVersions/{version_id}", body={"data": {
            "type": "appStoreVersions", "id": version_id, "attributes": {"copyright": COPYRIGHT}}}))
        localizations = set_version_texts(version_id, first)
        step("빌드 연결", lambda: attach_build(app_id, version_id, target))
        step("심사 메모·연락처", lambda: set_review_detail(version_id))
        step("Game Center(이 버전)", lambda: enable_game_center(version_id))
        if localizations.get("ko") and not args.no_screenshots:
            step("스크린샷(6.9형)", lambda: upload_screenshots(localizations["ko"]))
            # 언어별 스크린샷이 있으면 올린다 (없는 언어는 한국어 스크린샷이 쓰인다)
            for locale, loc_id in localizations.items():
                folder = ROOT / "docs" / "screenshots" / f"store_{locale}"
                if locale != "ko" and loc_id and folder.exists():
                    step(f"스크린샷({locale})", lambda loc_id=loc_id, locale=locale: upload_screenshots(loc_id, locale))
        if localizations.get("ko"):
            step("스크린샷 처리 상태", lambda: report_media(localizations["ko"]))
        if args.submit:
            # 처음 심사받는 인앱결제는 앱 버전과 같은 제출에 들어가야 한다:
            # 버전을 넣은 초안을 먼저 만들고 → 인앱결제를 제출하고 → 초안을 제출한다
            submission = step("심사 제출 초안(앱 버전)", lambda: draft_submission(app_id, version_id))
            iap_failed = []
            for spec, iap in iaps:
                before = len(failed)
                step(f"인앱결제 심사 제출({spec['name']})", lambda iap=iap: submit_iap(iap))
                if len(failed) > before:
                    iap_failed.append(spec["name"])
            if submission and iap_failed and args.require_iaps:
                print(f"::warning::인앱결제({', '.join(iap_failed)})를 넣지 못해 앱 버전 제출을 멈췄습니다. "
                      "App Store Connect 버전 페이지의 '앱 내 구입 및 구독'에 넣고 제출하세요 (초안은 만들어 둠)")
                failed.append("앱 버전 심사 제출 (인앱결제를 넣지 못해 멈춤)")
            elif submission:
                step("앱 버전 심사 제출", lambda: finish_submission(submission))

    lines = ["## App Store 출시 준비", "", f"앱 ID {app_id}", "", "### 끝난 것"]
    lines += [f"- {label}" for label in done]
    if failed:
        lines += ["", "### 실패한 것 (로그의 경고 참고)"] + [f"- {label}" for label in failed]
    lines += [
        "", "### 웹에서 직접 해야 하는 것 (API로 못 함)",
        "- **앱 개인정보 보호**(App Privacy) 설문: docs/store_listing.md 의 답변대로",
        "- **유료 앱 계약·세금·은행 정보** (인앱결제를 팔려면 필요)",
        "- 심사 연락처 전화번호가 없다는 경고가 있으면 **앱 심사 정보**에 한 번 저장",
    ]
    if not args.submit:
        lines.append("- 내용을 확인한 뒤 이 워크플로를 submit 켜고 다시 실행 (또는 웹에서 **심사에 추가 → 제출**)")
    asc.summary("\n".join(lines))


if __name__ == "__main__":
    main()
