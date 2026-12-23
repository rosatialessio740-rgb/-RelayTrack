import SwiftUI

struct NotificationsSheet: View {
    @EnvironmentObject private var settings: AppSettings
    @EnvironmentObject private var store: ShipmentStore
    @Environment(\.dismiss) private var dismiss

    private var l10n: L10n { L10n(lang: settings.language) }

    var body: some View {
        NavigationStack {
            ZStack {
                Theme.background.ignoresSafeArea()

                if store.notifications.isEmpty {
                    VStack(spacing: 12) {
                        Image(systemName: "bell.slash")
                            .font(.system(size: 38))
                            .foregroundStyle(Theme.textTertiary)
                        Text(l10n.noNotifications)
                            .font(.subheadline)
                            .foregroundStyle(Theme.textSecondary)
                    }
                } else {
                    List(store.notifications) { item in
                        VStack(alignment: .leading, spacing: 5) {
                            HStack {
                                Text(item.shipmentTitle)
                                    .font(.subheadline.weight(.semibold))
                                    .foregroundStyle(Theme.textPrimary)
                                Spacer()
                                if let date = item.date {
                                    Text(date, style: .relative)
                                        .font(.caption2)
                                        .foregroundStyle(Theme.textSecondary)
                                }
                            }
                            Text(item.message)
                                .font(.caption)
                                .foregroundStyle(Theme.textPrimary.opacity(0.9))
                            if let loc = item.location, !loc.isEmpty {
                                Text(loc)
                                    .font(.caption2)
                                    .foregroundStyle(Theme.accent)
                            }
                        }
                        .padding(.vertical, 4)
                        .listRowBackground(Theme.surface)
                    }
                    .scrollContentBackground(.hidden)
                }
            }
            .navigationTitle(l10n.notificationsTitle)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button(l10n.done) { dismiss() }
                }
            }
        }
        .presentationDetents([.medium, .large])
    }
}
