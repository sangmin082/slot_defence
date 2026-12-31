#!/usr/bin/env python3
"""App Store Connect 라이브 운영 준비 (API).

- Game Center 업적: achievements.json 그대로 만들고 이름·설명·배지 그림을 올린다.
  이미 있는 업적은 건너뛴다. 업적은 앱 버전 심사 때 함께 심사된다
  (버전 페이지의 Game Center 항목에 업적이 들어가 있어야 한다).
- 앱 내 이벤트(In-App Event): '주간 이벤트'를 초안으로 만든다.
  이벤트는 앱이 한 번 승인된 뒤에만 심사에 낼 수 있어서, 제출은 웹에서 한다.

필요한 환경 변수: ASC_KEY_ID, ASC_ISSUER_ID, ASC_KEY_PATH
"""

import argparse
import datetime
import hashlib
import json
import pathlib
import urllib.error
import urllib.request

import asc
from asc import ApiError

ROOT = pathlib.Path(__file__).resolve().parent.parent
DATA = ROOT / "SlotDefenseCore/Sources/SlotDefenseCore/Resources/Data"
BADGES = ROOT / "docs/achievements"
EVENT_ART = ROOT / "docs/app_event"
STORE_L10N = json.loads((ROOT / "scripts/store_l10n.json").read_text())
DATA_L10N = json.loads((ROOT / "SlotDefense/Resources/data_l10n.json").read_text())

done, failed = [], []


def call(method, path, params=None, body=None):
    return asc.call(method, path, params, body, soft=True)


def step(label, fn):
    try:
        result = fn()
        done.append(label)
        return result
    except ApiError as e:
        failed.append(label)
        print(f"::warning::{label} 실패: {' '.join(str(e).split())[:1500]}")
        return None


def ref(kind, ident):
    return {"data": {"type": kind, "id": ident}}


def upload(kind, attributes, relationships, path, checksum=True):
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
    done_attributes = {"uploaded": True}
    if checksum:
        done_attributes["sourceFileChecksum"] = hashlib.md5(data).hexdigest()
    call("PATCH", f"/v1/{kind}/{made['id']}", body={"data": {
        "type": kind, "id": made["id"], "attributes": done_attributes}})
    return made["id"]


# ---------------------------------------------------------------- Game Center 업적

def game_center_detail(app_id):
    try:
        detail = call("GET", f"/v1/apps/{app_id}/gameCenterDetail")["data"]
    except ApiError:
        detail = None
    if detail:
        return detail
    return call("POST", "/v1/gameCenterDetails", body={"data": {
        "type": "gameCenterDetails", "relationships": {"app": ref("apps", app_id)}}})["data"]


