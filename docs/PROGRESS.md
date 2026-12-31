# 진행 현황 (PLAN.md §6 Phase 기준)

> 개발 환경 메모: 이 작업은 Linux 클라우드 세션에서 진행했다. Core 패키지·밸런스 시뮬레이터는 여기서 직접 빌드·테스트했고,
> iOS 앱은 GitHub Actions(macOS-26 러너)에서 시뮬레이터 빌드 + 스크린샷으로 확인한다(`.github/workflows/ci.yml`).
> 실기기 확인(60fps, Instruments 메모리, 실제 광고 표시·결제 흐름)은 아직 사람이 해야 한다.

| Phase | 상태 | 내용 / 남은 것 |
|---|---|---|
| 0 셋업 | ✅ | XcodeGen(`project.yml`) → `SlotDefense.xcodeproj`, `SlotDefenseCore` SPM 패키지 + Swift Testing, `.gitignore`. SwiftLint 는 선택이라 생략 |
| 1 Core | ✅ | SeededRandom(SplitMix64), SlotMachine(WILD·HOLD·천장·봉인), PayoutResolver(WILD 전수 탐색 최적 판정), Grid, MergeRules, StageGenerator, StarRating, JSON 로더·검증. 테스트 58개 통과 |
| 2 전투 | ✅ (기기 확인 필요) | BattleScene: 루프 경로, 스폰·이동, 가장 앞선 적 타겟, 투사체, 데미지 숫자(풀링), 릴 순차 정지 0.85초, 드래그 합성·롱프레스 판매, 적 카운터, 승패. 60fps(적 150마리)는 실기기 확인 필요 |
| 3 진행·메타 | ✅ | 로비, 챕터/스테이지 맵(별·잠금), 결과 화면, 보석, 유닛·슬롯 강화, 저장/불러오기(버전·관대한 디코딩), 튜토리얼(1-1~1-3 손가락 가이드, 첫 스핀 3개 일치 확정) |
| 4 밸런스 | ✅ 1차 튜닝 | `Tools/BalanceSim` CSV 리포트(스테이지당 시드 100), `tune.py` 자동 튜닝: Ch1~4 강화 0 기준 95→50%, Ch5~10 적정 강화 기준 70~80%. [balance_report.md](balance_report.md) |
| 5 광고·IAP | ✅ (기기 확인 필요) | GoogleMobileAds 13 + UMP 3 + ATT(첫 실행 직후, SDK 시작 전), 보상형(부활·보상 2배·무료 스핀·데일리 추가)·전면(빈도 제한)·배너(메뉴만), 실패 시 버튼 숨김. StoreKit 2 광고 제거 + `.storekit` + 구매 복원 |
| 6 모드·GC | ✅ | 무한 모드, 데일리(날짜 시드 → 같은 날 같은 슬롯 결과, 테스트로 확인), 일일 미션 3개, 리더보드 2개(App Store Connect 생성은 `scripts/asc.py`) |
| 7 폴리싱 | ✅ (기기 확인 필요) | 등급 색 테두리, 777 잭팟 연출, 화면 흔들림, 햅틱, 효과음 14종·BGM 2곡(자체 합성), 설정 토글, 오브젝트 풀링. Instruments 누수 확인은 Mac 필요 |
| 8 출시 준비 | 🔶 사람 단계 남음 | 앱 아이콘, 런치 스크린, 스크린샷 모드, 한국어+영어(String Catalog), Release 전용 실 광고 ID 주입, 개인정보 처리방침·지원 페이지, ASO 메타데이터, fastlane/TestFlight·App Store 워크플로. **남은 것: [release_guide.md](release_guide.md)** |

## 추가 재미 요소 (출시 전 보강)

수치는 모두 `SlotDefenseCore/Resources/Data/features.json`, `blessings.json` 에 있다.

