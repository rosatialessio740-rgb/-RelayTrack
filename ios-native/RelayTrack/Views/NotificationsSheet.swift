import SwiftUI

struct NotificationsSheet: View {
    @EnvironmentObject private var settings: AppSettings
    @EnvironmentObject private var store: ShipmentStore
    @Environment(\.dismiss) private var dismiss
    @Binding var selectedTab: AppTab

    private var l10n: L10n { L10n(lang: settings.language) }

    var body: some View {
        NavigationStack {
            ZStack {
                Theme.background.ignoresSafeArea()

                if store.notificationFeed.isEmpty {
                    VStack(spacing: 12) {
                        Image(systemName: "bell.slash")
                            .font(.system(size: 38))
                            .foregroundStyle(Theme.textTertiary)
                        Text(l10n.noNotifications)
                            .font(.subheadline)
                            .foregroundStyle(Theme.textSecondary)
                        Text(l10n.noNotificationsBody)
                            .font(.caption)
                            .foregroundStyle(Theme.textTertiary)
                            .multilineTextAlignment(.center)
                            .padding(.horizontal, 28)
                    }
                } else {
                    List(store.notificationFeed) { item in
                        Button {
                            open(item)
                        } label: {
                            VStack(alignment: .leading, spacing: 5) {
                                HStack {
                                    Text(item.title)
                                        .font(.subheadline.weight(item.isRead ? .medium : .semibold))
                                        .foregroundStyle(Theme.textPrimary)
                                    Spacer()
                                    Text(item.createdAt, style: .relative)
                                        .font(.caption2)
                                        .foregroundStyle(Theme.textSecondary)
                                }
                                Text(item.body)
                                    .font(.caption)
                                    .foregroundStyle(Theme.textPrimary.opacity(0.9))
                                if !item.trackingNumber.isEmpty {
                                    Text(item.trackingNumber)
                                        .font(.system(.caption2, design: .monospaced))
                                        .foregroundStyle(Theme.accent)
                                }
                                if let loc = item.location, !loc.isEmpty {
                                    Text(loc)
                                        .font(.caption2)
                                        .foregroundStyle(Theme.accent)
                                }
                            }
                            .padding(.vertical, 4)
                            .opacity(item.isRead ? 0.72 : 1)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .listRowBackground(Theme.surface)
                    }
                    .scrollContentBackground(.hidden)
                }
            }
            .navigationTitle(l10n.notificationsTitle)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(l10n.done) { dismiss() }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button(l10n.markAllRead) {
                        store.markAllNotificationsRead()
                    }
                    .disabled(store.unreadNotificationCount == 0)
                }
                ToolbarItem(placement: .bottomBar) {
                    Button(l10n.clearNotifications, role: .destructive) {
                        store.clearNotifications()
                    }
                    .disabled(store.notificationFeed.isEmpty)
                }
            }
        }
        .presentationDetents([.medium, .large])
    }

    private func open(_ item: NotificationEntry) {
        store.markNotificationRead(item.id)
        if let shipmentId = item.shipmentId,
           let shipment = store.shipments.first(where: { $0.id == shipmentId }) {
            store.select(shipment)
            selectedTab = .liveTracking
        }
        dismiss()
    }
}
