#!/usr/bin/env python3
"""App Store Connect API로 배포 준비를 자동화한다.

- 번들 ID가 없으면 등록한다.
- 인앱결제 상품(비소모성, 광고 제거)이 없으면 만든다: 이름·설명, 가격, 판매 지역.
- 앱 레코드가 있는지 확인한다(애플이 API로 앱 생성을 막아 두어 이것만은 웹에서 한 번 만들어야 한다).
- 계정 소유자·관리자를 내부 테스터 그룹에 넣는다.
- TestFlight에 올라간 가장 큰 빌드 번호 + 1을 다음 빌드 번호로 정한다.

환경 변수: ASC_KEY_ID, ASC_ISSUER_ID, ASC_KEY_PATH
"""

import argparse
import json
import os
import sys
import time
import urllib.error
import urllib.parse
import urllib.request

import jwt

API = "https://api.appstoreconnect.apple.com"


def token():
    with open(os.environ["ASC_KEY_PATH"]) as f:
        key = f.read()
    now = int(time.time())
    return jwt.encode(
        {"iss": os.environ["ASC_ISSUER_ID"], "iat": now, "exp": now + 1200, "aud": "appstoreconnect-v1"},
        key,
        algorithm="ES256",
        headers={"kid": os.environ["ASC_KEY_ID"], "typ": "JWT"},
    )


class ApiError(Exception):
    pass


def call(method, path, params=None, body=None, soft=False):
    url = API + path
    if params:
        url += "?" + urllib.parse.urlencode(params)
    data = json.dumps(body).encode() if body is not None else None
    # 애플 서버가 가끔 5xx를 낸다. 읽기 요청은 몇 번 다시 해 본다
    tries = 5 if method == "GET" else 1
    for attempt in range(tries):
        req = urllib.request.Request(url, data=data, method=method)
        req.add_header("Authorization", "Bearer " + token())
        req.add_header("Content-Type", "application/json")
        try:
            with urllib.request.urlopen(req) as res:
                text = res.read()
                return json.loads(text) if text else {}
        except urllib.error.HTTPError as e:
            detail = e.read().decode(errors="replace")
            if e.code >= 500 and attempt + 1 < tries:
                print(f"App Store Connect API {method} {path} ({e.code}) — 다시 시도합니다")
                time.sleep(15 * (attempt + 1))
                continue
            if soft:
                raise ApiError(f"{method} {path} ({e.code}): {detail}")
            sys.exit(f"::error::App Store Connect API {method} {path} 실패 ({e.code}): {detail}")


def ensure_bundle_id(identifier, name):
    try:
        found = call("GET", "/v1/bundleIds", {"filter[identifier]": identifier, "limit": 200}, soft=True)["data"]
    except ApiError as e:
        # 번들 ID는 한 번 등록하면 그대로다. 조회가 안 되면 이미 있다고 보고 넘어간다
        print(f"::warning::번들 ID 조회 실패(계속합니다): {str(e)[:200]}")
        return
    if any(b["attributes"]["identifier"] == identifier for b in found):
        print(f"번들 ID 있음: {identifier}")
        return
    ascii_name = "".join(ch for ch in name if ch.isascii() and (ch.isalnum() or ch == " ")).strip()
    call("POST", "/v1/bundleIds", body={"data": {"type": "bundleIds", "attributes": {
        "identifier": identifier,
        "name": ascii_name or identifier.split(".")[-1],
        "platform": "IOS",
    }}})
    print(f"번들 ID 등록함: {identifier}")


def find_app(identifier):
    apps = call("GET", "/v1/apps", {"filter[bundleId]": identifier})["data"]
    return next((a for a in apps if a["attributes"]["bundleId"] == identifier), None)


def next_build_number(app_id, minimum):
    builds = call("GET", "/v1/builds", {"filter[app]": app_id, "sort": "-version", "limit": 1})["data"]
    latest = max((int(b["attributes"]["version"]) for b in builds if b["attributes"]["version"].isdigit()), default=0)
    return max(latest + 1, minimum)


