import SwiftUI

struct HomeView: View {
    @EnvironmentObject private var settings: AppSettings
    @EnvironmentObject private var store: ShipmentStore
    @Binding var selectedTab: AppTab

    @State private var searchText = ""
    @State private var selectedFilter: ShipmentFilter = .all
    @State private var showAddSheet = false
    @State private var showNotifications = false
    @State private var shipmentPendingDelete: Shipment?

    private var l10n: L10n { L10n(lang: settings.language) }

    private var filteredShipments: [Shipment] {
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

    private var heroShipments: [Shipment] {
        let active = store.activeShipments
        return active.isEmpty ? Array(store.shipments.prefix(3)) : Array(active.prefix(5))
    }

    var body: some View {
        NavigationStack {
            ZStack {
                Theme.background.ignoresSafeArea()

                ScrollView {
                    VStack(alignment: .leading, spacing: 22) {
                        topBar
                        if let error = store.lastError, !error.isEmpty {
                            Text(error)
                                .font(.caption)
                                .foregroundStyle(Theme.danger)
                                .padding(12)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .background(Theme.surface, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                                .transition(.opacity.combined(with: .move(edge: .top)))
                        }
                        currentShippingSection
                        recentHeader
                        searchAndAddBar
                        filterChips
                        shipmentsListSection
                    }
                    .animation(.spring(response: 0.42, dampingFraction: 0.86), value: filteredShipments.map(\.id))
                    .animation(.spring(response: 0.42, dampingFraction: 0.86), value: store.shipments.count)
                    .animation(.spring(response: 0.36, dampingFraction: 0.88), value: selectedFilter)
                    .padding(.horizontal, 18)
                    .padding(.top, 8)
                    .padding(.bottom, 28)
                }
                .refreshable {
                    await store.refreshAll(
                        backendURL: settings.normalizedBackendURL,
                        language: settings.language,
                        notificationsEnabled: settings.notificationsEnabled
                    )
                }
                .scrollDismissesKeyboard(.interactively)
            }
            .toolbar(.hidden, for: .navigationBar)
            .sheet(isPresented: $showAddSheet) {
                AddShipmentSheet { added in
                    store.select(added)
                    selectedTab = .liveTracking
                }
            }
            .sheet(isPresented: $showNotifications) {
                NotificationsSheet(selectedTab: $selectedTab)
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

    private var topBar: some View {
        HStack(spacing: 12) {
            HStack(spacing: 10) {
                ZStack {
                    Circle()
                        .fill(Theme.heroGradient)
                        .frame(width: 38, height: 38)
                    Text(settings.initials)
                        .font(.subheadline.weight(.bold))
                        .foregroundStyle(.white)
                }

                VStack(alignment: .leading, spacing: 1) {
                    Text("\(l10n.greetingHello) \(settings.userName)")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(Theme.textPrimary)
                        .lineLimit(1)
                    Text(settings.userLocation)
                        .font(.caption2)
                        .foregroundStyle(Theme.textSecondary)
                        .lineLimit(1)
                }
                .padding(.trailing, 6)
            }
            .padding(5)
            .liquidGlassCapsule()

            Spacer(minLength: 4)

            GlassGroup(spacing: 10) {
                HStack(spacing: 8) {
                    LanguageTogglePill()

                    Button {
                        showNotifications = true
                        Task {
                            if settings.notificationsEnabled {
                                await LocalNotificationService.shared.refreshAuthorizationStatus()
                                if LocalNotificationService.shared.authorizationStatus == .notDetermined {
                                    _ = await LocalNotificationService.shared.requestPermission()
                                }
                            }
                        }
                    } label: {
                        ZStack(alignment: .topTrailing) {
                            Image(systemName: "bell.fill")
                                .font(.system(size: 16, weight: .semibold))
                                .foregroundStyle(Theme.textPrimary)
                                .frame(width: 40, height: 40)

                            if store.unreadNotificationCount > 0 {
                                Text(store.unreadNotificationCount > 9 ? "9+" : "\(store.unreadNotificationCount)")
                                    .font(.system(size: 9, weight: .bold))
                                    .foregroundStyle(.white)
                                    .padding(.horizontal, 4)
                                    .padding(.vertical, 1)
                                    .background(Theme.accent, in: Capsule())
                                    .offset(x: -6, y: 6)
                                    .accessibilityLabel(l10n.unreadBadgeAccessibility)
                            }
                        }
                        .contentShape(Circle())
                    }
                    .buttonStyle(.plain)
                    .liquidGlassCircle(interactive: true)
                    .accessibilityLabel(l10n.notificationsTitle)
                }
            }
        }
    }

    private var currentShippingSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(l10n.currentShipping)
                .font(.title3.weight(.bold))
                .foregroundStyle(Theme.textPrimary)

            if heroShipments.isEmpty {
                emptyHeroCard
            } else if heroShipments.count == 1, let first = heroShipments.first {
                heroCard(for: first)
            } else {
                TabView {
                    ForEach(heroShipments) { shipment in
                        heroCard(for: shipment)
                            .padding(.bottom, 26)
                    }
                }
                .tabViewStyle(.page(indexDisplayMode: .automatic))
                .frame(height: 214)
            }
        }
    }

    private var emptyHeroCard: some View {
        Button {
            showAddSheet = true
        } label: {
            ZStack(alignment: .bottomTrailing) {
                RoundedRectangle(cornerRadius: 28, style: .continuous)
                    .fill(Theme.heroGradient)

                Image(systemName: "shippingbox.fill")
                    .font(.system(size: 86, weight: .semibold))
                    .foregroundStyle(.white.opacity(0.18))
                    .offset(x: 10, y: 12)
                    .allowsHitTesting(false)

                VStack(alignment: .leading, spacing: 12) {
                    HStack(alignment: .top, spacing: 12) {
                        Text(l10n.emptyHomeTitle)
                            .font(.title3.weight(.bold))
                            .foregroundStyle(.white)
                            .multilineTextAlignment(.leading)
                            .fixedSize(horizontal: false, vertical: true)
                            .frame(maxWidth: .infinity, alignment: .leading)
                        Image(systemName: "plus")
                            .font(.headline.weight(.bold))
                            .foregroundStyle(Theme.accent)
                            .frame(width: 36, height: 36)
                            .background(.white, in: Circle())
                    }

                    Text(l10n.emptyHomeSubtitle)
                        .font(.subheadline)
                        .foregroundStyle(.white.opacity(0.9))
                        .multilineTextAlignment(.leading)
                        .fixedSize(horizontal: false, vertical: true)

                    HStack(spacing: 6) {
                        Image(systemName: "plus.circle.fill")
                        Text(l10n.trackFirstParcel)
                            .font(.subheadline.weight(.semibold))
                    }
                    .foregroundStyle(Theme.accent)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 8)
                    .background(.white, in: Capsule())
                }
                .padding(22)
            }
            .frame(maxWidth: .infinity)
            .clipShape(RoundedRectangle(cornerRadius: 28, style: .continuous))
            .contentShape(RoundedRectangle(cornerRadius: 28, style: .continuous))
        }
        .buttonStyle(.plain)
    }

    private func heroCard(for shipment: Shipment) -> some View {
        ZStack(alignment: .topTrailing) {
            Button {
                store.select(shipment)
                selectedTab = .liveTracking
            } label: {
                ZStack(alignment: .bottomTrailing) {
                    RoundedRectangle(cornerRadius: 28, style: .continuous)
                        .fill(Theme.heroGradient)

                    Image(systemName: "shippingbox.fill")
                        .font(.system(size: 92, weight: .semibold))
                        .foregroundStyle(.white.opacity(0.16))
                        .offset(x: 14, y: 16)
                        .allowsHitTesting(false)

                    VStack(alignment: .leading, spacing: 0) {
                        HStack(alignment: .top) {
                            VStack(alignment: .leading, spacing: 4) {
                                Text(shipment.displayTitle)
                                    .font(.system(size: 25, weight: .bold))
                                    .foregroundStyle(.white)
                                    .lineLimit(2)
                                    .fixedSize(horizontal: false, vertical: true)

                                Text(l10n.statusLabel(shipment.statusCategory))
                                    .font(.system(size: 20, weight: .semibold))
                                    .foregroundStyle(.white.opacity(0.92))
                                    .lineLimit(1)
                            }
                            .padding(.trailing, 78)

                            Spacer(minLength: 0)
                        }

                        HStack(spacing: 8) {
                            Text(shipment.trackingNumber)
                                .font(.system(.caption, design: .monospaced).weight(.semibold))
                                .foregroundStyle(Theme.accent)
                                .lineLimit(1)
                                .padding(.horizontal, 12)
                                .padding(.vertical, 6)
                                .background(.white.opacity(0.88), in: Capsule())

                            if shipment.needsRequiredFields {
                                Text(l10n.capNeededBadge)
                                    .font(.caption2.weight(.bold))
                                    .foregroundStyle(.white)
                                    .padding(.horizontal, 10)
                                    .padding(.vertical, 6)
                                    .background(Theme.accentDeep, in: Capsule())
                            }
                        }
                        .padding(.top, 26)
                    }
                    .padding(20)
                    .frame(maxWidth: .infinity, minHeight: 168, alignment: .topLeading)
                    .overlay(alignment: .topTrailing) {
                        Image(systemName: "chevron.right")
                            .font(.subheadline.weight(.bold))
                            .foregroundStyle(Theme.accent)
                            .frame(width: 34, height: 34)
                            .background(.white, in: Circle())
                            .padding(18)
                            .allowsHitTesting(false)
                    }
                }
                .clipShape(RoundedRectangle(cornerRadius: 28, style: .continuous))
                .contentShape(RoundedRectangle(cornerRadius: 28, style: .continuous))
            }
            .buttonStyle(.plain)

            Button {
                shipmentPendingDelete = shipment
            } label: {
                Image(systemName: "trash")
                    .font(.caption.weight(.bold))
                    .foregroundStyle(Theme.accentDeep)
                    .frame(width: 34, height: 34)
                    .background(.white, in: Circle())
                    .contentShape(Circle())
            }
            .buttonStyle(.plain)
            .padding(.top, 18)
            .padding(.trailing, 58)
            .accessibilityLabel(l10n.deleteShipmentAction)
        }
    }

    private var recentHeader: some View {
        HStack {
            Text(l10n.recentShipments)
                .font(.title3.weight(.bold))
                .foregroundStyle(Theme.textPrimary)
            Spacer()
            Button(l10n.viewAll) {
                selectedTab = .shipments
            }
            .font(.subheadline.weight(.medium))
            .foregroundStyle(Theme.textSecondary)
            .contentShape(Rectangle())
        }
    }

    private var searchAndAddBar: some View {
        HStack(spacing: 10) {
            HStack(spacing: 10) {
                Image(systemName: "magnifyingglass")
                    .foregroundStyle(Theme.textSecondary)
                TextField(l10n.searchPlaceholder, text: $searchText)
                    .foregroundStyle(Theme.textPrimary)
                    .autocorrectionDisabled()
                    .textInputAutocapitalization(.never)
                if !searchText.isEmpty {
                    Button {
                        searchText = ""
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .foregroundStyle(Theme.textSecondary)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 13)
            .background(Theme.surface, in: Capsule())
            .overlay(Capsule().stroke(Theme.border, lineWidth: 1).allowsHitTesting(false))

            Button {
                showAddSheet = true
            } label: {
                Image(systemName: "plus")
                    .font(.system(size: 18, weight: .bold))
                    .foregroundStyle(.white)
                    .frame(width: 48, height: 48)
                    .contentShape(Circle())
            }
            .buttonStyle(.plain)
            .liquidGlassCircle(interactive: true, tint: Theme.accent)
            .accessibilityLabel(l10n.addShipment)
        }
    }

    private var filterChips: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 10) {
                ForEach(ShipmentFilter.allCases) { filter in
                    let isSelected = selectedFilter == filter
                    Button {
                        withAnimation(.snappy(duration: 0.22)) {
                            selectedFilter = filter
                        }
                    } label: {
                        Text(l10n.filterLabel(filter))
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(isSelected ? .white : Theme.textSecondary)
                            .padding(.horizontal, 18)
                            .padding(.vertical, 10)
                            .background(
                                isSelected ? Theme.accent : Theme.surface,
                                in: Capsule()
                            )
                            .overlay(
                                Capsule().stroke(isSelected ? Color.clear : Theme.border, lineWidth: 1)
                                    .allowsHitTesting(false)
                            )
                            .contentShape(Capsule())
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    private var shipmentsListSection: some View {
        Group {
            if filteredShipments.isEmpty {
                VStack(spacing: 10) {
                    Image(systemName: "shippingbox")
                        .font(.title2)
                        .foregroundStyle(Theme.textTertiary)
                    Text(store.shipments.isEmpty ? l10n.emptyHomeTitle : l10n.noMatchingShipments)
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(Theme.textSecondary)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 34)
                .background(Theme.surface, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
            } else {
                LazyVStack(spacing: 12) {
                    ForEach(filteredShipments) { shipment in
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
                        .transition(.opacity.combined(with: .move(edge: .bottom)))
                    }
                }
            }
        }
    }
}

struct ShipmentRowCard: View {
    let shipment: Shipment
    let language: AppLanguage
    let onTap: () -> Void
    var onDelete: (() -> Void)? = nil

    private var l10n: L10n { L10n(lang: language) }

    private var listSubtitle: String {
        var parts = ["ID \(shipment.trackingNumber)"]
        if let courier = shipment.courierName, !courier.isEmpty, !shipment.nickname.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            parts.append(courier)
        }
        return parts.joined(separator: " · ")
    }

    var body: some View {
        HStack(spacing: 4) {
            Button(action: onTap) {
                HStack(spacing: 14) {
                    ZStack {
                        Circle()
                            .fill(Theme.surfaceElevated)
                            .frame(width: 46, height: 46)
                        Image(systemName: "shippingbox")
                            .font(.system(size: 18, weight: .medium))
                            .foregroundStyle(Theme.color(for: shipment.statusCategory))
                    }

                    VStack(alignment: .leading, spacing: 4) {
                        HStack(spacing: 8) {
                            Text(shipment.displayTitle)
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(Theme.textPrimary)
                                .lineLimit(1)
                            if shipment.needsRequiredFields {
                                Text(l10n.capNeededBadge)
                                    .font(.caption2.weight(.bold))
                                    .foregroundStyle(.white)
                                    .padding(.horizontal, 8)
                                    .padding(.vertical, 3)
                                    .background(Theme.accent, in: Capsule())
                            }
                        }

                        Text(listSubtitle)
                            .font(.caption)
                            .foregroundStyle(Theme.textSecondary)
                            .lineLimit(1)
                    }

                    Spacer(minLength: 4)

                    Image(systemName: "chevron.right")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(Theme.textTertiary)
                }
                .padding(.leading, 14)
                .padding(.vertical, 14)
                .padding(.trailing, onDelete == nil ? 14 : 4)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)

            if let onDelete {
                Button(action: onDelete) {
                    Image(systemName: "trash")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(Theme.textTertiary)
                        .frame(width: 32, height: 32)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(l10n.deleteShipmentAction)
                .padding(.trailing, 12)
            }
        }
        .background(Theme.surface, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .stroke(Theme.border, lineWidth: 1)
                .allowsHitTesting(false)
        )
        .contextMenu {
            Button {
                onTap()
            } label: {
                Label(l10n.openLiveAction, systemImage: "map")
            }
            if let onDelete {
                Button(role: .destructive, action: onDelete) {
                    Label(l10n.deleteShipmentAction, systemImage: "trash")
                }
            }
        }
    }
}
