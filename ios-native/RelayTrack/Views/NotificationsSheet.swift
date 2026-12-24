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
                            .font(.headline)
                            .foregroundStyle(Theme.textPrimary)
                        Text(l10n.noNotificationsBody)
                            .font(.subheadline)
                            .foregroundStyle(Theme.textSecondary)
                            .multilineTextAlignment(.center)
                            .padding(.horizontal, 28)
                    }
                } else {
                    ScrollView {
                        LazyVStack(spacing: 10) {
                            ForEach(store.notificationFeed) { item in
                                Button {
                                    open(item)
                                } label: {
                                    notificationRow(item)
                                }
                                .buttonStyle(.plain)
                            }
                        }
                        .padding(.horizontal, 16)
                        .padding(.vertical, 12)
                    }
                }
            }
            .navigationTitle(l10n.notificationsTitle)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(l10n.done) { dismiss() }
                        .reliableTapTarget(minWidth: 64, minHeight: 44)
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Menu {
                        Button(l10n.markAllRead) {
                            store.markAllNotificationsRead()
                        }
                        .disabled(store.unreadNotificationCount == 0)

                        Button(l10n.clearNotifications, role: .destructive) {
                            store.clearNotifications()
                        }
                        .disabled(store.notificationFeed.isEmpty)
                    } label: {
                        Image(systemName: "ellipsis.circle")
                            .frame(width: 44, height: 44)
                            .contentShape(Rectangle())
                    }
                }
            }
            .safeAreaInset(edge: .bottom) {
                if !store.notificationFeed.isEmpty {
                    HStack(spacing: 10) {
                        Button {
                            store.markAllNotificationsRead()
                        } label: {
                            Text(l10n.markAllRead)
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(Theme.textPrimary)
                                .frame(maxWidth: .infinity, minHeight: 44)
                                .contentShape(Rectangle())
                                .liquidGlassCapsule()
                        }
                        .buttonStyle(.plain)
                        .disabled(store.unreadNotificationCount == 0)

                        Button {
                            store.clearNotifications()
                        } label: {
                            Text(l10n.clearNotifications)
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(Theme.danger)
                                .frame(maxWidth: .infinity, minHeight: 44)
                                .contentShape(Rectangle())
                                .liquidGlassCapsule()
                        }
                        .buttonStyle(.plain)
                    }
                    .padding(.horizontal, 16)
                    .padding(.vertical, 10)
                    .background(Theme.background.opacity(0.92))
                }
            }
        }
        .presentationDetents([.medium, .large])
    }

    private func notificationRow(_ item: NotificationEntry) -> some View {
        HStack(alignment: .top, spacing: 12) {
            Circle()
                .fill(item.isRead ? Theme.surfaceElevated : Theme.accent)
                .frame(width: 10, height: 10)
                .padding(.top, 6)

            VStack(alignment: .leading, spacing: 5) {
                HStack {
                    Text(item.title)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(Theme.textPrimary)
                        .multilineTextAlignment(.leading)
                    Spacer()
                    Text(item.createdAt, style: .relative)
                        .font(.caption2)
                        .foregroundStyle(Theme.textSecondary)
                }
                Text(item.body)
                    .font(.caption)
                    .foregroundStyle(Theme.textPrimary.opacity(0.9))
                    .multilineTextAlignment(.leading)
                if !item.trackingNumber.isEmpty {
                    Text(item.trackingNumber)
                        .font(.system(.caption2, design: .monospaced))
                        .foregroundStyle(Theme.accent)
                }
                if let loc = item.location, !loc.isEmpty {
                    Text(loc)
                        .font(.caption2)
                        .foregroundStyle(Theme.textSecondary)
                }
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity, minHeight: 64, alignment: .leading)
        .contentShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
        .liquidGlassCard(cornerRadius: 18)
        .opacity(item.isRead ? 0.78 : 1)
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
