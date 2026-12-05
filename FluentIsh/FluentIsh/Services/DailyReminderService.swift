import Foundation
import UserNotifications

enum DailyReminderError: LocalizedError {
    case permissionDenied
    case invalidTime
    case invalidGoal

    var errorDescription: String? {
        switch self {
        case .permissionDenied:
            "Allow notifications for Fluent·ish in Settings to use a daily reminder."
        case .invalidTime:
            "Choose a valid reminder time."
        case .invalidGoal:
            "Choose a daily practice goal greater than zero minutes."
        }
    }
}

enum DailyReminderService {
    static let identifier = "daily-learning-reminder"
    static let defaultMinuteOfDay = 12 * 60

    static func request(hour: Int, minute: Int, dailyGoalMinutes: Int) throws -> UNNotificationRequest {
        guard (0..<24).contains(hour), (0..<60).contains(minute) else {
            throw DailyReminderError.invalidTime
        }
        guard dailyGoalMinutes > 0 else {
            throw DailyReminderError.invalidGoal
        }

        let content = UNMutableNotificationContent()
        content.title = "Time for your daily language lesson"
        content.body = "Your \(dailyGoalMinutes)-minute daily practice goal is ready. Open Fluent·ish to keep your streak going."
        content.sound = .default

        var dateComponents = DateComponents()
        dateComponents.hour = hour
        dateComponents.minute = minute
        let trigger = UNCalendarNotificationTrigger(dateMatching: dateComponents, repeats: true)
        return UNNotificationRequest(identifier: identifier, content: content, trigger: trigger)
    }

    static func schedule(hour: Int, minute: Int, dailyGoalMinutes: Int) async throws {
        let center = UNUserNotificationCenter.current()
        let settings = await center.notificationSettings()

        if settings.authorizationStatus == .notDetermined {
            let granted = try await center.requestAuthorization(options: [.alert, .sound, .badge])
            guard granted else { throw DailyReminderError.permissionDenied }
        } else if settings.authorizationStatus == .denied {
            throw DailyReminderError.permissionDenied
        }

        let notification = try request(hour: hour, minute: minute, dailyGoalMinutes: dailyGoalMinutes)
        center.removePendingNotificationRequests(withIdentifiers: [identifier])
        try await center.add(notification)
    }

    static func cancel() {
        UNUserNotificationCenter.current()
            .removePendingNotificationRequests(withIdentifiers: [identifier])
    }
}
