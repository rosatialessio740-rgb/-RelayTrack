import SwiftUI

struct ProfileSettingsView: View {
    @EnvironmentObject private var settings: AppSettings
    @EnvironmentObject private var store: ShipmentStore

    @State private var isTestingHealth = false
    @State private var healthResult: HealthCheckResult?
    @State private var healthError: String?
    @State private var showClearConfirm = false

    private var l10n: L10n { L10n(lang: settings.language) }

    var body: some View {
        NavigationStack {
            Form {
                // Header card
                Section {
                    HStack(spacing: 14) {
                        ZStack {
                            Circle()
                                .fill(Theme.heroGradient)
                                .frame(width: 56, height: 56)
                            Text(settings.initials)
                                .font(.title3.weight(.bold))
                                .foregroundStyle(.white)
                        }
                        VStack(alignment: .leading, spacing: 3) {
                            Text(settings.userName.isEmpty ? "RelayTrack" : settings.userName)
                                .font(.headline)
                                .foregroundStyle(Theme.textPrimary)
                            Text(l10n.nativeBadge)
                                .font(.caption)
                                .foregroundStyle(Theme.accent)
                        }
                    }
                    .padding(.vertical, 4)
                }

                // Local Profile
                Section(l10n.localProfileSection) {
                    HStack {
                        Text(l10n.nameLabel)
                            .foregroundStyle(Theme.textSecondary)
                        TextField(l10n.nameLabel, text: $settings.userName)
                            .multilineTextAlignment(.trailing)
                    }
                    HStack {
                        Text(l10n.locationLabel)
                            .foregroundStyle(Theme.textSecondary)
                        TextField(l10n.locationLabel, text: $settings.userLocation)
                            .multilineTextAlignment(.trailing)
                    }
                }

                // Preferences
                Section(l10n.preferencesSection) {
                    HStack {
                        Text(l10n.languageLabel)
                        Spacer()
                        LanguageTogglePill()
                    }
                    Toggle(l10n.notificationsToggle, isOn: $settings.notificationsEnabled)
                        .tint(Theme.accent)
                }

                // Backend Connection
                Section {
                    VStack(alignment: .leading, spacing: 6) {
                        Text(l10n.backendURLLabel)
                            .font(.caption)
                            .foregroundStyle(Theme.textSecondary)
                        TextField(AppSettings.defaultBackendURL, text: $settings.backendURL)
                            .font(.system(.subheadline, design: .monospaced))
                            .keyboardType(.URL)
                            .textInputAutocapitalization(.never)
                            .autocorrectionDisabled()
                    }
                    .padding(.vertical, 2)

                    Button {
                        Task { await runHealthCheck() }
                    } label: {
                        HStack {
                            if isTestingHealth {
                                ProgressView()
                                    .tint(Theme.accent)
                            } else {
                                Image(systemName: "network")
                                    .foregroundStyle(Theme.accent)
                            }
                            Text(isTestingHealth ? l10n.testingConnection : l10n.testConnection)
                            Spacer()
                        }
                    }
                    .disabled(isTestingHealth)

                    if let result = healthResult {
                        HStack(spacing: 10) {
                            Image(systemName: result.response.ok ? "checkmark.circle.fill" : "exclamationmark.triangle.fill")
                                .foregroundStyle(result.response.ok ? Theme.success : Theme.warning)
                            VStack(alignment: .leading, spacing: 2) {
                                Text("HTTP 200 • \(result.latencyMs) ms")
                                    .font(.caption.weight(.semibold))
                                    .foregroundStyle(Theme.textPrimary)
                                Text(result.response.ship24Configured ? l10n.ship24Ready : l10n.ship24Missing)
                                    .font(.caption2)
                                    .foregroundStyle(result.response.ship24Configured ? Theme.success : Theme.warning)
                            }
                        }
                    } else if let error = healthError {
                        HStack(spacing: 8) {
                            Image(systemName: "xmark.octagon.fill")
                                .foregroundStyle(Theme.danger)
                            Text(error)
                                .font(.caption)
                                .foregroundStyle(Theme.danger)
                        }
                    }

                    Button(l10n.resetDefaultURL) {
                        settings.backendURL = AppSettings.defaultBackendURL
                        healthResult = nil
                        healthError = nil
                    }
                    .foregroundStyle(Theme.textSecondary)
                } header: {
                    Text(l10n.backendSection)
                } footer: {
                    Text(l10n.backendHint)
                }

                // App Actions
                Section(l10n.appSection) {
                    Button(l10n.resetOnboarding) {
                        settings.hasCompletedOnboarding = false
                    }

                    Button(l10n.clearAllShipments, role: .destructive) {
                        showClearConfirm = true
                    }
                    .disabled(store.shipments.isEmpty)

                    HStack {
                        Text(l10n.versionLabel)
                        Spacer()
                        Text("2.0.0")
                            .foregroundStyle(Theme.textSecondary)
                    }
                }
            }
            .scrollContentBackground(.hidden)
            .background(Theme.background.ignoresSafeArea())
            .navigationTitle(l10n.profileTitle)
            .confirmationDialog(
                l10n.clearConfirmTitle,
                isPresented: $showClearConfirm,
                titleVisibility: .visible
            ) {
                Button(l10n.deleteAction, role: .destructive) {
                    store.clearAll()
                }
                Button(l10n.cancel, role: .cancel) {}
            } message: {
                Text(l10n.clearConfirmMessage)
            }
        }
    }

    private func runHealthCheck() async {
        isTestingHealth = true
        healthResult = nil
        healthError = nil
        defer { isTestingHealth = false }

        let client = APIClient(baseURL: settings.normalizedBackendURL)
        do {
            healthResult = try await client.checkHealth()
        } catch {
            healthError = error.localizedDescription
        }
    }
}
