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

@MainActor
final class AppSettings: ObservableObject {
    static let defaultBackendURL = "http://192.168.0.214:8787"

    @AppStorage("relaytrack.language") var languageRaw: String = AppLanguage.it.rawValue
    @AppStorage("relaytrack.backendURL") var backendURL: String = AppSettings.defaultBackendURL
    @AppStorage("relaytrack.userName") var userName: String = "Alessio"
    @AppStorage("relaytrack.userLocation") var userLocation: String = "Italia"
    @AppStorage("relaytrack.notificationsEnabled") var notificationsEnabled: Bool = true
    @AppStorage("hasCompletedOnboarding") var hasCompletedOnboarding: Bool = false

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
        return trimmed.hasSuffix("/") ? String(trimmed.dropLast()) : trimmed
    }
}
