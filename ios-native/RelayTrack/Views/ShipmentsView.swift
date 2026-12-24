import SwiftUI

struct ShipmentsView: View {
    @EnvironmentObject private var settings: AppSettings
    @EnvironmentObject private var store: ShipmentStore
    @Binding var selectedTab: AppTab

    @State private var searchText = ""
    @State private var selectedFilter: ShipmentFilter = .all
    @State private var showAddSheet = false
    @State private var shipmentPendingDelete: Shipment?

    private var l10n: L10n { L10n(lang: settings.language) }

    private var filtered: [Shipment] {
        store.shipments.filter { s in
            let matchesFilter: Bool
            switch selectedFilter {
            case .all: matchesFilter = true
            case .pending: matchesFilter = (s.statusCategory == .pending || s.statusCategory == .exception)
            case .onDelivery: matchesFilter = (s.statusCategory == .onDelivery)
            case .delivered: matchesFilter = (s.statusCategory == .delivered)
            }
            guard matchesFilter else { return false }
            let q = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
            if q.isEmpty { return true }
            return s.displayTitle.localizedCaseInsensitiveContains(q)
                || s.trackingNumber.localizedCaseInsensitiveContains(q)
                || (s.courierName?.localizedCaseInsensitiveContains(q) ?? false)
        }
    }

    var body: some View {
        NavigationStack {
            ZStack {
                Theme.background.ignoresSafeArea()

                VStack(spacing: 12) {
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 10) {
                            ForEach(ShipmentFilter.allCases) { filter in
                                let active = selectedFilter == filter
                                Button {
                                    withAnimation(.snappy(duration: 0.22)) {
                                        selectedFilter = filter
                                    }
                                } label: {
                                    Text(l10n.filterLabel(filter))
                                        .font(.subheadline.weight(.semibold))
                                        .foregroundStyle(active ? .white : Theme.textSecondary)
                                        .padding(.horizontal, 16)
                                        .padding(.vertical, 8)
                                        .background(active ? Theme.accent : Theme.surface, in: Capsule())
                                        .contentShape(Capsule())
                                }
                                .buttonStyle(.plain)
                            }
                        }
                        .padding(.horizontal, 16)
                    }
                    .padding(.top, 4)

                    if filtered.isEmpty {
                        Spacer()
                        VStack(spacing: 12) {
                            Image(systemName: "shippingbox")
                                .font(.system(size: 40))
                                .foregroundStyle(Theme.textTertiary)
                            Text(store.shipments.isEmpty ? l10n.emptyHomeTitle : l10n.noMatchingShipments)
                                .font(.headline)
                                .foregroundStyle(Theme.textSecondary)
                            Button {
                                showAddSheet = true
                            } label: {
                                Label(l10n.addShipment, systemImage: "plus")
                            }
                            .glassPrimaryButton()
                        }
                        Spacer()
                    } else {
                        List {
                            ForEach(filtered) { shipment in
                                ShipmentRowCard(
                                    shipment: shipment,
                                    language: settings.language,
                                    onTap: {
                                        store.select(shipment)
                                        selectedTab = .liveTracking
                                    },
                                    onDelete: {
                                        shipmentPendingDelete = shipment
                                    }
                                )
                                .listRowInsets(EdgeInsets(top: 6, leading: 16, bottom: 6, trailing: 16))
                                .listRowBackground(Color.clear)
                                .listRowSeparator(.hidden)
                                .swipeActions(edge: .trailing, allowsFullSwipe: false) {
                                    Button(role: .destructive) {
                                        shipmentPendingDelete = shipment
                                    } label: {
                                        Label(l10n.deleteAction, systemImage: "trash")
                                    }
                                }
                            }
                        }
                        .listStyle(.plain)
                        .scrollContentBackground(.hidden)
                        .refreshable {
                            await store.refreshAll(
                                backendURL: settings.normalizedBackendURL,
                                language: settings.language,
                                notificationsEnabled: settings.notificationsEnabled
                            )
                        }
                        .animation(.spring(response: 0.42, dampingFraction: 0.86), value: filtered.map(\.id))
                    }
                }
            }
            .navigationTitle(l10n.allShipmentsTitle)
            .searchable(text: $searchText, prompt: l10n.searchPlaceholder)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        showAddSheet = true
                    } label: {
                        Image(systemName: "plus")
                            .contentShape(Rectangle())
                    }
                }
            }
            .sheet(isPresented: $showAddSheet) {
                AddShipmentSheet { added in
                    store.select(added)
                    selectedTab = .liveTracking
                }
            }
            .alert(
                l10n.deleteShipmentTitle,
                isPresented: Binding(
                    get: { shipmentPendingDelete != nil },
                    set: { if !$0 { shipmentPendingDelete = nil } }
                ),
                presenting: shipmentPendingDelete
            ) { shipment in
                Button(l10n.deleteAction, role: .destructive) {
                    store.delete(shipment)
                    shipmentPendingDelete = nil
                }
                Button(l10n.cancel, role: .cancel) {
                    shipmentPendingDelete = nil
                }
            } message: { shipment in
                Text(l10n.deleteShipmentMessage(shipment.displayTitle))
            }
        }
    }
}
