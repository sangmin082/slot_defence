import SwiftUI
import SlotDefenseCore

enum Theme {
    static let background = Color(red: 0.106, green: 0.063, blue: 0.208)
    static let panel = Color(red: 0.17, green: 0.12, blue: 0.30)
    static let panelLight = Color(red: 0.24, green: 0.18, blue: 0.40)
    static let gold = Color(red: 0.96, green: 0.72, blue: 0.24)
    static let gem = Color(red: 0.35, green: 0.85, blue: 0.95)
    static let danger = Color(red: 0.94, green: 0.27, blue: 0.27)
    static let good = Color(red: 0.30, green: 0.85, blue: 0.45)

    static func grade(_ grade: Int) -> Color {
        switch grade {
        case 1: return Color(red: 0.62, green: 0.64, blue: 0.68)
        case 2: return Color(red: 0.23, green: 0.51, blue: 0.96)
        case 3: return Color(red: 0.66, green: 0.33, blue: 0.97)
        case 4: return Color(red: 0.98, green: 0.45, blue: 0.09)
        default: return Color(red: 0.94, green: 0.27, blue: 0.27)
        }
    }

    static func gradeUIColor(_ grade: Int) -> UIColor { UIColor(Self.grade(grade)) }

    static var backgroundGradient: LinearGradient {
        LinearGradient(colors: [Color(red: 0.16, green: 0.09, blue: 0.32), background, Color(red: 0.05, green: 0.03, blue: 0.12)],
                       startPoint: .top, endPoint: .bottom)
    }
}

/// 한국어/영어 선택 (데이터 JSON 의 nameKo/nameEn)
enum Lang {
    static let isKorean: Bool = {
        let code = Bundle.main.preferredLocalizations.first ?? "ko"
        return code.hasPrefix("ko")
    }()

    static func pick(_ ko: String, _ en: String) -> String { isKorean ? ko : en }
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

/// 반짝이는 큰 버튼
struct GameButtonStyle: ButtonStyle {
    var color: Color = Theme.gold
    var textColor: Color = .black

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 17, weight: .heavy, design: .rounded))
            .foregroundStyle(textColor)
            .padding(.vertical, 12)
            .padding(.horizontal, 18)
            .frame(maxWidth: .infinity)
            .background(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(LinearGradient(colors: [color.opacity(1), color.opacity(0.75)], startPoint: .top, endPoint: .bottom))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .strokeBorder(.white.opacity(0.35), lineWidth: 1.5)
            )
            .shadow(color: color.opacity(0.5), radius: configuration.isPressed ? 2 : 8, y: configuration.isPressed ? 1 : 4)
            .scaleEffect(configuration.isPressed ? 0.96 : 1)
            .animation(.spring(response: 0.25, dampingFraction: 0.6), value: configuration.isPressed)
    }
}

struct PanelBackground: ViewModifier {
    func body(content: Content) -> some View {
        content
            .background(RoundedRectangle(cornerRadius: 18, style: .continuous).fill(Theme.panel.opacity(0.92)))
            .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).strokeBorder(.white.opacity(0.12), lineWidth: 1))
    }
}

extension View {
    func panel() -> some View { modifier(PanelBackground()) }
}

/// 보석 표시
struct GemLabel: View {
    let amount: Int
    var body: some View {
        HStack(spacing: 4) {
            Text("💎")
            Text("\(amount)").font(.system(size: 16, weight: .bold, design: .rounded)).monospacedDigit()
        }
        .padding(.horizontal, 10).padding(.vertical, 5)
        .background(Capsule().fill(.black.opacity(0.35)))
        .foregroundStyle(Theme.gem)
    }
}

/// 상단 제목 + 뒤로 가기
struct ScreenHeader: View {
    let title: String
    let onBack: () -> Void
    var trailing: AnyView? = nil

    var body: some View {
        HStack {
            Button(action: onBack) {
                Image(systemName: "chevron.left")
                    .font(.system(size: 18, weight: .bold))
                    .frame(width: 40, height: 40)
                    .background(Circle().fill(.white.opacity(0.12)))
            }
            .accessibilityLabel(Text("뒤로"))
            Spacer()
            Text(title).font(.system(size: 22, weight: .heavy, design: .rounded))
            Spacer()
            if let trailing { trailing } else { Color.clear.frame(width: 40, height: 40) }
        }
        .foregroundStyle(.white)
        .padding(.horizontal, 16)
        .padding(.top, 8)
    }
}

/// 심볼 그림 (WILD·7 은 직접 그린 배지)
struct SymbolView: View {
    let symbolId: String
    var size: CGFloat = 44
    var sealed = false

    var body: some View {
        ZStack {
            switch symbolId {
            case "seven":
                Text("7")
                    .font(.system(size: size * 0.78, weight: .black, design: .rounded))
                    .foregroundStyle(LinearGradient(colors: [Color(red: 1, green: 0.35, blue: 0.3), Color(red: 0.75, green: 0.05, blue: 0.1)],
                                                    startPoint: .top, endPoint: .bottom))
                    .shadow(color: .yellow.opacity(0.8), radius: 2)
            case "wild":
                Text("⭐").font(.system(size: size * 0.72))
                    .overlay(Text("WILD").font(.system(size: size * 0.16, weight: .black)).foregroundStyle(.black).offset(y: size * 0.02))
            default:
                Text(AppState.shared.symbolEmoji(symbolId)).font(.system(size: size * 0.7))
            }
            if sealed {
                Image(systemName: "lock.fill").font(.system(size: size * 0.35, weight: .bold)).foregroundStyle(.white)
                    .padding(4).background(Circle().fill(.black.opacity(0.7)))
            }
        }
        .frame(width: size, height: size)
    }
}
