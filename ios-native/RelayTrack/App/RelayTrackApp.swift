import SwiftUI
import UserNotifications

final class AppDelegate: NSObject, UIApplicationDelegate {
    func application(
        _ application: UIApplication,
        didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]? = nil
    ) -> Bool {
        MainActor.assumeIsolated {
            LocalNotificationService.shared.configure()
        }
        BackgroundRefreshScheduler.register()
        BackgroundRefreshScheduler.schedule()
        return true
    }

    func applicationDidEnterBackground(_ application: UIApplication) {
        BackgroundRefreshScheduler.schedule()
    }
}

@main
struct RelayTrackApp: App {
    @UIApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    @ObservedObject private var settings = AppServices.shared.settings
    @ObservedObject private var store = AppServices.shared.store
    @ObservedObject private var notifications = AppServices.shared.notifications

    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(settings)
                .environmentObject(store)
                .environmentObject(notifications)
                .preferredColorScheme(.dark)
                .tint(Theme.accent)
        }
    }
}