def ensure_achievement(detail_id, bundle_id, spec, existing):
    vendor = f"{bundle_id}.ach_{spec['id']}"
    achievement = existing.get(vendor)
    if achievement is None:
        achievement = call("POST", "/v1/gameCenterAchievements", body={"data": {
            "type": "gameCenterAchievements",
            "attributes": {"referenceName": spec["nameEn"], "vendorIdentifier": vendor,
                           "points": spec["points"], "showBeforeEarned": True, "repeatable": False},
            "relationships": {"gameCenterDetail": ref("gameCenterDetails", detail_id)},
        }})["data"]
        print(f"업적 {vendor} 를 만들었습니다")
    have = call("GET", f"/v1/gameCenterAchievements/{achievement['id']}/localizations", {"limit": 10})["data"]
    have_locales = {item["attributes"]["locale"]: item for item in have}
    badge = BADGES / f"{spec['id']}.png"
    texts = [("ko", spec["nameKo"], spec["descKo"]), ("en-US", spec["nameEn"], spec["descEn"])]
    for locale, key in (("ja", "ja"), ("zh-Hant", "zh-Hant"), ("de-DE", "de"), ("fr-FR", "fr"), ("es-ES", "es"), ("pt-BR", "pt-BR")):
        table = DATA_L10N.get(key, {})
        texts.append((locale, table.get(spec["nameEn"], spec["nameEn"]), table.get(spec["descEn"], spec["descEn"])))
    for locale, name, desc in texts:
        localization = have_locales.get(locale)
        if localization is not None and (localization["attributes"].get("name") != name[:30]
                                         or localization["attributes"].get("beforeEarnedDescription") != desc[:200]):
            # 이름·설명을 바꿨으면 고친다 (예: 'Jackpot' 같은 도박 용어를 뺐을 때)
            try:
                call("PATCH", f"/v1/gameCenterAchievementLocalizations/{localization['id']}", body={"data": {
                    "type": "gameCenterAchievementLocalizations", "id": localization["id"],
                    "attributes": {"name": name[:30], "beforeEarnedDescription": desc[:200],
                                   "afterEarnedDescription": desc[:200]}}})
                print(f"업적 {vendor} {locale} 이름을 고쳤습니다")
            except ApiError as e:
                print(f"::warning::업적 {vendor} {locale} 이름 수정 실패: {str(e)[:200]}")
        if localization is None:
            localization = call("POST", "/v1/gameCenterAchievementLocalizations", body={"data": {
                "type": "gameCenterAchievementLocalizations",
                "attributes": {"locale": locale, "name": name[:30],
                               "beforeEarnedDescription": desc[:200], "afterEarnedDescription": desc[:200]},
                "relationships": {"gameCenterAchievement": ref("gameCenterAchievements", achievement["id"])},
            }})["data"]
        if badge.exists():
            try:
                image = call("GET", f"/v1/gameCenterAchievementLocalizations/{localization['id']}/gameCenterAchievementImage").get("data")
            except ApiError:
                image = None
            state = ((image or {}).get("attributes", {}).get("assetDeliveryState") or {}).get("state")
            if image and state in ("AWAITING_UPLOAD", "FAILED", None):
                # 지난번에 예약만 하고 확정하지 못한 그림: 지우고 다시 올린다
                call("DELETE", f"/v1/gameCenterAchievementImages/{image['id']}")
                image = None
            if not image:
                upload("gameCenterAchievementImages", {},
                       {"gameCenterAchievementLocalization": ref("gameCenterAchievementLocalizations", localization["id"])},
                       badge, checksum=False)


def ensure_achievements(app_id, bundle_id):
    specs = json.loads((DATA / "achievements.json").read_text())["achievements"]
    total = sum(spec["points"] for spec in specs)
    if total > 1000:
        raise SystemExit(f"::error::업적 점수 합계 {total} 가 1000 을 넘습니다")
    detail = step("Game Center 켜기", lambda: game_center_detail(app_id))
    if not detail:
        return
    existing = step("기존 업적 찾기", lambda: {
        item["attributes"]["vendorIdentifier"]: item
        for item in call("GET", f"/v1/gameCenterDetails/{detail['id']}/gameCenterAchievements", {"limit": 200})["data"]
    }) or {}
    for spec in specs:
        step(f"업적 {spec['id']}", lambda spec=spec: ensure_achievement(detail["id"], bundle_id, spec, existing))


# ---------------------------------------------------------------- 앱 내 이벤트

EVENT = {
    "reference": "Weekly Events",
    "badge": "CHALLENGE",
    "deep_link": "slotdefense://event",
    "texts": {
        "ko": ("주간 이벤트", "매주 바뀌는 특별 규칙으로 도전하세요", "궁수 주간, 질주 주간, 축복 주간… 매주 월요일 새 규칙! 웨이브를 돌파하고 마일스톤 보석을 받아 가세요."),
        "en-US": ("Weekly Events", "New special rules every week", "Archer Week, Speed Week, Blessing Week… new rules every Monday. Push through waves for milestone gem rewards."),
        **{locale: (text["app_event"]["name"], text["app_event"]["short"], text["app_event"]["long"])
           for locale, text in STORE_L10N.items()},
    },
}


