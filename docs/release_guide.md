# 출시 가이드

마지막 갱신: 2026-12-15

## 지금 상태

| 항목 | 상태 |
|---|---|
| 게임 기능 (캠페인 150스테이지, 무한, 데일리, 미션, 출석, 축복·피버·황금 고블린·조합·영웅 특성·콤보) | ✅ |
| Core 테스트 78개, iOS 빌드 CI, 스크린샷 자동 촬영 | ✅ |
| 밸런스 시뮬레이터 튜닝 ([balance_report.md](balance_report.md)) | ✅ |
| 서명·번들 ID·App Store Connect 앱 레코드·TestFlight 업로드 | ✅ (커밋 메시지 `[testflight]` 로 자동) |
| 스토어 문구(한국어·영어)·키워드·스크린샷 10장·가격·판매 지역·연령 등급·인앱결제 심사 정보·심사 메모 | ✅ App Store Connect 에 업로드 완료 (2026-12-15, 버전 1.0.0, 빌드 39 연결) |
| AdMob 실 광고 ID | ❌ **사람이 해야 함** (지금 Release 빌드도 테스트 광고) |
| App Privacy 설문, 유료 앱 계약 | ❌ **사람이 해야 함** (웹 전용) |
| 실기기 플레이 확인 | ❌ **사람이 해야 함** |

## 사람이 해야 하는 일 (순서대로)

### 1. TestFlight 로 실기기 플레이 (30분~)
TestFlight 앱에서 최신 빌드를 받아 1-1 부터 몇 스테이지 해 보기.
- 튜토리얼, 축복 선택, 피버, 황금 고블린, 합성, 결과 화면, 상점(광고 제거 구매는 샌드박스) 확인
- 너무 어렵거나 쉬운 곳, 어색한 연출이 있으면 Claude 에게 알려 주기

### 2. AdMob 실 광고 ID 넣기 (10분, 웹) — 출시 전 필수
1. https://apps.admob.com → 앱 추가 → iOS → "앱 스토어에 아직 없음" → 이름 "슬롯디펜스"
2. 광고 단위 3개: **보상형**, **전면**, **배너**
3. GitHub 저장소 Settings → Secrets and variables → Actions → New repository secret

| Secret | 값 |
|---|---|
| `ADMOB_APP_ID_IOS` | `ca-app-pub-XXXX~YYYY` (앱 ID) |
| `ADMOB_REWARDED_IOS` | 보상형 광고 단위 ID |
| `ADMOB_INTERSTITIAL_IOS` | 전면 광고 단위 ID |
| `ADMOB_BANNER_IOS` | 배너 광고 단위 ID |

4. AdMob → 개인정보 보호 및 메시지 → **GDPR 메시지** 만들기 (유럽 사용자 동의 창)
5. Claude 에게 "TestFlight 다시 올려줘" (또는 커밋 메시지에 `[testflight]`) → 실 광고 ID 로 빌드됨

실 ID 는 Release 빌드에만 들어가고, Debug 빌드·저장소 파일은 항상 Google 테스트 ID 입니다.
app-ads.txt 는 sangmin082.github.io 에 이미 있습니다(다른 AdMob 계정을 쓰면 그 게시자 ID 추가 필요).

### 3. 브랜치를 main 에 병합 (1분)
작업 브랜치 `claude/funny-pascal-3r8636` → `main`. 이유:
- 개인정보 처리방침·지원 URL(`.../blob/main/docs/privacy_policy.md`, `support.md`)이 main 에 있어야 열림 — **심사에서 확인함**
- Actions 탭의 "Run workflow" 버튼은 main 에 워크플로가 있어야 보임

### 4. App Store Connect 웹에서만 되는 것 (15분)
https://appstoreconnect.apple.com → 슬롯디펜스
- **앱 개인정보 보호(App Privacy)** 설문: [store_listing.md](store_listing.md) 의 답변대로
  (AdMob: 기기 ID·광고 데이터·제품 상호작용 수집, 추적에 사용)
- **비즈니스 → 유료 앱 계약·세금·은행 정보** (광고 제거 인앱결제 판매에 필요. 이미 했다면 생략)
- 스토어 정보 화면에서 Claude 가 올린 설명·스크린샷 확인, 연령 등급 확인
- 심사 연락처(이름·전화·이메일)가 비어 있다는 경고가 나오면 **앱 심사 정보**에 입력

### 5. 심사 제출
2~4 가 끝나고 실 광고 ID 빌드가 TestFlight 에 올라간 뒤 (지금 연결된 빌드 39 는 테스트 광고 빌드라 제출하면 안 됨 —
새 빌드를 올린 뒤 `[store]` 또는 워크플로를 다시 실행하면 최신 빌드로 바뀜):
- Actions → **App Store 출시 준비** → Run workflow → `submit` 켜고 실행
- 또는 Claude 에게 "심사 제출해줘"

심사는 보통 1~3일. 반려되면 사유를 Claude 에게 붙여 주면 대응합니다.

## Claude 가 할 수 있는 것 (요청하면 바로)

- 커밋 메시지 `[testflight]` → 빌드 번호 자동 증가, 서명, TestFlight 업로드
- 커밋 메시지 `[store]` → 스토어 문구·스크린샷·가격·지역·연령 등급·인앱결제 심사 정보 업로드 (제출은 안 함)
- 밸런스 수정(JSON) + 시뮬레이터 재튜닝, 버그 수정, 스크린샷 재촬영

## 연령 등급 메모

슬롯 릴이 화면에 있어 심사에서 "모의 도박"으로 볼 수 있으므로 보수적으로 **모의 도박: 드물게/약하게**로 신고합니다.
등급이 올라가는 게 싫으면 `scripts/release.py` 의 `gamblingSimulated` 를 `"NONE"` 으로 바꾸세요
(근거는 `docs/store_listing.md`). 실제 돈·보상이 걸리지 않고, 스핀·보석은 현금 판매하지 않습니다.
