import SwiftUI
import MapKit

struct LiveTrackingView: View {
    @EnvironmentObject private var settings: AppSettings
    @EnvironmentObject private var store: ShipmentStore

    @State private var cameraPosition: MapCameraPosition = .region(
        MKCoordinateRegion(
            center: CLLocationCoordinate2D(latitude: 42.5, longitude: 12.5),
            span: MKCoordinateSpan(latitudeDelta: 10.5, longitudeDelta: 10.5)
        )
    )
    @State private var isDrawerExpanded: Bool = true
    @State private var dragOffset: CGFloat = 0
    @State private var showAddSheet: Bool = false

    private var l10n: L10n { L10n(lang: settings.language) }
    private var shipment: Shipment? { store.selectedShipment }

    private var geocodedEvents: [TrackingEvent] {
        shipment?.chronologicalGeocodedEvents ?? []
    }

    private var routeCoordinates: [CLLocationCoordinate2D] {
        geocodedEvents.compactMap(\.coordinate)
    }

    var body: some View {
        ZStack(alignment: .bottom) {
            // Full-screen native Apple MapKit in dark muted style
            Map(position: $cameraPosition) {
                if routeCoordinates.count >= 2 {
                    MapPolyline(coordinates: routeCoordinates)
                        .stroke(
                            Theme.accent,
                            style: StrokeStyle(lineWidth: 4, lineCap: .round, lineJoin: .round)
                        )
                }

                // Real geocoded event markers ONLY — never invented coordinates
                ForEach(Array(geocodedEvents.enumerated()), id: \.element.id) { index, event in
                    if let coord = event.coordinate {
                        let isFirst = (index == 0)
                        let isLatest = (index == geocodedEvents.count - 1)
                        Annotation(event.location ?? "", coordinate: coord) {
                            mapPin(isFirst: isFirst, isLatest: isLatest)
                        }
                    }
                }
            }
            .mapStyle(.standard(elevation: .realistic, emphasis: .muted))
            .mapControls {
                MapCompass()
            }
            .ignoresSafeArea(edges: .top)

            // Floating top native Liquid Glass header + shipment card + status notice
            VStack(spacing: 12) {
                topHeaderBar
                if let shipment {
                    floatingShipmentCard(shipment)
                    if routeCoordinates.isEmpty {
                        noCoordinatesPill
                    }
                }
                Spacer()
            }
            .padding(.horizontal, 16)
            .padding(.top, 10)

            // Collapsible Apple Maps-style Liquid Glass updates drawer (leaves native TabView accessible)
            collapsibleUpdatesDrawer
                .padding(.horizontal, 10)
                .padding(.bottom, 8)
        }
        .onAppear {
            fitMapToRealCoordinates()
        }
        .onChange(of: store.selectedShipmentId) { _, _ in
            fitMapToRealCoordinates()
        }
        .onChange(of: shipment?.syncedAt) { _, _ in
            fitMapToRealCoordinates()
        }
        .sheet(isPresented: $showAddSheet) {
            AddShipmentSheet { added in
                store.select(added)
            }
        }
    }

    private func mapPin(isFirst: Bool, isLatest: Bool) -> some View {
        ZStack {
            if isLatest {
                Circle()
                    .fill(Theme.accent.opacity(0.28))
                    .frame(width: 44, height: 44)
                Circle()
                    .fill(.white)
                    .frame(width: 30, height: 30)
                    .shadow(color: Theme.accent.opacity(0.6), radius: 8)
                Image(systemName: "box.truck.fill")
                    .font(.system(size: 13, weight: .bold))
                    .foregroundStyle(Theme.accent)
            } else if isFirst {
                Circle()
                    .fill(Theme.accent)
                    .frame(width: 24, height: 24)
                    .overlay(Circle().stroke(.white, lineWidth: 2))
                Image(systemName: "mappin")
                    .font(.system(size: 11, weight: .bold))
                    .foregroundStyle(.white)
            } else {
                Circle()
                    .fill(Theme.accent)
                    .frame(width: 22, height: 22)
                    .overlay(Circle().stroke(.white.opacity(0.85), lineWidth: 2))
                Image(systemName: "shippingbox.fill")
                    .font(.system(size: 10, weight: .bold))
                    .foregroundStyle(.white)
            }
        }
    }