def ensure_internal_testers(app_id):
    """계정 소유자·관리자를 내부 테스터 그룹에 넣는다. 그룹은 모든 빌드를 자동으로 받는다.

    로그가 공개되므로 이메일은 찍지 않는다. 실패해도 업로드는 계속한다.
    """
    try:
        groups = call("GET", "/v1/betaGroups",
                      {"filter[app]": app_id, "filter[isInternalGroup]": "true", "limit": 50}, soft=True)["data"]
        if groups:
            group_id = groups[0]["id"]
        else:
            group_id = call("POST", "/v1/betaGroups", soft=True, body={"data": {
                "type": "betaGroups",
                "attributes": {"name": "Internal", "isInternalGroup": True, "hasAccessToAllBuilds": True},
                "relationships": {"app": {"data": {"type": "apps", "id": app_id}}},
            }})["data"]["id"]
            print("내부 테스터 그룹을 만들었습니다")
        users = call("GET", "/v1/users", {"limit": 200}, soft=True)["data"]
        owners = [u["attributes"] for u in users
                  if {"ACCOUNT_HOLDER", "ADMIN"} & set(u["attributes"].get("roles") or [])]
        testers = call("GET", f"/v1/betaGroups/{group_id}/betaTesters", {"limit": 200}, soft=True)["data"]
        present = {(t["attributes"].get("email") or "").lower() for t in testers}
        added = 0
        for user in owners:
            email = user.get("username") or ""
            if not email or email.lower() in present:
                continue
            call("POST", "/v1/betaTesters", soft=True, body={"data": {
                "type": "betaTesters",
                "attributes": {"email": email, "firstName": user.get("firstName") or "",
                               "lastName": user.get("lastName") or ""},
                "relationships": {"betaGroups": {"data": [{"type": "betaGroups", "id": group_id}]}},
            }})
            added += 1
        print(f"내부 테스터: 관리자 {len(owners)}명 중 {added}명을 새로 추가했습니다")
    except ApiError as e:
        print(f"::warning::내부 테스터 추가 실패(업로드는 계속합니다): {str(e)[:300]}")


# 앱 코드(SlotDefense/Services/IAPManager.swift)의 상품 ID와 같아야 한다
IAPS = [
    {"suffix": ".no_ads", "ref": "광고 제거", "krw": 5500,
     "name": "광고 제거", "description": "전면·배너 광고 제거 + 광고 없는 무료 스핀"},
    # 꾸미기 전용 (보석·스핀은 현금으로 팔지 않는다)
    {"suffix": ".skin_pack_1", "ref": "영웅 스킨 팩", "krw": 3300, "l10n_key": "iap_skinpack",
     "name": "영웅 스킨 팩", "description": "한정 스킨 3종 (꾸미기 전용, 능력치 변화 없음)"},
]
# 팔지 않는 지역 (중국 본토: 게임 판호가 필요)
EXCLUDED_TERRITORIES = {"CHN"}


def find_iaps(app_id):
    """productId → 인앱결제 객체"""
    found = call("GET", f"/v1/apps/{app_id}/inAppPurchasesV2", {"limit": 200}, soft=True)["data"]
    return {i["attributes"]["productId"]: i for i in found}


