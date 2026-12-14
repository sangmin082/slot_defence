# 슬롯디펜스 (SlotDefense)

슬롯을 돌려 유닛을 소환하고, 같은 유닛 3개를 합성해 등급을 올리는 세로형 랜덤 디펜스 iOS 게임.
SpriteKit(전투) + SwiftUI(메뉴·HUD), iOS 17+, 오프라인 단독 플레이.

- 기획: [PLAN.md](PLAN.md) · 진행 현황: [docs/PROGRESS.md](docs/PROGRESS.md) · 출시 절차: [docs/release_guide.md](docs/release_guide.md)

## 구조

| 경로 | 내용 |
|---|---|
| `SlotDefenseCore/` | 순수 Swift 패키지(UI 없음): 시드 난수, 슬롯·판정, 그리드·합성, 전투 시뮬레이션, 스테이지 생성, 저장·성장, AI 플레이어. 밸런스 수치는 전부 `Resources/Data/*.json` |
| `SlotDefense/` | iOS 앱: `Game/`(SpriteKit 씬·세션), `UI/`(SwiftUI 화면), `Services/`(광고·결제·Game Center·저장·사운드), `App/` |
| `Tools/BalanceSim/` | 밸런스 시뮬레이터 CLI + `tune.py`(챕터별 체력 자동 튜닝) |
| `scripts/` | `screenshots.py`(시뮬레이터 스크린샷), `asc.py`·`release.py`(App Store Connect 자동화) |
| `fastlane/` | match 서명 + TestFlight 업로드 |

## 개발

```sh
# Xcode 프로젝트 다시 만들기 (project.yml 수정 시)
xcodegen generate

# Core 테스트 (macOS/Linux)
cd SlotDefenseCore && swift test

# 밸런스 리포트 (CSV)
cd Tools/BalanceSim && swift run -c release BalanceSim --seeds 200 --profile both --out out/report.csv
```

스크린샷 모드: 실행 인자 `-screenshot <lobby|stagemap|upgrade|shop|missions|battle|merge|jackpot|boss>`, 저장 초기화: `-resetSave`.

## 광고 ID

Debug 와 저장소의 `Release.xcconfig` 는 Google **테스트** 광고 ID 다. 실 ID 는 TestFlight 워크플로가 저장소 Secrets 로
Release 빌드에만 넣는다 ([docs/release_guide.md](docs/release_guide.md) 5번).
