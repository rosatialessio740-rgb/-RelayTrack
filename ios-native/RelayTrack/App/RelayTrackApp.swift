import SwiftUI

@main
struct RelayTrackApp: App {
    @StateObject private var settings = AppSettings()
    @StateObject private var store = ShipmentStore()

    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(settings)
                .environmentObject(store)
                .preferredColorScheme(.dark)
                .tint(Theme.accent)
        }
    }
}