# 설날 한정 (2027-02-01 ~ 02-14, 한국 시간). 게임 안에서는 events.json 의 lunarNewYear2027 (5·6주차)
LUNAR_EVENT = {
    "reference": "Lunar New Year 2027",
    "badge": "SPECIAL_EVENT",
    "deep_link": "slotdefense://event",
    "priority": "HIGH",
    "art": "lunar_new_year",
    # 한국 시간 0시 = 전날 15시 UTC. 노출은 시작 14일 전부터(애플 최대)
    "schedule": {"publishStart": "2027-01-17T15:00:00Z", "eventStart": "2027-01-31T15:00:00Z",
                 "eventEnd": "2027-02-14T14:59:00Z"},
    "texts": {
        "ko": ("새해 복 축제", "설날 2주 한정 이벤트! 한정 스킨을 받아 가세요",
               "골드 30% 추가, 황금 고블린 대량 출현! 20웨이브를 넘으면 한정 스킨 '설빔 궁수'를 드려요. 2월 14일까지."),
        "en-US": ("Lunar New Year Festival", "Two weeks only: earn a limited skin!",
                  "30% more gold and golden goblins everywhere! Clear wave 20 for the limited Hanbok Archer skin. Until Feb 14."),
        "ja": ("旧正月フェスティバル", "旧正月2週間限定！限定スキンをゲット",
               "ゴールド30%アップ、黄金ゴブリン大量出現！ウェーブ20突破で限定スキン「韓服の射手」をプレゼント。2月14日まで。"),
        "zh-Hant": ("新春慶典", "新春兩週限定！領取限定造型",
                    "金幣多得30%，黃金哥布林大量出沒！突破第20波即可獲得限定造型「韓服弓箭手」。活動至2月14日。"),
    },
}


def season(reference, art, start_utc, end_utc, publish_utc, texts):
    """2주 한정 시즌 이벤트 (시각은 한국 시간 0시 = 전날 15시 UTC)"""
    return {"reference": reference, "badge": "SPECIAL_EVENT", "deep_link": "slotdefense://event", "priority": "HIGH",
            "art": art, "schedule": {"publishStart": publish_utc, "eventStart": start_utc, "eventEnd": end_utc},
            "texts": texts}


# 게임 안에서는 events.json 의 weeks 로 열린다. 키 → App Store 앱 내 이벤트
SEASONAL_EVENTS = {
    "lunar": LUNAR_EVENT,
    "spring": season("Blossom Festival 2027", "spring", "2027-04-04T15:00:00Z", "2027-04-18T14:59:00Z", "2027-03-21T15:00:00Z", {
        "ko": ("벚꽃 축제", "봄 2주 한정! 한정 스킨 '벚꽃 검사'", "검사 심볼이 자주 나오고 축복을 4개 중에 골라요. 20웨이브를 넘으면 한정 스킨 '벚꽃 검사'를 드려요."),
        "en-US": ("Blossom Festival", "Two weeks of spring: a limited skin!", "Swordsman symbols appear often and you pick from 4 blessings. Clear wave 20 for the limited Blossom Swordsman skin."),
        "ja": ("桜まつり", "春の2週間限定！限定スキン「桜の剣士」", "剣士のシンボルがよく出て、祝福を4つから選べます。ウェーブ20突破で限定スキン「桜の剣士」をプレゼント。"),
        "zh-Hant": ("櫻花祭", "春季兩週限定！限定造型「櫻花劍士」", "劍士符號頻繁出現，祝福可從4個中挑選。突破第20波即可獲得限定造型「櫻花劍士」。"),
    }),
    "summer": season("Summer Splash 2027", "summer", "2027-07-25T15:00:00Z", "2027-08-08T14:59:00Z", "2027-07-11T15:00:00Z", {
        "ko": ("한여름 축제", "여름 2주 한정! 한정 스킨 '바캉스 폭탄병'", "적이 빨라지는 대신 골드를 40% 더! 20웨이브를 넘으면 한정 스킨 '바캉스 폭탄병'을 드려요."),
        "en-US": ("Summer Splash", "Two weeks of summer: a limited skin!", "Faster enemies but 40% more gold! Clear wave 20 for the limited Beach Bomber skin."),
        "ja": ("真夏フェス", "夏の2週間限定！限定スキン「バカンス爆弾兵」", "敵が速くなる代わりにゴールド40%アップ！ウェーブ20突破で限定スキン「バカンス爆弾兵」をプレゼント。"),
        "zh-Hant": ("盛夏祭", "夏季兩週限定！限定造型「度假炸彈兵」", "敵人變快，但金幣多得40%！突破第20波即可獲得限定造型「度假炸彈兵」。"),
    }),
    "halloween": season("Halloween Night 2027", "halloween", "2027-10-24T15:00:00Z", "2027-11-07T14:59:00Z", "2027-10-10T15:00:00Z", {
        "ko": ("할로윈 밤", "할로윈 2주 한정! 한정 스킨 '호박 마법사'", "유령과 박쥐가 몰려와요! 20웨이브를 넘으면 한정 스킨 '호박 마법사'를 드려요."),
        "en-US": ("Halloween Night", "Two weeks of Halloween: a limited skin!", "Ghosts and bats swarm in! Clear wave 20 for the limited Pumpkin Mage skin."),
        "ja": ("ハロウィンナイト", "ハロウィン2週間限定！限定スキン「かぼちゃ魔法使い」", "幽霊とコウモリが押し寄せる！ウェーブ20突破で限定スキン「かぼちゃ魔法使い」をプレゼント。"),
        "zh-Hant": ("萬聖夜", "萬聖節兩週限定！限定造型「南瓜法師」", "幽靈與蝙蝠蜂擁而至！突破第20波即可獲得限定造型「南瓜法師」。"),
    }),
    "winter": season("Winter Festival 2027", "winter", "2027-12-19T15:00:00Z", "2028-01-02T14:59:00Z", "2027-12-05T15:00:00Z", {
        "ko": ("겨울 축제", "연말 2주 한정! 한정 스킨 '산타 검사'", "시작 골드 넉넉, 골드 30% 추가, 황금 고블린 출현! 20웨이브를 넘으면 한정 스킨 '산타 검사'를 드려요."),
        "en-US": ("Winter Festival", "Two holiday weeks: a limited skin!", "Extra starting gold, 30% more gold and golden goblins! Clear wave 20 for the limited Santa Swordsman skin."),
        "ja": ("ウィンターフェス", "年末2週間限定！限定スキン「サンタ剣士」", "開始ゴールドたっぷり、ゴールド30%アップ、黄金ゴブリン出現！ウェーブ20突破で限定スキン「サンタ剣士」。"),
        "zh-Hant": ("冬日祭", "年末兩週限定！限定造型「聖誕劍士」", "起始金幣充足、金幣多得30%、黃金哥布林出沒！突破第20波即可獲得限定造型「聖誕劍士」。"),
    }),
}