- **축복 3택1**: 3웨이브부터 4웨이브마다 무작위 축복 3개 중 하나를 고른다(고르는 동안 전투 정지). 유닛별 공격력, 전체 공격력·공속·사거리, 스핀 할인, 즉시 골드, 처치 골드.
- **피버 게이지**: 처치(일반 1·엘리트 4·보스 12점)로 40점을 채우면 8초 동안 공속 1.5배 + 스핀 비용 -5.
- **황금 고블린**: 3웨이브부터 웨이브마다 30% 확률로 등장. 빠르고 한 바퀴 돌면 달아난다. 잡으면 40 + 웨이브×6 골드. 적 수 제한에 포함되지 않는다.
- **조합 보너스**: 같은 일반 유닛 3·5·7마리 이상이면 그 유닛 공격력 +10·20·35%. HUD 에 칩으로 표시.
- **유닛 정보 카드**: 전투 중 선택한 유닛의 "정보" 또는 강화 화면에서 유닛 그림을 누르면 공격력·공속·초당 피해·사거리·특성을 등급별로 본다.
- **영웅 특성**: 3등급(영웅)부터 검사 회전 베기, 궁수 연사(+1발), 마법사 대폭발(반경 +50%), 폭탄병 기절탄(0.4초, 보스 제외). `units.json` 의 `trait`.
- **콤보**: 1.6초 안에 연속 처치하면 콤보가 이어지고 10/25/50/100 콤보에 골드 보너스.
- **출석 보상**: 하루 한 번, 받은 날 수 기준 7일 순환(10·10·15·15·20·25·50 보석). 연속이 아니어도 이어진다.
- **새 미션**: 황금 고블린 잡기, 피버 횟수, 축복 고르기, 한 판 최고 콤보.
- 일시정지 화면에 받은 축복 목록, 결과 화면에 최고 콤보·황금 고블린·축복 기록.
- 새 요소가 플레이어를 강하게 만드므로 `tune.py` 로 챕터별 적 체력을 다시 맞췄다.

## 1.0.1 라이브 운영 (리텐션)

- 리뷰 요청: 승리 5회 이상 + 신기록·보스 처치 같은 좋은 순간, 60일 간격, 최대 3회 (features.json `review`)
- 로컬 알림: 출석 보상 19시, 복귀 3·7일, 새 주간 이벤트 월요일 12시. 승리 3회 뒤 권한 요청, 설정에서 끔
- Game Center 업적 27개(910점): `scripts/liveops.py` / 워크플로 "라이브 운영 준비"가 ASC 에 만들고 배지(docs/achievements) 올림
- 결과 공유 카드(ImageRenderer + ShareLink, App Store 링크)
- 주간 이벤트 5종 순환(events.json, 월요일 시작), 마일스톤 보석, 딥 링크 `slotdefense://event`
- App Store 앱 내 이벤트 초안(같은 스크립트, docs/app_event 그림) — 앱 승인 뒤 웹에서 제출
- 도감(유닛·몬스터·업적), 스킨 8종(보석 120/200, 현금 판매 없음)
- 새 신화 유닛: 폭풍 정령(번개 연쇄), 용기사(방패 무시·보스 특화) / 새 적: 흑기사(방패), 도깨비불(비행·재생), 스카라브(빠름·방패)

## 1.0.2 (iCloud·순위·현지화)

- iCloud 진행 동기화: NSUbiquitousKeyValueStore(라이브러리 없음). 병합 규칙은 Core `SaveData.merged(with:)` — 전투 수가 많은 쪽(같으면 최근 쪽)의 보석·설정을 쓰고, 별·강화·기록·도감·업적·스킨·구매는 최댓값/합집합. 초기화는 `resetGeneration` 으로 되살아나지 않음
- App ID 에 iCloud 기능: fastlane certs 레인이 켜고 프로파일을 다시 만든다
- 주간 이벤트 리더보드 `com.slotdefense.game.event_wave`: 매주 월요일 0시(KST) 반복. `scripts/liveops.py` 가 만든다
- 일본어·번체 중국어(대만): 앱 문자열(Localizable.xcstrings), 게임 데이터(Resources/data_l10n.json, 영어 문장 → 번역), InfoPlist, 스토어 문구(scripts/store_l10n.json), 인앱결제·리더보드·업적·앱 내 이벤트 이름. 중국어 이름은 도박 연상을 피해 '轉輪塔防'
- 일본어·중국어는 한글 글꼴에 글자가 없어 시스템 둥근 글꼴을 쓴다
- CI 가 언어별 스토어 스크린샷(docs/screenshots/store_<언어>)과 문자열 카탈로그(artifact "strings")를 만든다

## 설날 한정 이벤트 (1.0.2)

