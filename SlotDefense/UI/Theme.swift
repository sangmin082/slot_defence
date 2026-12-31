import SwiftUI
import SlotDefenseCore

/// 디자인 시스템: 남색 밤하늘 배경 + 잉크 외곽선 + 두꺼운 아랫단(보드게임 말 같은 입체감).
/// 그림은 전부 Art/svg 에서 직접 그린 것(Assets.xcassets/Art)이고, 이모지는 쓰지 않는다.
enum Theme {
    static let ink = Color(hex: 0x2A1D2E)
    static let night = Color(hex: 0x1A2233)
    static let nightDeep = Color(hex: 0x111827)
    static let slate = Color(hex: 0x2C3651)
    static let slateLight = Color(hex: 0x3A4668)
    static let slateLip = Color(hex: 0x161C2C)
    static let parchment = Color(hex: 0xF4E6C8)
    static let parchmentShade = Color(hex: 0xD9C39A)
    static let brass = Color(hex: 0xF2B53B)
    static let brassDark = Color(hex: 0xC7821F)
    static let crimson = Color(hex: 0xE0483E)
    static let crimsonDark = Color(hex: 0xA8302C)
    static let teal = Color(hex: 0x2FA39A)
    static let tealDark = Color(hex: 0x1F7069)
    static let sky = Color(hex: 0x3E8ED0)

    // 기존 이름 (화면 코드 호환)
    static let gold = brass
    static let gem = Color(hex: 0x6CC8F0)
    static let danger = crimson
    static let good = Color(hex: 0x7BBE4A)
    static let panel = slate
    static let panelLight = slateLight
    static let background = night

    static func grade(_ grade: Int) -> Color {
        switch grade {
        case 1: return Color(hex: 0xB9B2A6)
        case 2: return Color(hex: 0x3E8ED0)
        case 3: return Color(hex: 0x8A5CD6)
        case 4: return Color(hex: 0xF08A24)
        default: return Color(hex: 0xE0483E)
        }
    }

    static func gradeUIColor(_ grade: Int) -> UIColor { UIColor(Self.grade(grade)) }

    /// 버튼 색 → 아랫단(그림자) 색
    static func lip(for color: Color) -> Color {
        switch color {
        case brass: return brassDark
        case crimson: return crimsonDark
        case teal: return tealDark
        case good: return Color(hex: 0x4F8A2E)
        case sky: return Color(hex: 0x2B5F99)
        case parchment: return parchmentShade
        default: return slateLip
        }
    }

    static var backgroundGradient: some View { AppBackground() }
}

extension Color {
    init(hex: UInt32, opacity: Double = 1) {
        self.init(.sRGB, red: Double((hex >> 16) & 0xFF) / 255, green: Double((hex >> 8) & 0xFF) / 255,
                  blue: Double(hex & 0xFF) / 255, opacity: opacity)
    }
}

// MARK: - 글꼴 (Jua: 본문, Black Han Sans: 제목·숫자) — 없으면 시스템 둥근 글꼴

extension Font {
    // 일본어·중국어: 한글 글꼴에 한자·가나가 없으므로 시스템 둥근 글꼴(히라기노·PingFang 으로 이어짐)
    static func game(_ size: CGFloat) -> Font {
        !Lang.usesSystemFont && UIFont(name: "Jua-Regular", size: size) != nil ? .custom("Jua-Regular", size: size)
            : .system(size: size, weight: .bold, design: .rounded)
    }

    static func display(_ size: CGFloat) -> Font {
        !Lang.usesSystemFont && UIFont(name: "BlackHanSans-Regular", size: size) != nil ? .custom("BlackHanSans-Regular", size: size)
            : .system(size: size, weight: .black, design: .rounded)
    }
}

extension View {
    /// 잉크 외곽선 글자 (만화 간판 느낌)
    func inkOutline(_ width: CGFloat = 1.6, color: Color = Theme.ink) -> some View {
        self
            .shadow(color: color, radius: 0, x: width, y: 0)
            .shadow(color: color, radius: 0, x: -width, y: 0)
            .shadow(color: color, radius: 0, x: 0, y: width)
            .shadow(color: color, radius: 0, x: 0, y: -width)
            .shadow(color: color, radius: 0, x: 0, y: width + 1.5)
    }
}

// MARK: - 배경

/// 밤하늘 남색 + 마름모 무늬 + 가장자리 어둡게
struct AppBackground: View {
    var body: some View {
        ZStack {
            Theme.night
            Canvas { context, size in
                let step: CGFloat = 28
                var row = 0
                var y: CGFloat = 0
                while y < size.height + step {
                    var x: CGFloat = row % 2 == 0 ? 0 : step / 2
                    while x < size.width + step {
                        var diamond = Path()
                        diamond.move(to: CGPoint(x: x, y: y - 4))
                        diamond.addLine(to: CGPoint(x: x + 4, y: y))
                        diamond.addLine(to: CGPoint(x: x, y: y + 4))
                        diamond.addLine(to: CGPoint(x: x - 4, y: y))
                        diamond.closeSubpath()
                        context.fill(diamond, with: .color(.white.opacity(0.035)))
                        x += step
                    }
                    y += step / 2
                    row += 1
                }
            }
            RadialGradient(colors: [.clear, Theme.nightDeep.opacity(0.85)], center: .center, startRadius: 120, endRadius: 620)
        }
        .ignoresSafeArea()
    }
}

