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
| AdMob 실 광고 ID | ✅ Release.xcconfig 에 반영 (2026-12-15). GDPR 메시지만 AdMob 웹에서 확인 필요 |
| App Privacy 설문, 유료 앱 계약 | ❌ **사람이 해야 함** (웹 전용) |
| 실기기 플레이 확인 | ❌ **사람이 해야 함** |

## 사람이 해야 하는 일 (순서대로)

### 1. TestFlight 로 실기기 플레이 (30분~)
TestFlight 앱에서 최신 빌드를 받아 1-1 부터 몇 스테이지 해 보기.
- 튜토리얼, 축복 선택, 피버, 황금 고블린, 합성, 결과 화면, 상점(광고 제거 구매는 샌드박스) 확인
- 너무 어렵거나 쉬운 곳, 어색한 연출이 있으면 Claude 에게 알려 주기

### 2. AdMob (실 ID 는 반영 완료)
실 광고 ID 는 `SlotDefense/Config/Release.xcconfig` 에 들어가 있고(Debug 는 Google 테스트 ID 유지),
app-ads.txt(sangmin082.github.io)의 게시자 ID 와 일치합니다. 남은 일:
1. AdMob → 개인정보 보호 및 메시지 → **GDPR 메시지**(유럽 동의 창)가 이 앱에 게시돼 있는지 확인
2. TestFlight 빌드에서는 **자기 광고를 누르지 말 것**(무효 트래픽으로 계정 제한될 수 있음).
   필요하면 AdMob → 설정 → 테스트 기기에 본인 아이폰 추가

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
