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
| 5 광고·IAP | ✅ (기기 확인 필요) | GoogleMobileAds 13 + UMP 3 + ATT(튜토리얼 후 1회), 보상형(부활·보상 2배·무료 스핀·데일리 추가)·전면(빈도 제한)·배너(메뉴만), 실패 시 버튼 숨김. StoreKit 2 광고 제거 + `.storekit` + 구매 복원 |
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
- 새 요소가 플레이어를 강하게 만드므로 `tune.py` 로 챕터별 적 체력을 다시 맞췄다.

## 컴플라이언스 체크

- Debug 빌드·저장소 파일에는 Google 테스트 광고 ID 만 있다. 실 ID 는 CI 시크릿 → Release 빌드에서만.
- 심볼은 판타지(⚔️🏹🔮💣⭐ WILD, 7) — 칩·카드·현금 이미지 없음. 스핀·보석은 현금 판매하지 않음(유일한 IAP: 광고 제거).
- ATT 는 튜토리얼 완료 후, UMP 동의는 광고 SDK 시작 전.
- 연령 등급은 보수적으로 "모의 도박: 드물게/약하게" 신고(`docs/store_listing.md`).

## 밸런스 결과

`Tools/BalanceSim` 결과 요약은 [balance_report.md](balance_report.md) 참고.