// MARK: - 그림

/// Assets.xcassets/Art 의 그림
struct ArtImage: View {
    let name: String
    var size: CGFloat = 28

    init(_ name: String, size: CGFloat = 28) {
        self.name = name
        self.size = size
    }

    var body: some View {
        Image(name).resizable().interpolation(.high).scaledToFit().frame(width: size, height: size)
            .accessibilityHidden(true)
    }
}

enum ArtName {
    /// 유닛 id → 장착한 스킨 id (AppState 가 저장할 때마다 맞춰 둔다)
    nonisolated(unsafe) static var skins: [String: String] = [:]

    /// 스킨을 장착했으면 스킨 그림
    static func unit(_ id: String) -> String { skins[id].map { "unit_\($0)" } ?? "unit_\(id)" }
    static func baseUnit(_ id: String) -> String { "unit_\(id)" }
    static func skin(_ skinId: String) -> String { "unit_\(skinId)" }
    static func enemy(_ id: String) -> String { "enemy_\(id)" }
    static func upgrade(_ id: String) -> String { "upg_\(id)" }

    /// 슬롯 심볼 → 그림 (유닛 심볼은 유닛 그림)
    static func symbol(_ id: String) -> String {
        if let def = AppState.shared.data.symbol(id), def.kind == .unit, let unitId = def.unitId {
            return unit(unitId)
        }
        return "sym_\(id)"
    }
}

// MARK: - 버튼·패널

/// 두꺼운 아랫단이 있는 보드게임식 버튼. 누르면 아랫단만큼 내려간다.
struct GameButtonStyle: ButtonStyle {
    var color: Color = Theme.gold
    var textColor: Color = Theme.ink
    var fontSize: CGFloat = 19

    func makeBody(configuration: Configuration) -> some View {
        let pressed = configuration.isPressed
        let lip: CGFloat = 5
        let shape = RoundedRectangle(cornerRadius: 14, style: .continuous)
        configuration.label
            .font(.display(fontSize))
            .foregroundStyle(textColor)
            .padding(.vertical, 11)
            .padding(.horizontal, 18)
            .frame(maxWidth: .infinity)
            .background(shape.fill(color))
            // 위쪽 반사광
            .overlay(alignment: .top) {
                Capsule().fill(.white.opacity(0.28)).frame(height: 4).padding(.horizontal, 12).padding(.top, 5)
            }
            .overlay(shape.strokeBorder(Theme.ink, lineWidth: 3))
            .offset(y: pressed ? lip - 1 : 0)
            // 아랫단 (버튼 몸통이 눌리면 여기로 내려앉는다)
            .background(
                ZStack {
                    shape.fill(Theme.ink)
                    shape.inset(by: 3).fill(Theme.lip(for: color))
                }
                .offset(y: lip)
            )
            .padding(.bottom, lip)
            .animation(.spring(response: 0.18, dampingFraction: 0.7), value: pressed)
    }
}

/// 남색 판(카드): 잉크 외곽선 + 위쪽 밝은 줄 + 아랫단
struct PanelBackground: ViewModifier {
    var fill: Color = Theme.slate

    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: 18, style: .continuous)
        content
            .foregroundStyle(Theme.parchment)
            .background(
                ZStack {
                    shape.fill(Theme.ink).offset(y: 4)
                    shape.fill(fill)
                    shape.inset(by: 5).strokeBorder(.white.opacity(0.07), lineWidth: 1.5)
                    shape.strokeBorder(Theme.ink, lineWidth: 3)
                }
            )
            .padding(.bottom, 4)
    }
}

/// 양피지 판 (글자는 잉크색)
struct ParchmentBackground: ViewModifier {
    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: 14, style: .continuous)
        content
            .foregroundStyle(Theme.ink)
            .background(
                ZStack {
                    shape.fill(Theme.ink).offset(y: 4)
                    shape.fill(Theme.parchment)
                    shape.fill(Theme.parchmentShade).mask(
                        VStack(spacing: 0) { Color.clear; Color.black.frame(height: 6) }
                    ).clipShape(shape)
                    shape.strokeBorder(Theme.ink, lineWidth: 3)
                }
            )
            .padding(.bottom, 4)
    }
}

extension View {
    func panel(fill: Color = Theme.slate) -> some View { modifier(PanelBackground(fill: fill)) }
    func parchment() -> some View { modifier(ParchmentBackground()) }
}

