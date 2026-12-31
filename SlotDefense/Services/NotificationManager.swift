import Foundation
import SlotDefenseCore
import UserNotifications

/// 기기 안에서만 보내는 알림 (서버 없음): 출석 보상, 복귀, 새 주간 이벤트.
/// 앱을 떠날 때마다 지우고 다시 예약한다.
@MainActor
final class NotificationManager {
    static let shared = NotificationManager()
    private let center = UNUserNotificationCenter.current()

    /// 기분 좋은 순간(스테이지 몇 개를 깬 뒤)에 한 번 권한을 묻는다
    func requestPermissionIfNeeded(completion: @escaping () -> Void = {}) {
        center.getNotificationSettings { settings in
            guard settings.authorizationStatus == .notDetermined else {
                DispatchQueue.main.async(execute: completion)
                return
            }
            self.center.requestAuthorization(options: [.alert, .sound, .badge]) { _, _ in
                DispatchQueue.main.async(execute: completion)
            }
        }
    }

    func reschedule(progression: Progression, enabled: Bool) {
        center.removeAllPendingNotificationRequests()
        center.setBadgeCount(0)
        guard enabled else { return }
        let events = progression.data.events
        let plan = progression.plannedNotifications(now: Date()).filter { item in
            // 한정 이벤트가 2주 이어질 때 둘째 주엔 '새 이벤트' 알림을 보내지 않는다
            guard item.kind == .weeklyEvent else { return true }
            let week = EventTable.weekIndex(for: item.date)
            return events.event(week: week)?.id != events.event(week: week - 1)?.id
        }
        center.getNotificationSettings { settings in
            guard settings.authorizationStatus == .authorized || settings.authorizationStatus == .provisional else { return }
            for item in plan {
                let content = UNMutableNotificationContent()
                switch item.kind {
                case .checkIn:
                    content.title = String(localized: "출석 보상이 기다려요")
                    content.body = String(localized: "오늘 접속하면 보석 \(item.value)개! 데일리 챌린지도 새로 열렸어요.")
                case .comeback:
                    content.title = String(localized: "영웅들이 기다리고 있어요")
                    content.body = item.value >= 7
                        ? String(localized: "성이 위험해요! 슬롯을 돌려 몬스터를 막아 주세요.")
                        : String(localized: "출석 보상과 일일 미션 보석이 쌓여 있어요.")
                case .weeklyEvent:
                    let event = events.event(week: EventTable.weekIndex(for: item.date))
                    if let event, event.isLimited {
                        content.title = String(localized: "한정 이벤트 시작! \(event.localizedName)")
                        content.body = String(localized: "기간 한정 규칙으로 도전하고 한정 보상을 받으세요.")
                    } else {
                        content.title = String(localized: "새 주간 이벤트 시작!")
                        content.body = String(localized: "이번 주 특별 규칙으로 도전하고 마일스톤 보석을 받으세요.")
                    }
                }
                content.sound = .default
                let components = Calendar.current.dateComponents([.year, .month, .day, .hour, .minute], from: item.date)
                let trigger = UNCalendarNotificationTrigger(dateMatching: components, repeats: false)
                self.center.add(UNNotificationRequest(identifier: item.id, content: content, trigger: trigger))
            }
        }
    }
}
