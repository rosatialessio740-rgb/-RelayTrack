import Foundation
import SwiftUI

enum AppLanguage: String, Codable, CaseIterable, Identifiable {
    case it = "it"
    case en = "en"

    var id: String { rawValue }
    var shortLabel: String { rawValue.uppercased() }
}

enum AppTab: Int, Hashable {
    case home = 0
    case liveTracking = 1
    case shipments = 2
    case profile = 3
}

enum LiveTrackingViewMode: String, CaseIterable, Identifiable {
    case timeline
    case map

    var id: String { rawValue }
}

@MainActor
final class AppSettings: ObservableObject {
    static let defaultBackendURL = "https://relaytrack-api.relaytrack.workers.dev"
    static let legacyLANBackendURL = "http://192.168.0.214:8787"
    private static let backendURLKey = "relaytrack.backendURL"

    @AppStorage("relaytrack.language") var languageRaw: String = AppLanguage.it.rawValue
    @AppStorage("relaytrack.backendURL") var backendURL: String = AppSettings.defaultBackendURL
    @AppStorage("relaytrack.userName") var userName: String = "Alessio"
    @AppStorage("relaytrack.userLocation") var userLocation: String = "Italia"
    @AppStorage("relaytrack.notificationsEnabled") var notificationsEnabled: Bool = true
    @AppStorage("hasCompletedOnboarding") var hasCompletedOnboarding: Bool = false
    @AppStorage("relaytrack.liveTrackingViewMode") var liveTrackingViewModeRaw: String = LiveTrackingViewMode.timeline.rawValue

    var liveTrackingViewMode: LiveTrackingViewMode {
        get { LiveTrackingViewMode(rawValue: liveTrackingViewModeRaw) ?? .timeline }
        set {
            liveTrackingViewModeRaw = newValue.rawValue
            objectWillChange.send()
        }
    }

    init() {
        migrateLegacyBackendURLIfNeeded()
    }

    /// If a previous install stored the LAN PC URL (or an empty value), switch to the cloud Workers backend.
    private func migrateLegacyBackendURLIfNeeded() {
        let stored = (UserDefaults.standard.string(forKey: Self.backendURLKey) ?? "")
            .trimmingCharacters(in: .whitespacesAndNewlines)
        let normalized = stored.hasSuffix("/") ? String(stored.dropLast()) : stored
        if normalized.isEmpty || normalized == Self.legacyLANBackendURL {
            UserDefaults.standard.set(Self.defaultBackendURL, forKey: Self.backendURLKey)
            backendURL = Self.defaultBackendURL
        }
    }

    var language: AppLanguage {
        get { AppLanguage(rawValue: languageRaw) ?? .it }
        set {
            languageRaw = newValue.rawValue
            objectWillChange.send()
        }
    }

    func toggleLanguage() {
        withAnimation(.snappy(duration: 0.25)) {
            language = (language == .it) ? .en : .it
        }
    }

    var initials: String {
        let parts = userName
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .split(separator: " ")
        let letters = parts.prefix(2).compactMap { $0.first }
        if letters.isEmpty { return "RT" }
        return String(letters).uppercased()
    }

    var normalizedBackendURL: String {
        let trimmed = backendURL.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.isEmpty { return Self.defaultBackendURL }
        let withoutSlash = trimmed.hasSuffix("/") ? String(trimmed.dropLast()) : trimmed
        if withoutSlash == Self.legacyLANBackendURL { return Self.defaultBackendURL }
        return withoutSlash
    }

    func resetBackendURLToDefault() {
        backendURL = Self.defaultBackendURL
        UserDefaults.standard.set(Self.defaultBackendURL, forKey: Self.backendURLKey)
    }
}