/// 둥근 아이콘 버튼 (뒤로·설정·일시정지)
struct IconButton: View {
    let icon: String
    var size: CGFloat = 42
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            ArtImage(icon, size: size * 0.58)
                .frame(width: size, height: size)
                .background(Circle().fill(Theme.slateLight))
                .background(Circle().fill(Theme.ink).offset(y: 3))
                .overlay(Circle().strokeBorder(Theme.ink, lineWidth: 3))
        }
        .buttonStyle(.plain)
    }
}

// MARK: - 공용 표시

/// 한국어/영어 선택 (데이터 JSON 의 nameKo/nameEn)
enum Lang {
    /// 앱이 고른 언어: ko, en, ja, zh-Hant, de, fr, es, pt-BR
    static let code: String = Bundle.main.preferredLocalizations.first ?? "ko"
    static let isKorean = code.hasPrefix("ko")
    /// 게임 글꼴(Jua·Black Han Sans)은 한글·영문 기본 글자만 있다: 그 밖의 언어는 시스템 글꼴
    static let usesSystemFont = !(isKorean || code.hasPrefix("en"))

    /// data_l10n.json 의 언어 키
    static let dataKey: String = {
        for (prefix, key) in [("ja", "ja"), ("zh", "zh-Hant"), ("de", "de"), ("fr", "fr"), ("es", "es"), ("pt", "pt-BR")]
        where code.hasPrefix(prefix) { return key }
        return ""
    }()

    /// 게임 데이터(JSON)의 다른 언어: 영어 문장 → 번역 (Resources/data_l10n.json)
    private static let table: [String: String] = {
        let key = dataKey
        guard !key.isEmpty, let url = Bundle.main.url(forResource: "data_l10n", withExtension: "json"),
              let data = try? Data(contentsOf: url),
              let all = try? JSONDecoder().decode([String: [String: String]].self, from: data) else { return [:] }
        return all[key] ?? [:]
    }()

    static func pick(_ ko: String, _ en: String) -> String {
        if isKorean { return ko }
        return table[en] ?? en
    }
}

extension UnitDef {
    var localizedName: String { Lang.pick(nameKo, nameEn) }
}

extension ChapterParams {
    var localizedName: String { Lang.pick(nameKo, nameEn) }
}

extension SlotUpgradeParams {
    var localizedName: String { Lang.pick(nameKo, nameEn) }
}

extension AchievementDef {
    var localizedName: String { Lang.pick(nameKo, nameEn) }
    var localizedDesc: String { Lang.pick(descKo, descEn) }
}

extension EventDef {
    var localizedName: String { Lang.pick(nameKo, nameEn) }
    var localizedDesc: String { Lang.pick(descKo, descEn) }
}

extension SkinDef {
    var localizedName: String { Lang.pick(nameKo, nameEn) }
}

extension MissionDef {
    var localizedText: String { Lang.pick(textKo, textEn) }
}

func gradeName(_ grade: Int) -> String {
    switch grade {
    case 1: return String(localized: "일반")
    case 2: return String(localized: "희귀")
    case 3: return String(localized: "영웅")
    case 4: return String(localized: "전설")
    default: return String(localized: "신화")
    }
}

/// 재화 알약 (보석·골드)
struct CurrencyPill: View {
    let icon: String
    let amount: Int
    var tint: Color = .white

    var body: some View {
        HStack(spacing: 5) {
            ArtImage(icon, size: 24)
            Text("\(amount)").font(.display(17)).monospacedDigit().foregroundStyle(tint)
                .contentTransition(.numericText())
        }
        .padding(.leading, 6).padding(.trailing, 12).padding(.vertical, 4)
        .background(Capsule().fill(Theme.nightDeep.opacity(0.85)))
        .overlay(Capsule().strokeBorder(Theme.ink, lineWidth: 2.5))
    }
}

/// 보석 표시
struct GemLabel: View {
    let amount: Int
    var body: some View { CurrencyPill(icon: "ic_gem", amount: amount) }
}

/// 상단 제목 + 뒤로 가기
struct ScreenHeader: View {
    let title: String
    let onBack: () -> Void
    var trailing: AnyView? = nil

    var body: some View {
        HStack {
            IconButton(icon: "ic_back", action: onBack)
                .accessibilityLabel(Text("뒤로"))
            Spacer()
            Text(title).font(.display(26)).foregroundStyle(Theme.parchment).inkOutline(1.8)
            Spacer()
            if let trailing { trailing } else { Color.clear.frame(width: 42, height: 42) }
        }
        .padding(.horizontal, 16)
        .padding(.top, 8)
    }
}

/// 심볼 그림 (직접 그린 그림)
struct SymbolView: View {
    let symbolId: String
    var size: CGFloat = 44
    var sealed = false

    var body: some View {
        ZStack {
            ArtImage(ArtName.symbol(symbolId), size: size)
                .opacity(sealed ? 0.35 : 1)
            if sealed {
                ArtImage("ic_lock", size: size * 0.5)
            }
        }
        .frame(width: size, height: size)
    }
}