def ensure_iap(app_id, bundle_id, spec, existing):
    """인앱결제가 없으면 만들고 설명·가격·판매 지역을 넣는다. 실패해도 업로드는 계속한다.

    심사용 스크린샷과 심사 메모는 release.py가 올린다.
    """
    product_id = bundle_id + spec["suffix"]
    if product_id in existing:
        print(f"인앱결제 {product_id}: 이미 있습니다 (상태 {existing[product_id]['attributes'].get('state')})")
        return
    try:
        iap = call("POST", "/v2/inAppPurchases", soft=True, body={"data": {
            "type": "inAppPurchases",
            "attributes": {"name": spec["ref"], "productId": product_id,
                           "inAppPurchaseType": "NON_CONSUMABLE", "familySharable": False},
            "relationships": {"app": {"data": {"type": "apps", "id": app_id}}},
        }})["data"]["id"]
        print(f"인앱결제 {product_id}를 만들었습니다")
    except ApiError as e:
        print(f"::warning::인앱결제 {product_id} 생성 실패(업로드는 계속합니다): {str(e)[:300]}")
        return

    link = {"data": {"type": "inAppPurchases", "id": iap}}

    def localization():
        call("POST", "/v1/inAppPurchaseLocalizations", soft=True, body={"data": {
            "type": "inAppPurchaseLocalizations",
            "attributes": {"locale": "ko", "name": spec["name"], "description": spec["description"]},
            "relationships": {"inAppPurchaseV2": link},
        }})

    def price():
        points = call("GET", f"/v2/inAppPurchases/{iap}/pricePoints",
                      {"filter[territory]": "KOR", "limit": 200}, soft=True)["data"]
        match = [p for p in points if float(p["attributes"]["customerPrice"]) == float(spec["krw"])]
        if not match:
            raise ApiError(f"₩{spec['krw']} 가격 단계를 찾지 못했습니다")
        call("POST", "/v1/inAppPurchasePriceSchedules", soft=True, body={
            "data": {
                "type": "inAppPurchasePriceSchedules",
                "relationships": {
                    "inAppPurchase": link,
                    "baseTerritory": {"data": {"type": "territories", "id": "KOR"}},
                    "manualPrices": {"data": [{"type": "inAppPurchasePrices", "id": "${price}"}]},
                },
            },
            "included": [{
                "type": "inAppPurchasePrices", "id": "${price}",
                "attributes": {"startDate": None},
                "relationships": {
                    "inAppPurchaseV2": link,
                    "inAppPurchasePricePoint": {"data": {"type": "inAppPurchasePricePoints", "id": match[0]["id"]}},
                },
            }],
        })

    def availability():
        territories = call("GET", "/v1/territories", {"limit": 200}, soft=True)["data"]
        call("POST", "/v1/inAppPurchaseAvailabilities", soft=True, body={"data": {
            "type": "inAppPurchaseAvailabilities",
            "attributes": {"availableInNewTerritories": True},
            "relationships": {
                "inAppPurchase": link,
                "availableTerritories": {"data": [{"type": "territories", "id": t["id"]} for t in territories
                                                  if t["id"] not in EXCLUDED_TERRITORIES]},
            },
        }})

    for label, step in (("설명", localization), (f"가격 ₩{spec['krw']:,}", price), ("판매 지역", availability)):
        try:
            step()
            print(f"  {spec['name']} {label}: 완료")
        except ApiError as e:
            print(f"::warning::{spec['name']} {label} 실패(업로드는 계속합니다): {str(e)[:300]}")


def ensure_iaps(app_id, bundle_id):
    try:
        existing = find_iaps(app_id)
    except ApiError as e:
        print(f"::warning::인앱결제 목록 조회 실패(업로드는 계속합니다): {str(e)[:300]}")
        return
    for spec in IAPS:
        ensure_iap(app_id, bundle_id, spec, existing)


# 앱 코드(SlotDefense/Services/GameCenterManager.swift)의 리더보드 ID와 같아야 한다
LEADERBOARDS = [
    {"suffix": ".endless_wave", "ref": "Endless best wave", "ko": "무한 모드 최고 웨이브", "en": "Endless: Best Wave"},
    {"suffix": ".daily_wave", "ref": "Daily challenge wave", "ko": "데일리 챌린지 웨이브", "en": "Daily Challenge Wave"},
]


