#!/usr/bin/env python3
"""App Store Connect 상태 보기 (읽기만 한다): 앱 버전, 심사 제출과 그 항목, 앱 내 이벤트."""
import sys
sys.path.insert(0, "scripts")
import asc  # noqa: E402

BUNDLE = "com.slotdefense.game"


def get(path, params=None):
    return asc.call("GET", path, params)


def main():
    app = get("/v1/apps", {"filter[bundleId]": BUNDLE})["data"][0]
    app_id = app["id"]
    print("## 앱 버전")
    for v in get(f"/v1/apps/{app_id}/appStoreVersions", {"limit": 5})["data"]:
        a = v["attributes"]
        print(f"- {a['versionString']}: appStoreState={a.get('appStoreState')} appVersionState={a.get('appVersionState')} releaseType={a.get('releaseType')}")
    print("## 심사 제출")
    subs = get(f"/v1/apps/{app_id}/reviewSubmissions", {"limit": 5, "include": "items"})
    for s in subs["data"]:
        a = s["attributes"]
        print(f"- {s['id']}: state={a.get('state')} submitted={a.get('submittedDate')}")
        items = get(f"/v1/reviewSubmissions/{s['id']}/items", {"include": "appStoreVersion,appEvent"})
        for it in items["data"]:
            rel = {k: (v.get("data") or {}).get("id") for k, v in it.get("relationships", {}).items() if isinstance(v, dict) and v.get("data")}
            print(f"    - item {it['id']}: state={it['attributes'].get('state')} {rel}")
    print("## 앱 내 이벤트")
    for e in get(f"/v1/apps/{app_id}/appEvents", {"limit": 20})["data"]:
        a = e["attributes"]
        print(f"- {e['id']} {a.get('referenceName')}: {a.get('eventState')}")


if __name__ == "__main__":
    main()
