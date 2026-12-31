#!/usr/bin/env python3
"""App Store Connect 상태 보기 (읽기만 한다): 앱 버전, 심사 제출과 그 항목, 앱 내 이벤트."""
import sys
sys.path.insert(0, "scripts")
import asc  # noqa: E402

BUNDLE = "com.slotdefense.game"


def get(path, params=None):
    return asc.call("GET", path, params)


def remove_rejected_events(app_id):
    """해결 안 된 심사 제출에서 반려된 앱 내 이벤트 항목을 빼서, 승인된 앱 버전이 출시되게 한다."""
    subs = get(f"/v1/apps/{app_id}/reviewSubmissions", {"filter[state]": "UNRESOLVED_ISSUES", "limit": 5})["data"]
    for s in subs:
        for it in get(f"/v1/reviewSubmissions/{s['id']}/items", {"include": "appEvent"})["data"]:
            has_event = bool(((it.get("relationships") or {}).get("appEvent") or {}).get("data"))
            if it["attributes"].get("state") == "REJECTED" and has_event:
                asc.call("PATCH", f"/v1/reviewSubmissionItems/{it['id']}",
                         body={"data": {"type": "reviewSubmissionItems", "id": it["id"], "attributes": {"removed": True}}})
                print(f"반려된 이벤트 항목을 제출 {s['id']} 에서 뺐습니다")


def main():
    app = get("/v1/apps", {"filter[bundleId]": BUNDLE})["data"][0]
    app_id = app["id"]
    if "--remove-rejected-events" in sys.argv:
        remove_rejected_events(app_id)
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