    private var topHeaderBar: some View {
        GlassGroup(spacing: 10) {
            HStack {
                if store.shipments.count > 1 {
                    Menu {
                        ForEach(store.shipments) { item in
                            Button {
                                store.select(item)
                            } label: {
                                Label(item.displayTitle, systemImage: item.id == shipment?.id ? "checkmark" : "shippingbox")
                            }
                        }
                        Divider()
                        Button {
                            showAddSheet = true
                        } label: {
                            Label(l10n.addShipment, systemImage: "plus")
                        }
                    } label: {
                        Image(systemName: "list.bullet")
                            .font(.system(size: 16, weight: .semibold))
                            .foregroundStyle(Theme.textPrimary)
                            .frame(width: 42, height: 42)
                    }
                    .liquidGlassCircle(interactive: true)
                } else {
                    Button {
                        showAddSheet = true
                    } label: {
                        Image(systemName: "plus")
                            .font(.system(size: 16, weight: .semibold))
                            .foregroundStyle(Theme.textPrimary)
                            .frame(width: 42, height: 42)
                    }
                    .buttonStyle(.plain)
                    .liquidGlassCircle(interactive: true)
                }

                Spacer()

                Text(l10n.liveTrackingTitle)
                    .font(.headline.weight(.bold))
                    .foregroundStyle(Theme.textPrimary)
                    .padding(.horizontal, 18)
                    .padding(.vertical, 10)
                    .liquidGlassCapsule()

                Spacer()

                Button {
                    if let current = shipment {
                        Task {
                            await store.refreshShipment(current, backendURL: settings.normalizedBackendURL)
                        }
                    }
                } label: {
                    Group {
                        if store.isLoading {
                            ProgressView()
                                .tint(Theme.accent)
                        } else {
                            Image(systemName: "arrow.clockwise")
                                .font(.system(size: 16, weight: .semibold))
                                .foregroundStyle(Theme.textPrimary)
                        }
                    }
                    .frame(width: 42, height: 42)
                }
                .buttonStyle(.plain)
                .disabled(shipment == nil || store.isLoading)
                .liquidGlassCircle(interactive: true)
            }
        }
    }

    private func floatingShipmentCard(_ s: Shipment) -> some View {
        HStack(spacing: 12) {
            ZStack {
                Circle()
                    .fill(Theme.surfaceElevated)
                    .frame(width: 42, height: 42)
                Image(systemName: "shippingbox.fill")
                    .font(.system(size: 17))
                    .foregroundStyle(Theme.accent)
            }

            VStack(alignment: .leading, spacing: 3) {
                Text(s.displayTitle)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Theme.textPrimary)
                    .lineLimit(1)
                Text("ID:\(s.trackingNumber)")
                    .font(.system(.caption, design: .monospaced))
                    .foregroundStyle(Theme.textSecondary)
                    .lineLimit(1)
            }

            Spacer()

            Text(l10n.statusShort(s.statusCategory))
                .font(.caption2.weight(.bold))
                .foregroundStyle(.white)
                .padding(.horizontal, 10)
                .padding(.vertical, 5)
                .background(Theme.color(for: s.statusCategory), in: Capsule())
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
        .liquidGlassCard(cornerRadius: 22)
    }

    private var noCoordinatesPill: some View {
        HStack(spacing: 8) {
            Image(systemName: "location.slash.fill")
                .font(.caption)
                .foregroundStyle(Theme.accent)
            Text(l10n.noCoordinatesYet)
                .font(.caption.weight(.medium))
                .foregroundStyle(Theme.textPrimary)
                .lineLimit(2)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 9)
        .liquidGlassCapsule()
    }