def ensure_game_center(app_id, bundle_id):
    """Game Center 를 켜고 리더보드 2개를 만든다. 실패해도 업로드는 계속한다."""
    try:
        try:
            detail = call("GET", f"/v1/apps/{app_id}/gameCenterDetail", soft=True)["data"]
        except ApiError:
            detail = None
        if not detail:
            detail = call("POST", "/v1/gameCenterDetails", soft=True, body={"data": {
                "type": "gameCenterDetails",
                "relationships": {"app": {"data": {"type": "apps", "id": app_id}}},
            }})["data"]
            print("Game Center 를 켰습니다")
        existing = call("GET", f"/v1/gameCenterDetails/{detail['id']}/gameCenterLeaderboards",
                        {"limit": 50}, soft=True)["data"]
        have = {b["attributes"].get("vendorIdentifier") for b in existing}
        for spec in LEADERBOARDS:
            vendor = bundle_id + spec["suffix"]
            if vendor in have:
                print(f"리더보드 {vendor}: 이미 있습니다")
                continue
            board = call("POST", "/v1/gameCenterLeaderboards", soft=True, body={"data": {
                "type": "gameCenterLeaderboards",
                "attributes": {"referenceName": spec["ref"], "vendorIdentifier": vendor,
                               "defaultFormatter": "INTEGER", "submissionType": "BEST_SCORE",
                               "scoreSortType": "DESC"},
                "relationships": {"gameCenterDetail": {"data": {"type": "gameCenterDetails", "id": detail["id"]}}},
            }})["data"]
            for locale, name in (("ko", spec["ko"]), ("en-US", spec["en"])):
                try:
                    call("POST", "/v1/gameCenterLeaderboardLocalizations", soft=True, body={"data": {
                        "type": "gameCenterLeaderboardLocalizations",
                        "attributes": {"locale": locale, "name": name},
                        "relationships": {"gameCenterLeaderboard": {"data": {"type": "gameCenterLeaderboards", "id": board["id"]}}},
                    }})
                except ApiError as e:
                    print(f"::warning::리더보드 {vendor} {locale} 이름 실패: {str(e)[:200]}")
            print(f"리더보드 {vendor} 를 만들었습니다")
    except ApiError as e:
        print(f"::warning::Game Center 리더보드 준비 실패(업로드는 계속합니다): {str(e)[:300]}")


def summary(text):
    path = os.environ.get("GITHUB_STEP_SUMMARY")
    if path:
        with open(path, "a") as f:
            f.write(text + "\n")
    print(text)


def output(name, value):
    path = os.environ.get("GITHUB_OUTPUT")
    if path:
        with open(path, "a") as f:
            f.write(f"{name}={value}\n")


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--bundle-id", required=True)
    parser.add_argument("--name", required=True, help="앱 레코드가 없을 때 안내할 이름")
    parser.add_argument("--min-build", type=int, default=1)
    parser.add_argument("--english-name", default="App")
    parser.add_argument("--allow-missing-app", action="store_true",
                        help="앱 레코드가 없어도 실패하지 않는다 (서명된 빌드까지만 만들고 업로드는 건너뜀)")
    args = parser.parse_args()

    ensure_bundle_id(args.bundle_id, args.english_name)

    app = find_app(args.bundle_id)
    if app is None:
        summary(
            "## App Store Connect에 앱을 한 번 만들어 주세요\n\n"
            "애플이 API로 앱 생성을 허용하지 않아 이 단계만 웹에서 해야 합니다(약 1분). "
            "번들 ID는 방금 등록해 두었습니다.\n\n"
            "1. https://appstoreconnect.apple.com/apps 에서 **+ → 신규 앱**\n"
            "2. 아래 값을 그대로 입력\n\n"
            f"| 항목 | 값 |\n|---|---|\n| 플랫폼 | iOS |\n| 이름 | {args.name} |\n"
            f"| 기본 언어 | 한국어 |\n| 번들 ID | {args.bundle_id} |\n| SKU | {args.bundle_id} |\n"
            "| 사용자 액세스 | 전체 액세스 |\n\n"
            "이름이 이미 쓰이고 있다고 나오면 뒤에 단어를 붙여 넣으세요 (예: 슬롯디펜스: 랜덤 디펜스).\n\n"
            "3. 이 워크플로를 다시 실행하세요."
        )
        if args.allow_missing_app:
            print("::warning::App Store Connect 에 앱이 아직 없습니다. 서명된 .ipa 까지만 만들고 업로드는 건너뜁니다.")
            output("app_exists", "false")
            output("build_number", args.min_build)
            return
        sys.exit(f"::error::App Store Connect에 {args.bundle_id} 앱이 없습니다. 실행 요약(Summary)의 안내를 따라 주세요.")

    ensure_internal_testers(app["id"])
    ensure_iaps(app["id"], args.bundle_id)
    ensure_game_center(app["id"], args.bundle_id)

    build = next_build_number(app["id"], args.min_build)
    print(f"앱 ID {app['id']}, 다음 빌드 번호 {build}")
    output("app_id", app["id"])
    output("app_exists", "true")
    output("build_number", build)


if __name__ == "__main__":
    main()
