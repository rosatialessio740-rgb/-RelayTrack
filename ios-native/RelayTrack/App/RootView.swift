import SwiftUI

struct RootView: View {
    @EnvironmentObject private var settings: AppSettings
    @EnvironmentObject private var store: ShipmentStore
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
    }

    private var mainTabs: some View {
        TabView(selection: $selectedTab) {
            Tab(l10n.tabHome, systemImage: "house.fill", value: AppTab.home) {
                HomeView(selectedTab: $selectedTab)
            }
            Tab(l10n.tabTracking, systemImage: "map.fill", value: AppTab.liveTracking) {
                LiveTrackingView()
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
