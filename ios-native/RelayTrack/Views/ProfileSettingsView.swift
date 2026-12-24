import SwiftUI

struct ProfileSettingsView: View {
    @EnvironmentObject private var settings: AppSettings
    @EnvironmentObject private var store: ShipmentStore
    @EnvironmentObject private var notifications: LocalNotificationService

    @State private var isTestingHealth = false
    @State private var healthResult: HealthCheckResult?
    @State private var healthError: String?
    @State private var showClearConfirm = false
    @State private var isSendingTestNotification = false
    @State private var testNotificationMessage: String?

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
                }

                Section {
                    Toggle(l10n.notificationsToggle, isOn: Binding(
                        get: { settings.notificationsEnabled },
                        set: { newValue in
                            Task { await setNotificationsEnabled(newValue) }
                        }
                    ))
                    .tint(Theme.accent)

                    Button {
                        Task { await sendTestNotification() }
                    } label: {
                        HStack {
                            if isSendingTestNotification {
                                ProgressView()
                                    .tint(Theme.accent)
                            } else {
                                Image(systemName: "bell.badge")
                                    .foregroundStyle(Theme.accent)
                            }
                            Text(isSendingTestNotification ? l10n.sendingTestNotification : l10n.sendTestNotification)
                            Spacer()
                        }
                        .frame(minHeight: 44)
                        .contentShape(Rectangle())
                    }
                    .disabled(isSendingTestNotification)

                    if notifications.authorizationStatus == .denied {
                        Text(l10n.notificationsDeniedNote)
                            .font(.caption)
                            .foregroundStyle(Theme.warning)
                        Button(l10n.openIOSSettings) {
                            notifications.openSystemSettings()
                        }
                        .frame(minHeight: 44)
                    } else if notifications.authorizationStatus == .notDetermined {
                        Text(l10n.notificationPermissionNeeded)
                            .font(.caption)
                            .foregroundStyle(Theme.textSecondary)
                    }

                    if let testNotificationMessage {
                        Text(testNotificationMessage)
                            .font(.caption)
                            .foregroundStyle(Theme.textSecondary)
                    }
                } header: {
                    Text(l10n.notificationsSection)
                } footer: {
                    Text(l10n.notificationsLocalNote)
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
                        .frame(minHeight: 44)
                        .contentShape(Rectangle())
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
                        settings.resetBackendURLToDefault()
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
            .task {
                await notifications.refreshAuthorizationStatus()
            }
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

    private func setNotificationsEnabled(_ enabled: Bool) async {
        if enabled {
            await notifications.refreshAuthorizationStatus()
            if notifications.authorizationStatus == .denied {
                settings.notificationsEnabled = false
                return
            }
            if notifications.authorizationStatus == .notDetermined {
                let granted = await notifications.requestPermission()
                settings.notificationsEnabled = granted
                return
            }
            settings.notificationsEnabled = true
        } else {
            settings.notificationsEnabled = false
        }
    }

    private func sendTestNotification() async {
        isSendingTestNotification = true
        testNotificationMessage = nil
        defer { isSendingTestNotification = false }

        await notifications.refreshAuthorizationStatus()
        if notifications.authorizationStatus == .denied {
            settings.notificationsEnabled = false
            testNotificationMessage = l10n.testNotificationFailed
            return
        }

        let sent = await notifications.sendTestNotification(language: settings.language)
        if sent {
            settings.notificationsEnabled = true
            store.appendTestNotification(language: settings.language)
            testNotificationMessage = l10n.testNotificationSent
        } else {
            testNotificationMessage = l10n.testNotificationFailed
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
