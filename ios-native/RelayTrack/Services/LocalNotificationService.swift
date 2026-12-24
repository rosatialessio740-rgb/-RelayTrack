import Foundation
import UIKit
import UserNotifications
import BackgroundTasks

@MainActor
final class LocalNotificationService: NSObject, ObservableObject, UNUserNotificationCenterDelegate {
    static let shared = LocalNotificationService()
    static let backgroundRefreshIdentifier = "com.relaytrack.app.refresh"

    @Published private(set) var authorizationStatus: UNAuthorizationStatus = .notDetermined

    private override init() {
        super.init()
    }

    func configure() {
        UNUserNotificationCenter.current().delegate = self
        Task { await refreshAuthorizationStatus() }
    }

    func refreshAuthorizationStatus() async {
        let settings = await UNUserNotificationCenter.current().notificationSettings()
        authorizationStatus = settings.authorizationStatus
    }

    @discardableResult
    func requestPermission() async -> Bool {
        do {
            let granted = try await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound, .badge])
            await refreshAuthorizationStatus()
            return granted
        } catch {
            await refreshAuthorizationStatus()
            return false
        }
    }

    func openSystemSettings() {
        guard let url = URL(string: UIApplication.openSettingsURLString) else { return }
        UIApplication.shared.open(url)
    }

    func postShipmentUpdate(_ entry: NotificationEntry, enabled: Bool) async {
        guard enabled else { return }
        await refreshAuthorizationStatus()
        guard authorizationStatus == .authorized || authorizationStatus == .provisional || authorizationStatus == .ephemeral else {
            return
        }

        let content = UNMutableNotificationContent()
        content.title = entry.title
        content.body = entry.body
        content.sound = .default
        content.userInfo = [
            "notificationId": entry.id.uuidString,
            "shipmentId": entry.shipmentId?.uuidString ?? "",
            "kind": entry.kind.rawValue
        ]

        let request = UNNotificationRequest(
            identifier: entry.id.uuidString,
            content: content,
            trigger: nil
        )
        try? await UNUserNotificationCenter.current().add(request)
    }

    func sendTestNotification(language: AppLanguage) async -> Bool {
        await refreshAuthorizationStatus()
        if authorizationStatus == .notDetermined {
            let granted = await requestPermission()
            if !granted { return false }
        } else if authorizationStatus == .denied {
            return false
        }

        let l10n = L10n(lang: language)
        let content = UNMutableNotificationContent()
        content.title = l10n.testNotificationTitle
        content.body = l10n.testNotificationBody
        content.sound = .default
        content.userInfo = ["kind": NotificationKind.test.rawValue]

        let request = UNNotificationRequest(
            identifier: "relaytrack-test-\(UUID().uuidString)",
            content: content,
            trigger: UNTimeIntervalNotificationTrigger(timeInterval: 0.4, repeats: false)
        )
        do {
            try await UNUserNotificationCenter.current().add(request)
            return true
        } catch {
            return false
        }
    }

    nonisolated func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        willPresent notification: UNNotification
    ) async -> UNNotificationPresentationOptions {
        [.banner, .list, .sound, .badge]
    }

    nonisolated func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        didReceive response: UNNotificationResponse
    ) async {
        let shipmentId = response.notification.request.content.userInfo["shipmentId"] as? String
        let notificationId = response.notification.request.content.userInfo["notificationId"] as? String
        await MainActor.run {
            if let notificationId, let uuid = UUID(uuidString: notificationId) {
                AppServices.shared.store.markNotificationRead(uuid)
            }
            if let shipmentId, let uuid = UUID(uuidString: shipmentId) {
                AppServices.shared.store.pendingOpenShipmentId = uuid
            }
        }
    }
}

enum BackgroundRefreshScheduler {
    static func register() {
        BGTaskScheduler.shared.register(
            forTaskWithIdentifier: LocalNotificationService.backgroundRefreshIdentifier,
            using: nil
        ) { task in
            guard let refreshTask = task as? BGAppRefreshTask else {
                task.setTaskCompleted(success: false)
                return
            }
            handle(refreshTask)
        }
    }

    static func schedule() {
        let request = BGAppRefreshTaskRequest(identifier: LocalNotificationService.backgroundRefreshIdentifier)
        request.earliestBeginDate = Date(timeIntervalSinceNow: 15 * 60)
        try? BGTaskScheduler.shared.submit(request)
    }

    private static func handle(_ task: BGAppRefreshTask) {
        schedule()
        let work = Task { @MainActor in
            await AppServices.shared.refreshShipmentsFromBackground()
        }
        task.expirationHandler = {
            work.cancel()
        }
        Task {
            _ = await work.value
            task.setTaskCompleted(success: !work.isCancelled)
        }
    }
}

@MainActor
final class AppServices {
    static let shared = AppServices()

    let settings = AppSettings()
    let store = ShipmentStore()
    let notifications = LocalNotificationService.shared

    private var lastForegroundRefreshAt: Date?

    private init() {}

    func refreshShipmentsFromBackground() async {
        await store.refreshAll(
            backendURL: settings.normalizedBackendURL,
            language: settings.language,
            notificationsEnabled: settings.notificationsEnabled
        )
    }

    func refreshShipmentsOnForegroundIfNeeded() async {
        if let lastForegroundRefreshAt, Date().timeIntervalSince(lastForegroundRefreshAt) < 20 {
            return
        }
        lastForegroundRefreshAt = Date()
        guard !store.shipments.isEmpty else { return }
        await store.refreshAll(
            backendURL: settings.normalizedBackendURL,
            language: settings.language,
            notificationsEnabled: settings.notificationsEnabled
        )
    }
}