# ---------------------------------------------------------------- 리더보드

LEADERBOARDS = [
    {"suffix": ".endless_wave", "ref": "Endless best wave", "key": "endless_wave",
     "ko": "무한 모드 최고 웨이브", "en": "Endless: Best Wave"},
    {"suffix": ".daily_wave", "ref": "Daily challenge wave", "key": "daily_wave",
     "ko": "데일리 챌린지 웨이브", "en": "Daily Challenge Wave"},
    # 주간 이벤트: 매주 월요일 0시(한국 시간 = 일요일 15시 UTC)에 새로 시작하는 반복 리더보드
    {"suffix": ".event_wave", "ref": "Weekly event wave", "key": "event_wave", "weekly": True,
     "ko": "주간 이벤트 최고 웨이브", "en": "Weekly Event: Best Wave"},
    # 오늘의 시드: 매일 0시(한국 시간)에 새로 시작하는 반복 리더보드 (1.1.0)
    {"suffix": ".daily_seed", "ref": "Daily seed wave", "key": "daily_seed", "daily": True,
     "ko": "오늘의 시드 웨이브", "en": "Daily Seed: Wave"},
    {"suffix": ".boss_rush", "ref": "Boss rush bosses", "key": "boss_rush",
     "ko": "보스 러시 처치 수", "en": "Boss Rush: Bosses Defeated"},
]


def weekly_start():
    """다음 월요일 0시 KST (= 일요일 15:00 UTC)"""
    now = datetime.datetime.now(datetime.timezone.utc)
    days = (6 - now.weekday()) % 7
    start = (now + datetime.timedelta(days=days)).replace(hour=15, minute=0, second=0, microsecond=0)
    if start <= now:
        start += datetime.timedelta(days=7)
    return start.strftime("%Y-%m-%dT%H:%M:%SZ")


def daily_start():
    """다음 0시 KST (= 15:00 UTC)"""
    now = datetime.datetime.now(datetime.timezone.utc)
    start = now.replace(hour=15, minute=0, second=0, microsecond=0)
    if start <= now:
        start += datetime.timedelta(days=1)
    return start.strftime("%Y-%m-%dT%H:%M:%SZ")