- 게임: events.json `lunarNewYear2027` — `weeks: [5, 6]` (2027-02-01 ~ 02-14, 기기 현지 시간 월요일 0시 기준)에 주간 이벤트 순환 대신 열린다. 골드 +30%, 시작 골드 +40, 황금 고블린 등장, 축복 4택1
- 보상: 10웨이브 보석 50, 20웨이브 보석 50 + 한정 스킨 `archer_hanbok`(설빔 궁수, 팔지 않음 `eventOnly`), 30웨이브 보석 150. 주마다 보석은 다시, 스킨은 한 번만
- 기간 한정 이벤트는 `weeks` 만 넣으면 된다 (다음 이벤트도 같은 방식)
- App Store 앱 내 이벤트: `liveops.yml` 의 lunar 옵션 → 'Lunar New Year 2027' 초안(SPECIAL_EVENT, 노출 1월 18일부터), 그림 docs/app_event/lunar_new_year. 1.0.2 와 같은 심사 제출에 들어간다
- 1.0.2 가 2월 1일 전에 출시돼야 한다 (이벤트 데이터가 앱 안에 있음)

## 1.1.0

- 익명 통계: TelemetryDeck (`Services/Analytics.swift`). `TELEMETRYDECK_APP_ID`(xcconfig/CI)가 비어 있으면 아무것도 보내지 않는다. 신호: battle.finished, ad.rewarded, iap.purchased, unit.awakened
- 보스 러시: 챕터 5 클리어 시 해금, 매 웨이브 보스(`stages.json` `bossRush`), 보스당 보석 5, 리더보드 `boss_rush`
- 각성: 최대 레벨 유닛을 보석으로 3단계 더 (`upgrades.json` `unit.awakening`)
- 오늘의 시드: 로비 일일 타일 → 설명 화면, 리더보드 `daily_seed`(매일 초기화)
- 시즌 한정 이벤트(`events.json` `weeks`): 설날 5–6주, 벚꽃 14–15주, 여름 30–31주, 할로윈 43–44주, 겨울 51–52주 (2027년 기준). 각각 한정 스킨(`eventOnly`, 팔지 않음)
  - App Store 앱 내 이벤트 초안: `liveops.yml` seasonal 입력(spring,summer,halloween,winter) — 시작 2주 전쯤 만들어 앱 업데이트 없이 따로 심사에 내면 된다. 그림 docs/app_event/<키>
- 영웅 스킨 팩 `com.slotdefense.game.skin_pack_1` (₩3,300, 비소모성, 꾸미기 전용 스킨 3종). 보석·스핀은 계속 현금 판매 안 함
- 업적 30개(990점), 독일어·프랑스어·스페인어·포르투갈어(브라질) 추가. 이 언어들과 일·중은 게임 글꼴에 글자가 없어 시스템 글꼴을 쓴다
- 하지 않은 것: 새 챕터 11–15 (배경·보스·밸런스가 필요해 다음 업데이트로)

## 심사 기록 (앱 내 이벤트)

- 2026-12-31 '주간 이벤트'(Weekly Events) 앱 내 이벤트 반려 — 가이드라인 2.3.13: 매주 반복되는 이벤트는 새 기능·콘텐츠가 아니고 너무 자주 반복됨. 앱 1.0.1 은 승인.
- 앞으로 앱 내 이벤트는 한 번뿐인 것만: 시즌 한정 이벤트(설날 등, 한정 보상), 큰 업데이트(MAJOR_UPDATE 배지) 등.

## 컴플라이언스 체크

- Debug 빌드·저장소 파일에는 Google 테스트 광고 ID 만 있다. 실 ID 는 CI 시크릿 → Release 빌드에서만.
- 심볼은 판타지(⚔️🏹🔮💣⭐ WILD, 7) — 칩·카드·현금 이미지 없음. 스핀·보석은 현금 판매하지 않음(IAP: 광고 제거, 꾸미기 전용 스킨 팩).
- 순서: UMP 동의(EEA/UK) → ATT → 광고 SDK 시작. (2026-12-16 심사 2.1 지적으로 ATT 를 튜토리얼 후 → 첫 실행 직후로 옮김)
- 연령 등급은 보수적으로 "모의 도박: 드물게/약하게" 신고(`docs/store_listing.md`).

## 밸런스 결과

`Tools/BalanceSim` 결과 요약은 [balance_report.md](balance_report.md) 참고.

## 스토어 업로드

- 스토어 스크린샷: `docs/screenshots/store/` 10장 (전투, 축복, 피버·황금 고블린, 합성, 777, 보스, 유닛 정보, 스테이지, 강화, 로비)
- 커밋 메시지 `[store]` → `release.yml` 이 스토어 문구·스크린샷·가격·지역·연령 등급을 App Store Connect 에 올린다 (제출 안 함)
