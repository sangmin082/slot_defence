# 출시 가이드 (사람이 해야 하는 일)

자동화로 할 수 있는 것은 모두 워크플로에 넣어 두었습니다. 아래는 Apple·Google 정책상
웹에서 직접 해야 하거나, 권한이 필요해서 Claude가 하지 못한 단계입니다. 위에서부터 순서대로 하면 됩니다.

## 1. 브랜치 병합 (1분)

작업은 `claude/funny-pascal-3r8636` 브랜치에 있습니다. 확인 후 `main` 에 병합하세요.
(Actions 탭의 "Run workflow" 버튼은 `main` 에 워크플로 파일이 있어야 나타납니다.)

## 2. 배포 시크릿 복사 — ✅ 완료 (2026-12-14)

`sangmin082/ios-certificates` → Actions → **Provision app secrets** → Run workflow → repo 에 `slot_defence` 입력.
ASC 키, match 암호, 인증서 저장소 접근 토큰이 이 저장소 Secrets 로 복사됩니다.

## 3. 첫 TestFlight 실행 (번들 ID 등록) — ✅ 완료 (2026-12-14: 번들 ID·Game Center 기능 등록, 배포 프로파일 생성, 서명된 .ipa 빌드 성공)

`slot_defence` → Actions → **iOS TestFlight** → Run workflow.
(또는 커밋 메시지에 `[testflight]` 를 넣어 푸시, 또는 `v1.0.0` 태그 푸시)

- 번들 ID `com.slotdefense.game` 를 Apple Developer 에 등록하고, match 로 배포 프로파일을 만들어 서명된 `.ipa` 를 만듭니다.
- App Store Connect 에 앱이 아직 없으므로 업로드는 건너뛰고, 실행 요약(Summary)에 앱 만들기 안내가 나옵니다.

## 4. App Store Connect 에 앱 만들기 (1분, 웹)

애플이 API 로 앱 생성을 허용하지 않아 이 단계만 웹에서 해야 합니다.
https://appstoreconnect.apple.com/apps → **+ → 신규 앱**

| 항목 | 값 |
|---|---|
| 플랫폼 | iOS |
| 이름 | 슬롯디펜스 (이미 쓰이면 `슬롯디펜스: 랜덤 디펜스`) |
| 기본 언어 | 한국어 |
| 번들 ID | com.slotdefense.game |
| SKU | com.slotdefense.game |
| 사용자 액세스 | 전체 액세스 |

그다음 **iOS TestFlight** 워크플로를 다시 실행하면:
- 내부 테스터 그룹, 인앱결제 "광고 제거"(₩5,500), Game Center 리더보드 2개(무한 모드 최고 웨이브, 데일리 점수)를 만들고
- 빌드를 TestFlight 에 올립니다.

## 5. AdMob 실 광고 ID (10분, 웹) — 출시 전에

1. https://apps.admob.com → 앱 추가 → iOS, 앱 스토어에 아직 없음 → 이름 "슬롯디펜스"
2. 광고 단위 3개 만들기: **보상형**, **전면**, **배너**
3. 저장소 Settings → Secrets and variables → Actions 에 추가:

| Secret | 값 |
|---|---|
| `ADMOB_APP_ID_IOS` | `ca-app-pub-XXXX~YYYY` (앱 ID) |
| `ADMOB_REWARDED_IOS` | 보상형 광고 단위 ID |
| `ADMOB_INTERSTITIAL_IOS` | 전면 광고 단위 ID |
| `ADMOB_BANNER_IOS` | 배너 광고 단위 ID |

실 ID 는 **Release 빌드(TestFlight 워크플로)에만** 들어갑니다. Debug 빌드와 저장소의 xcconfig 는 항상 Google 테스트 ID 입니다.
시크릿이 없으면 Release 도 테스트 광고로 빌드됩니다(출시 전 반드시 넣기).
app-ads.txt 는 이미 sangmin082.github.io 에 같은 게시자 ID 로 있습니다 (다른 게시자 계정을 쓰면 추가 필요).

AdMob 에서 **개인정보 보호 및 메시지 → GDPR 메시지**를 만들어 두어야 유럽 사용자에게 UMP 동의 창이 뜹니다.

## 6. 스토어 정보 올리기 + 심사 제출 (자동)

`slot_defence` → Actions → **App Store 출시 준비** → Run workflow
- 처음엔 `submit` 끄고 실행 → 스토어 설명(한국어·영어), 키워드, 카테고리(게임 › 전략·캐주얼), 가격(무료), 판매 지역,
  연령 등급, 스크린샷(`docs/screenshots/iphone/`), 인앱결제 심사 메모·스크린샷, 심사 메모를 올립니다.
- App Store Connect 에서 확인 후 `submit` 켜고 다시 실행하면 심사에 제출합니다.

## 7. 웹에서만 되는 것

- **앱 개인정보 보호(App Privacy)** 설문: `docs/store_listing.md` 의 답변대로 (AdMob: 기기 ID·광고 데이터·제품 상호작용, 추적에 사용)
- **유료 앱 계약·세금·은행 정보** (인앱결제 판매에 필요, 다른 앱에서 이미 했다면 생략)
- 심사 연락처 전화번호 경고가 나오면 **앱 심사 정보**에 한 번 저장
- 개인정보 처리방침 URL 은 `https://github.com/sangmin082/slot_defence/blob/main/docs/privacy_policy.md` 입니다 (공개 저장소라 그대로 쓸 수 있음).
  **1번(main 병합)을 해야** 이 주소가 열립니다.

## 연령 등급 메모

슬롯 릴이 화면에 있어 심사에서 "모의 도박"으로 볼 수 있으므로 보수적으로 **모의 도박: 드물게/약하게**로 신고합니다.
등급이 올라가는 게 싫으면 `scripts/release.py` 의 `gamblingSimulated` 를 `"NONE"` 으로 바꾸세요
(근거는 `docs/store_listing.md` 에 있음). 실제 돈·보상이 걸리지 않고, 스핀·보석은 현금 판매하지 않습니다.