def ensure_leaderboards(app_id, bundle_id):
    detail = game_center_detail(app_id)
    existing = {b["attributes"].get("vendorIdentifier"): b for b in
                call("GET", f"/v1/gameCenterDetails/{detail['id']}/gameCenterLeaderboards", {"limit": 50})["data"]}
    for spec in LEADERBOARDS:
        vendor = bundle_id + spec["suffix"]
        board = existing.get(vendor)
        if board is None:
            attributes = {"referenceName": spec["ref"], "vendorIdentifier": vendor,
                          "defaultFormatter": "INTEGER", "submissionType": "BEST_SCORE", "scoreSortType": "DESC"}
            if spec.get("weekly"):
                attributes.update({"recurrenceStartDate": weekly_start(), "recurrenceDuration": "PT168H",
                                   "recurrenceRule": "FREQ=DAILY;INTERVAL=7"})
            if spec.get("daily"):
                attributes.update({"recurrenceStartDate": daily_start(), "recurrenceDuration": "PT24H",
                                   "recurrenceRule": "FREQ=DAILY;INTERVAL=1"})
            board = call("POST", "/v1/gameCenterLeaderboards", body={"data": {
                "type": "gameCenterLeaderboards", "attributes": attributes,
                "relationships": {"gameCenterDetail": ref("gameCenterDetails", detail["id"])}}})["data"]
            print(f"리더보드 {vendor} 를 만들었습니다")
        have = {loc["attributes"]["locale"] for loc in
                call("GET", f"/v1/gameCenterLeaderboards/{board['id']}/localizations", {"limit": 10})["data"]}
        names = {"ko": spec["ko"], "en-US": spec["en"],
                 **{locale: text["leaderboards"][spec["key"]] for locale, text in STORE_L10N.items()}}
        for locale, name in names.items():
            if locale in have:
                continue
            call("POST", "/v1/gameCenterLeaderboardLocalizations", body={"data": {
                "type": "gameCenterLeaderboardLocalizations",
                "attributes": {"locale": locale, "name": name[:30]},
                "relationships": {"gameCenterLeaderboard": ref("gameCenterLeaderboards", board["id"])}}})
        step_note.append(vendor)


step_note = []


def next_monday(today):
    return today + datetime.timedelta(days=(7 - today.weekday()) % 7 or 7)


def territories():
    items = call("GET", "/v1/territories", {"limit": 200})["data"]
    return [t["id"] for t in items if t["id"] not in asc.EXCLUDED_TERRITORIES]


def ensure_event(app_id, weeks, spec=EVENT):
    events = call("GET", f"/v1/apps/{app_id}/appEvents", {"limit": 50})["data"]
    for event in events:
        if event["attributes"].get("referenceName") != spec["reference"]:
            continue
        state = event["attributes"].get("eventState")
        if state in ("DRAFT", "READY_FOR_REVIEW", "REJECTED"):
            print("앱 내 이벤트 초안이 이미 있습니다 — 그림·문구만 확인합니다")
            return event
        if state not in ("PAST", "ARCHIVED"):
            print(f"앱 내 이벤트가 이미 제출·게시됐습니다 ({state}) — 새로 만들지 않습니다")
            return None
    if "schedule" in spec:
        schedule = dict(spec["schedule"])
    else:
        # 이벤트는 심사(보통 하루~이틀)를 거쳐야 하므로 다다음 월요일에 시작, 일주일 전부터 노출
        start = next_monday(datetime.date.today()) + datetime.timedelta(days=7)
        end = start + datetime.timedelta(days=min(31, weeks * 7) - 1)
        publish = max(start - datetime.timedelta(days=7), datetime.date.today() + datetime.timedelta(days=1))
        stamp = lambda day, hour=0: f"{day.isoformat()}T{hour:02d}:00:00Z"
        schedule = {"publishStart": stamp(publish), "eventStart": stamp(start), "eventEnd": stamp(end, 23)}
    return call("POST", "/v1/appEvents", body={"data": {
        "type": "appEvents",
        "attributes": {
            "referenceName": spec["reference"], "badge": spec["badge"], "deepLink": spec["deep_link"],
            "primaryLocale": "ko", "priority": spec.get("priority", "NORMAL"), "purpose": "APPROPRIATE_FOR_ALL_USERS",
            "purchaseRequirement": "NO_COST_ASSOCIATED",
            "territorySchedules": [{"territories": territories(), **schedule}],
        },
        "relationships": {"app": ref("apps", app_id)},
    }})["data"]