    private var collapsibleUpdatesDrawer: some View {
        VStack(spacing: 0) {
            // Drag handle + Updates Header + IT | EN toggle right next to it
            VStack(spacing: 10) {
                Capsule()
                    .fill(Color.white.opacity(0.32))
                    .frame(width: 42, height: 5)
                    .padding(.top, 10)

                HStack(spacing: 10) {
                    Button {
                        withAnimation(.spring(response: 0.36, dampingFraction: 0.84)) {
                            isDrawerExpanded.toggle()
                        }
                    } label: {
                        HStack(spacing: 8) {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(l10n.courierUpdates)
                                    .font(.headline.weight(.bold))
                                    .foregroundStyle(Theme.textPrimary)

                                if let s = shipment {
                                    Text(s.courierName ?? l10n.statusLabel(s.statusCategory))
                                        .font(.caption)
                                        .foregroundStyle(Theme.textSecondary)
                                        .lineLimit(1)
                                }
                            }

                            Image(systemName: isDrawerExpanded ? "chevron.down.circle.fill" : "chevron.up.circle.fill")
                                .font(.title3)
                                .foregroundStyle(Theme.accent)
                        }
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)

                    Spacer()

                    // Native Liquid Glass IT | EN toggle right beside the updates header
                    LanguageTogglePill()
                }
                .padding(.horizontal, 18)
                .padding(.bottom, isDrawerExpanded ? 8 : 14)
            }
            .contentShape(Rectangle())
            .gesture(
                DragGesture(minimumDistance: 8)
                    .onChanged { value in
                        dragOffset = value.translation.height
                    }
                    .onEnded { value in
                        withAnimation(.spring(response: 0.36, dampingFraction: 0.84)) {
                            if value.translation.height > 40 {
                                isDrawerExpanded = false
                            } else if value.translation.height < -40 {
                                isDrawerExpanded = true
                            }
                            dragOffset = 0
                        }
                    }
            )

            if isDrawerExpanded {
                Divider()
                    .overlay(Theme.border)
                    .padding(.horizontal, 16)

                drawerExpandedContent
                    .transition(.opacity.combined(with: .move(edge: .bottom)))
            }
        }
        .frame(maxWidth: .infinity)
        .liquidGlassCard(cornerRadius: 32)
        .offset(y: max(-18, min(48, dragOffset * 0.35)))
    }

    @ViewBuilder
    private var drawerExpandedContent: some View {
        if let s = shipment {
            if s.events.isEmpty {
                VStack(spacing: 8) {
                    Image(systemName: "clock.badge.questionmark")
                        .font(.title2)
                        .foregroundStyle(Theme.accent)
                    Text(l10n.noEventsYet)
                        .font(.subheadline)
                        .foregroundStyle(Theme.textSecondary)
                        .multilineTextAlignment(.center)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 26)
                .padding(.horizontal, 20)
            } else {
                ScrollView {
                    VStack(alignment: .leading, spacing: 0) {
                        ForEach(Array(s.events.enumerated()), id: \.element.id) { index, event in
                            timelineRow(
                                event: event,
                                isLatest: index == 0,
                                isLast: index == s.events.count - 1
                            )
                        }
                    }
                    .padding(.horizontal, 18)
                    .padding(.vertical, 14)
                }
                .frame(maxHeight: 270)
            }
        } else {
            VStack(spacing: 12) {
                Text(l10n.noShipmentSelectedTitle)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Theme.textPrimary)
                Text(l10n.noShipmentSelectedBody)
                    .font(.caption)
                    .foregroundStyle(Theme.textSecondary)
                    .multilineTextAlignment(.center)
                Button {
                    showAddSheet = true
                } label: {
                    Label(l10n.trackFirstParcel, systemImage: "plus")
                        .font(.subheadline.weight(.semibold))
                }
                .glassPrimaryButton()
            }
            .padding(.vertical, 22)
            .padding(.horizontal, 20)
        }
    }

    private func timelineRow(event: TrackingEvent, isLatest: Bool, isLast: Bool) -> some View {
        HStack(alignment: .top, spacing: 14) {
            VStack(spacing: 0) {
                ZStack {
                    if isLatest {
                        Circle()
                            .fill(Theme.accent.opacity(0.28))
                            .frame(width: 22, height: 22)
                    }
                    Circle()
                        .fill(isLatest ? Theme.accent : Theme.surfaceElevated)
                        .frame(width: 12, height: 12)
                        .overlay(
                            Circle()
                                .stroke(Theme.accent, lineWidth: isLatest ? 0 : 2)
                        )
                }
                .frame(width: 22, height: 22)

                if !isLast {
                    Rectangle()
                        .fill(Theme.accent.opacity(0.35))
                        .frame(width: 2)
                        .frame(minHeight: 34)
                }
            }

            VStack(alignment: .leading, spacing: 3) {
                HStack(alignment: .top, spacing: 8) {
                    Text(event.statusDescription ?? event.statusMilestone ?? "—")
                        .font(.subheadline.weight(isLatest ? .semibold : .medium))
                        .foregroundStyle(isLatest ? Theme.textPrimary : Theme.textPrimary.opacity(0.85))
                        .fixedSize(horizontal: false, vertical: true)

                    Spacer(minLength: 6)

                    Text(DateParser.shortDisplay(event.occurredAt, language: settings.language))
                        .font(.caption2.weight(.medium))
                        .foregroundStyle(Theme.textSecondary)
                }

                if let loc = event.location, !loc.isEmpty {
                    Text(loc)
                        .font(.caption)
                        .foregroundStyle(Theme.textSecondary)
                }
            }
            .padding(.bottom, isLast ? 4 : 16)
        }
    }

    private func fitMapToRealCoordinates() {
        let coords = routeCoordinates
        guard !coords.isEmpty else { return }

        if coords.count == 1, let single = coords.first {
            withAnimation(.easeInOut(duration: 0.6)) {
                cameraPosition = .region(
                    MKCoordinateRegion(
                        center: single,
                        span: MKCoordinateSpan(latitudeDelta: 0.35, longitudeDelta: 0.35)
                    )
                )
            }
            return
        }

        let lats = coords.map(\.latitude)
        let lons = coords.map(\.longitude)
        guard let minLat = lats.min(), let maxLat = lats.max(),
              let minLon = lons.min(), let maxLon = lons.max() else { return }

        let center = CLLocationCoordinate2D(
            latitude: (minLat + maxLat) / 2.0 - (maxLat - minLat) * 0.12,
            longitude: (minLon + maxLon) / 2.0
        )
        let span = MKCoordinateSpan(
            latitudeDelta: max((maxLat - minLat) * 1.65, 0.25),
            longitudeDelta: max((maxLon - minLon) * 1.55, 0.25)
        )
        withAnimation(.easeInOut(duration: 0.6)) {
            cameraPosition = .region(MKCoordinateRegion(center: center, span: span))
        }
    }
}
