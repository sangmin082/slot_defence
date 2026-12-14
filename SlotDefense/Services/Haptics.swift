import UIKit

@MainActor
enum Haptics {
    static var enabled = true
    private static let light = UIImpactFeedbackGenerator(style: .light)
    private static let medium = UIImpactFeedbackGenerator(style: .medium)
    private static let heavy = UIImpactFeedbackGenerator(style: .heavy)
    private static let notification = UINotificationFeedbackGenerator()
    private static let selection = UISelectionFeedbackGenerator()

    static func tap() { if enabled { light.impactOccurred() } }
    static func select() { if enabled { selection.selectionChanged() } }
    static func impact() { if enabled { medium.impactOccurred() } }
    static func heavyImpact() { if enabled { heavy.impactOccurred() } }
    static func success() { if enabled { notification.notificationOccurred(.success) } }
    static func warning() { if enabled { notification.notificationOccurred(.warning) } }
    static func error() { if enabled { notification.notificationOccurred(.error) } }
}
