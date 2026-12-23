import SwiftUI

struct HomeView: View {
    @EnvironmentObject private var settings: AppSettings
    @EnvironmentObject private var store: ShipmentStore
    @Binding var selectedTab: AppTab

    @State private var searchText = ""
    @State private var selectedFilter: ShipmentFilter = .all
    @State private var showAddSheet = false
    @State private var showNotifications = false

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
                        currentShippingSection
                        recentHeader
                        searchAndAddBar
                        filterChips
                        shipmentsListSection
                    }
                    .padding(.horizontal, 18)
                    .padding(.top, 8)
                    .padding(.bottom, 28)
                }
                .refreshable {
                    await store.refreshAll(backendURL: settings.normalizedBackendURL)
                }
            }
            .toolbar(.hidden, for: .navigationBar)
            .sheet(isPresented: $showAddSheet) {
                AddShipmentSheet { added in
                    store.select(added)
                    selectedTab = .liveTracking
                }
            }
            .sheet(isPresented: $showNotifications) {
                NotificationsSheet()
            }
        }
    }

    private var topBar: some View {
        HStack(spacing: 12) {
            // User greeting pill in native Liquid Glass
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

            // Grouped sibling Liquid Glass controls: IT|EN + Notifications bell
            GlassGroup(spacing: 10) {
                HStack(spacing: 8) {
                    LanguageTogglePill()

                    Button {
                        showNotifications = true
                    } label: {
                        ZStack(alignment: .topTrailing) {
                            Image(systemName: "bell.fill")
                                .font(.system(size: 16, weight: .semibold))
                                .foregroundStyle(Theme.textPrimary)
                                .frame(width: 40, height: 40)

                            if !store.notifications.isEmpty && settings.notificationsEnabled {
                                Circle()
                                    .fill(Theme.accent)
                                    .frame(width: 8, height: 8)
                                    .offset(x: -9, y: 9)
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
                .frame(height: 222)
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

                VStack(alignment: .leading, spacing: 12) {
                    HStack {
                        Text(l10n.emptyHomeTitle)
                            .font(.title3.weight(.bold))
                            .foregroundStyle(.white)
                        Spacer()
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
        }
        .buttonStyle(.plain)
    }

    private func heroCard(for shipment: Shipment) -> some View {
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

                VStack(alignment: .leading, spacing: 14) {
                    HStack(alignment: .top) {
                        VStack(alignment: .leading, spacing: 4) {
                            Text(shipment.displayTitle)
                                .font(.title3.weight(.bold))
                                .foregroundStyle(.white)
                                .lineLimit(1)

                            if let courier = shipment.courierName, !courier.isEmpty {
                                Text(courier)
                                    .font(.caption.weight(.semibold))
                                    .foregroundStyle(.white.opacity(0.86))
                            }
                        }

                        Spacer()

                        Image(systemName: "chevron.right")
                            .font(.subheadline.weight(.bold))
                            .foregroundStyle(Theme.accent)
                            .frame(width: 34, height: 34)
                            .background(.white, in: Circle())
                    }

                    // Monospaced tracking ID white pill matching reference image
                    Text("ID:\(shipment.trackingNumber)")
                        .font(.system(.caption, design: .monospaced).weight(.semibold))
                        .foregroundStyle(Theme.accentDeep)
                        .lineLimit(1)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 8)
                        .background(.white, in: Capsule())

                    // 4-step visual progress bar
                    VStack(spacing: 6) {
                        HStack(spacing: 6) {
                            ForEach(1...4, id: \.self) { step in
                                Capsule()
                                    .fill(step <= shipment.statusCategory.progressStep ? Color.white : Color.white.opacity(0.3))
                                    .frame(height: 5)
                            }
                        }
                        HStack {
                            Text(l10n.statusLabel(shipment.statusCategory))
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(.white)
                            Spacer()
                            if let loc = shipment.latestLocation, !loc.isEmpty {
                                Text(loc)
                                    .font(.caption2)
                                    .foregroundStyle(.white.opacity(0.88))
                                    .lineLimit(1)
                            }
                        }
                    }
                }
                .padding(20)
            }
            .clipShape(RoundedRectangle(cornerRadius: 28, style: .continuous))
        }
        .buttonStyle(.plain)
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
                    }
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 13)
            .background(Theme.surface, in: Capsule())
            .overlay(Capsule().stroke(Theme.border, lineWidth: 1))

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
                            )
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
                        ShipmentRowCard(shipment: shipment, language: settings.language) {
                            store.select(shipment)
                            selectedTab = .liveTracking
                        }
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

    private var l10n: L10n { L10n(lang: language) }

    var body: some View {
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

                        Spacer(minLength: 4)

                        Text(l10n.statusShort(shipment.statusCategory))
                            .font(.caption2.weight(.semibold))
                            .foregroundStyle(Theme.color(for: shipment.statusCategory))
                            .padding(.horizontal, 8)
                            .padding(.vertical, 3)
                            .background(Theme.color(for: shipment.statusCategory).opacity(0.14), in: Capsule())
                    }

                    Text("ID:\(shipment.trackingNumber)")
                        .font(.system(.caption, design: .monospaced))
                        .foregroundStyle(Theme.textSecondary)
                        .lineLimit(1)

                    if let loc = shipment.latestLocation, !loc.isEmpty {
                        Text(loc)
                            .font(.caption2)
                            .foregroundStyle(Theme.textTertiary)
                            .lineLimit(1)
                    }
                }

                Image(systemName: "chevron.right")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(Theme.textTertiary)
            }
            .padding(14)
            .background(Theme.surface, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 22, style: .continuous)
                    .stroke(Theme.border, lineWidth: 1)
            )
        }
        .buttonStyle(.plain)
    }
}