def ensure_event_texts(event, spec=EVENT):
    art = EVENT_ART / spec["art"] if "art" in spec else EVENT_ART
    have = call("GET", f"/v1/appEvents/{event['id']}/localizations", {"limit": 10})["data"]
    have_locales = {item["attributes"]["locale"]: item for item in have}
    for locale, (name, short, long) in spec["texts"].items():
        localization = have_locales.get(locale)
        attributes = {"name": name[:30], "shortDescription": short[:50], "longDescription": long[:120]}
        if localization is None:
            localization = call("POST", "/v1/appEventLocalizations", body={"data": {
                "type": "appEventLocalizations", "attributes": {"locale": locale, **attributes},
                "relationships": {"appEvent": ref("appEvents", event["id"])},
            }})["data"]
        else:
            call("PATCH", f"/v1/appEventLocalizations/{localization['id']}", body={"data": {
                "type": "appEventLocalizations", "id": localization["id"], "attributes": attributes}})
        shots = call("GET", f"/v1/appEventLocalizations/{localization['id']}/appEventScreenshots")["data"]
        kinds = set()
        for shot in shots:
            state = (shot["attributes"].get("assetDeliveryState") or {}).get("state")
            if state in ("AWAITING_UPLOAD", "FAILED", None):
                call("DELETE", f"/v1/appEventScreenshots/{shot['id']}")
            else:
                kinds.add(shot["attributes"].get("appEventAssetType"))
        for kind, file in (("EVENT_CARD", "card_1920x1080.png"), ("EVENT_DETAILS_PAGE", "details_1080x1920.png")):
            path = art / file
            if kind not in kinds and path.exists():
                upload("appEventScreenshots", {"appEventAssetType": kind},
                       {"appEventLocalization": ref("appEventLocalizations", localization["id"])}, path, checksum=False)


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--bundle-id", required=True)
    parser.add_argument("--no-achievements", action="store_true")
    parser.add_argument("--no-event", action="store_true")
    parser.add_argument("--lunar", action="store_true", help="설날 한정 앱 내 이벤트 초안")
    parser.add_argument("--seasonal", default="", help="시즌 이벤트 키(쉼표로 여러 개): spring,summer,halloween,winter")
    parser.add_argument("--weeks", type=int, default=4, help="앱 내 이벤트 기간 (최대 31일)")
    args = parser.parse_args()

    app = asc.find_app(args.bundle_id)
    if app is None:
        raise SystemExit("::error::App Store Connect에 앱이 없습니다")
    app_id = app["id"]
    if not args.no_achievements:
        step("리더보드(언어별 이름, 주간 이벤트 반복)", lambda: ensure_leaderboards(app_id, args.bundle_id))
        ensure_achievements(app_id, args.bundle_id)
    if not args.no_event:
        event = step("앱 내 이벤트 초안", lambda: ensure_event(app_id, args.weeks))
        if event:
            step("앱 내 이벤트 문구·그림", lambda: ensure_event_texts(event))
    keys = [key.strip() for key in args.seasonal.split(",") if key.strip()] + (["lunar"] if args.lunar else [])
    for key in keys:
        spec = SEASONAL_EVENTS[key]
        made = step(f"시즌 앱 내 이벤트 초안: {key}", lambda: ensure_event(app_id, 2, spec))
        if made:
            step(f"시즌 앱 내 이벤트 문구·그림: {key}", lambda: ensure_event_texts(made, spec))

    lines = ["## 라이브 운영 준비", "", "### 끝난 것"] + [f"- {label}" for label in done if not label.startswith("업적 ")]
    made = [label for label in done if label.startswith("업적 ")]
    if made:
        lines.append(f"- 업적 {len(made)}개 확인")
    if failed:
        lines += ["", "### 실패한 것 (로그의 경고 참고)"] + [f"- {label}" for label in failed]
    lines += [
        "", "### 웹에서 할 것",
        "- 다음 앱 버전 페이지 → **Game Center** 에서 업적·리더보드를 버전에 넣고 함께 심사 제출",
        "- 설날 앱 내 이벤트 초안은 1.0.2 와 같은 심사 제출에 들어간다 (release.py)",
    ]
    asc.summary("\n".join(lines))


if __name__ == "__main__":
    main()
