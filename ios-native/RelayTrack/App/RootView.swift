import SwiftUI

struct RootView: View {
    @EnvironmentObject private var settings: AppSettings
    @EnvironmentObject private var store: ShipmentStore
    @EnvironmentObject private var notifications: LocalNotificationService
    @Environment(\.scenePhase) private var scenePhase
    @State private var selectedTab: AppTab = .home

    private var l10n: L10n { L10n(lang: settings.language) }

    var body: some View {
        ZStack {
            if !settings.hasCompletedOnboarding {
                OnboardingView()
                    .transition(.opacity.combined(with: .scale(scale: 0.98)))
            } else {
                mainTabs
                    .transition(.opacity)
            }
        }
        .animation(.spring(response: 0.45, dampingFraction: 0.88), value: settings.hasCompletedOnboarding)
        .task {
            await store.loadCouriers(backendURL: settings.normalizedBackendURL)
        }
        .onChange(of: store.pendingOpenShipmentId) { _, shipmentId in
            guard let shipmentId else { return }
            if let shipment = store.shipments.first(where: { $0.id == shipmentId }) {
                store.select(shipment)
                selectedTab = .liveTracking
            }
            store.pendingOpenShipmentId = nil
        }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active {
                Task {
                    await notifications.refreshAuthorizationStatus()
                    await AppServices.shared.refreshShipmentsOnForegroundIfNeeded()
                }
            } else if phase == .background {
                BackgroundRefreshScheduler.schedule()
            }
        }
    }

    private var mainTabs: some View {
        TabView(selection: $selectedTab) {
            Tab(l10n.tabHome, systemImage: "house.fill", value: AppTab.home) {
                HomeView(selectedTab: $selectedTab)
            }
            Tab(l10n.tabTracking, systemImage: "map.fill", value: AppTab.liveTracking) {
                LiveTrackingView(selectedTab: $selectedTab)
            }
            Tab(l10n.tabShipments, systemImage: "shippingbox.fill", value: AppTab.shipments) {
                ShipmentsView(selectedTab: $selectedTab)
            }
            Tab(l10n.tabProfile, systemImage: "person.crop.circle.fill", value: AppTab.profile) {
                ProfileSettingsView()
            }
        }
        .tint(Theme.accent)
    }
}
