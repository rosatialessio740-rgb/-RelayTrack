import SwiftUI
import MapKit

struct LiveTrackingView: View {
    @EnvironmentObject private var settings: AppSettings
    @EnvironmentObject private var store: ShipmentStore
    @Binding var selectedTab: AppTab

    @State private var cameraPosition: MapCameraPosition = .region(
        MKCoordinateRegion(
            center: CLLocationCoordinate2D(latitude: 42.5, longitude: 12.5),
            span: MKCoordinateSpan(latitudeDelta: 10.5, longitudeDelta: 10.5)
        )
    )
    @State private var isDrawerExpanded: Bool = true
    @State private var dragOffset: CGFloat = 0
    @State private var showAddSheet: Bool = false
    @State private var translatedByEventId: [String: String] = [:]
    @State private var showTranslated = false
    @State private var isTranslating = false
    @State private var translateError: String?
    @State private var missingPostCode = ""
    @State private var missingCountryCode = "IT"
    @State private var isUpdatingMissingFields = false
    @State private var missingFieldsError: String?
    @State private var showDeleteConfirm = false

    private var l10n: L10n { L10n(lang: settings.language) }
    private var shipment: Shipment? { store.selectedShipment }
    private var viewMode: LiveTrackingViewMode { settings.liveTrackingViewMode }

    private var geocodedEvents: [TrackingEvent] {
        shipment?.chronologicalGeocodedEvents ?? []
    }

    private var routeCoordinates: [CLLocationCoordinate2D] {
        geocodedEvents.compactMap(\.coordinate)
    }

    var body: some View {
        ZStack {
            Theme.background.ignoresSafeArea()

            if viewMode == .map {
                mapModeContent
                    .transition(.opacity.combined(with: .move(edge: .trailing)))
            } else {
                timelineModeContent
                    .transition(.opacity.combined(with: .move(edge: .leading)))
            }
        }
        .animation(.spring(response: 0.38, dampingFraction: 0.86), value: viewMode)
        .onAppear {
            fitMapToRealCoordinates()
            seedMissingFieldInputs()
            pollAutoDetectIfNeeded()
        }
        .onChange(of: store.selectedShipmentId) { _, _ in
            fitMapToRealCoordinates()
            resetTranslationState()
            seedMissingFieldInputs()
            pollAutoDetectIfNeeded()
        }
        .onChange(of: shipment?.syncedAt) { _, _ in
            fitMapToRealCoordinates()
            seedMissingFieldInputs()
        }
        .onChange(of: shipment?.missingRequiredFields) { _, _ in
            seedMissingFieldInputs()
        }
        .onChange(of: settings.languageRaw) { _, _ in
            resetTranslationState()
        }
        .sheet(isPresented: $showAddSheet) {
            AddShipmentSheet { added in
                store.select(added)
            }
        }
        .alert(
            l10n.deleteShipmentTitle,
            isPresented: $showDeleteConfirm,
            presenting: shipment
        ) { current in
            Button(l10n.deleteAction, role: .destructive) {
                store.delete(current)
                selectedTab = .home
            }
            Button(l10n.cancel, role: .cancel) {}
        } message: { current in
            Text(l10n.deleteShipmentMessage(current.displayTitle))
        }
    }

    private var mapModeContent: some View {
        ZStack(alignment: .bottom) {
            Map(position: $cameraPosition) {
                if routeCoordinates.count >= 2 {
                    MapPolyline(coordinates: routeCoordinates)
                        .stroke(
                            Theme.accent,
                            style: StrokeStyle(lineWidth: 4, lineCap: .round, lineJoin: .round)
                        )
                }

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

            VStack(spacing: 12) {
                topHeaderBar
                viewModeSwitcher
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

            collapsibleUpdatesDrawer
                .padding(.horizontal, 10)
                .padding(.bottom, 8)
        }
    }

    private var timelineModeContent: some View {
        VStack(spacing: 12) {
            topHeaderBar
            viewModeSwitcher

            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    if let shipment {
                        floatingShipmentCard(shipment)
                        shipmentMetaCard(shipment)
                        if shipment.needsRequiredFields {
                            missingFieldsBanner(shipment)
                        }
                        timelineUpdatesCard(shipment)
                    } else {
                        emptySelectionCard
                    }
                }
                .padding(.bottom, 28)
            }
        }
        .padding(.horizontal, 16)
        .padding(.top, 10)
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
                            .contentShape(Circle())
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
                            .contentShape(Circle())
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

                if shipment != nil {
                    Button {
                        showDeleteConfirm = true
                    } label: {
                        Image(systemName: "trash")
                            .font(.system(size: 16, weight: .semibold))
                            .foregroundStyle(Theme.textPrimary)
                            .frame(width: 42, height: 42)
                            .contentShape(Circle())
                    }
                    .buttonStyle(.plain)
                    .liquidGlassCircle(interactive: true)
                    .accessibilityLabel(l10n.deleteShipmentAction)
                }

                Button {
                    if let current = shipment {
                        Task {
                            await store.refreshShipment(
                                current,
                                backendURL: settings.normalizedBackendURL,
                                language: settings.language,
                                notificationsEnabled: settings.notificationsEnabled
                            )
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
                    .contentShape(Circle())
                }
                .buttonStyle(.plain)
                .disabled(shipment == nil || store.isLoading)
                .liquidGlassCircle(interactive: true)
            }
        }
    }

    private var viewModeSwitcher: some View {
        GlassGroup(spacing: 8) {
            HStack(spacing: 8) {
                modeChip(.timeline, title: l10n.timelineMode, icon: "list.bullet.rectangle")
                modeChip(.map, title: l10n.mapMode, icon: "map.fill")
            }
        }
    }

    private func modeChip(_ mode: LiveTrackingViewMode, title: String, icon: String) -> some View {
        let selected = viewMode == mode
        return Button {
            withAnimation(.spring(response: 0.36, dampingFraction: 0.86)) {
                settings.liveTrackingViewMode = mode
            }
        } label: {
            HStack(spacing: 6) {
                Image(systemName: icon)
                Text(title)
                    .font(.subheadline.weight(.semibold))
            }
            .foregroundStyle(selected ? .white : Theme.textPrimary)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 10)
            .background(selected ? Theme.accent : Color.clear, in: Capsule())
            .contentShape(Capsule())
            .liquidGlassCapsule(interactive: true, tint: selected ? Theme.accent : nil)
        }
        .buttonStyle(.plain)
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
                if let courier = s.courierName ?? s.courierCode, !courier.isEmpty {
                    Text(courier)
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(Theme.accent)
                        .lineLimit(1)
                        .transition(.opacity)
                }
            }

            Spacer()

            if s.needsRequiredFields {
                Text(l10n.capNeededBadge)
                    .font(.caption2.weight(.bold))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(Theme.accent, in: Capsule())
            }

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

    private func shipmentMetaCard(_ s: Shipment) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            metaRow(l10n.courierInfoLabel, s.courierName ?? "—")
            metaRow(l10n.statusLabel(s.statusCategory), l10n.statusShort(s.statusCategory))
            if let loc = s.latestLocation, !loc.isEmpty {
                metaRow(l10n.latestLabel, loc)
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .liquidGlassCard(cornerRadius: 22)
    }

    private func metaRow(_ label: String, _ value: String) -> some View {
        HStack {
            Text(label)
                .font(.caption.weight(.semibold))
                .foregroundStyle(Theme.textSecondary)
            Spacer()
            Text(value)
                .font(.subheadline.weight(.medium))
                .foregroundStyle(Theme.textPrimary)
                .multilineTextAlignment(.trailing)
        }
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
            VStack(spacing: 10) {
                Capsule()
                    .fill(Color.white.opacity(0.32))
                    .frame(width: 42, height: 5)
                    .padding(.top, 10)
                    .frame(maxWidth: .infinity, minHeight: 28)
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

                updatesHeader
                    .padding(.horizontal, 18)
                    .padding(.bottom, isDrawerExpanded ? 8 : 14)
            }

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

    private var updatesHeader: some View {
        HStack(spacing: 8) {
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

            Spacer(minLength: 4)

            translateButton
            LanguageTogglePill()
        }
    }

    private var translateButton: some View {
        Button {
            Task { await toggleTranslation() }
        } label: {
            HStack(spacing: 5) {
                if isTranslating {
                    ProgressView()
                        .tint(Theme.accent)
                        .scaleEffect(0.75)
                } else {
                    Image(systemName: showTranslated ? "globe" : "translate")
                        .font(.caption.weight(.bold))
                }
                Text(showTranslated ? l10n.originalAction : l10n.translateAction)
                    .font(.caption.weight(.bold))
            }
            .foregroundStyle(Theme.textPrimary)
            .padding(.horizontal, 10)
            .padding(.vertical, 8)
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .liquidGlassCapsule(interactive: true)
        .disabled(shipment?.events.isEmpty != false || isTranslating)
        .accessibilityLabel(showTranslated ? l10n.originalAction : l10n.translateAction)
    }

    @ViewBuilder
    private var drawerExpandedContent: some View {
        if let s = shipment {
            VStack(alignment: .leading, spacing: 12) {
                if s.needsRequiredFields {
                    missingFieldsBanner(s)
                        .padding(.horizontal, 14)
                        .padding(.top, 12)
                }

                if let translateError {
                    Text(translateError)
                        .font(.caption)
                        .foregroundStyle(Theme.danger)
                        .padding(.horizontal, 18)
                }

                if s.events.isEmpty {
                    emptyEventsPlaceholder
                } else {
                    ScrollView {
                        timelineList(s)
                    }
                    .frame(maxHeight: 270)
                }
            }
        } else {
            emptySelectionCard
        }
    }

    private func timelineUpdatesCard(_ s: Shipment) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 8) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(l10n.courierUpdates)
                        .font(.headline.weight(.bold))
                        .foregroundStyle(Theme.textPrimary)
                    Text(s.courierName ?? l10n.statusLabel(s.statusCategory))
                        .font(.caption)
                        .foregroundStyle(Theme.textSecondary)
                }
                Spacer()
                translateButton
                LanguageTogglePill()
            }

            if let translateError {
                Text(translateError)
                    .font(.caption)
                    .foregroundStyle(Theme.danger)
            }

            if s.events.isEmpty {
                emptyEventsPlaceholder
            } else {
                timelineList(s)
            }
        }
        .padding(16)
        .liquidGlassCard(cornerRadius: 24)
    }

    private var emptyEventsPlaceholder: some View {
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
    }

    private var emptySelectionCard: some View {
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
        .frame(maxWidth: .infinity)
        .liquidGlassCard(cornerRadius: 22)
    }

    private func timelineList(_ s: Shipment) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            ForEach(Array(s.events.enumerated()), id: \.element.id) { index, event in
                timelineRow(
                    event: event,
                    isLatest: index == 0,
                    isLast: index == s.events.count - 1
                )
            }
        }
        .padding(.horizontal, 4)
        .padding(.vertical, 6)
    }

    private func missingFieldsBanner(_ s: Shipment) -> some View {
        let missing = s.missingRequiredFields ?? []
        let needsPostCode = missing.contains(CourierRequiredFields.destinationPostCode)
        let needsCountry = missing.contains(CourierRequiredFields.destinationCountryCode)
        let courier = s.courierName ?? s.courierCode ?? l10n.courierInfoLabel

        return VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .top, spacing: 8) {
                Image(systemName: "exclamationmark.circle.fill")
                    .foregroundStyle(Theme.accent)
                Text(l10n.missingFieldsBanner(courier: courier, needsPostCode: needsPostCode, needsCountry: needsCountry))
                    .font(.caption.weight(.medium))
                    .foregroundStyle(Theme.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
            }

            if needsPostCode {
                TextField(l10n.destinationPostCodePlaceholder, text: $missingPostCode)
                    .textInputAutocapitalization(.characters)
                    .autocorrectionDisabled()
                    .padding(.horizontal, 12)
                    .padding(.vertical, 10)
                    .liquidGlassCard(cornerRadius: 14, interactive: true)
            }

            if needsCountry {
                Picker(l10n.destinationCountryLabel, selection: $missingCountryCode) {
                    ForEach(CourierRequiredFields.commonCountryCodes, id: \.self) { code in
                        Text(code).tag(code)
                    }
                }
                .pickerStyle(.menu)
                .tint(Theme.accent)
                .padding(.horizontal, 12)
                .padding(.vertical, 8)
                .frame(maxWidth: .infinity, alignment: .leading)
                .contentShape(Rectangle())
                .liquidGlassCard(cornerRadius: 14, interactive: true)
            }

            if let missingFieldsError {
                Text(missingFieldsError)
                    .font(.caption2)
                    .foregroundStyle(Theme.danger)
            }

            Button {
                Task { await submitMissingFields(for: s, needsPostCode: needsPostCode, needsCountry: needsCountry) }
            } label: {
                HStack {
                    Spacer()
                    if isUpdatingMissingFields {
                        ProgressView().tint(.white)
                        Text(l10n.updatingAction)
                    } else {
                        Text(l10n.updateAction)
                    }
                    Spacer()
                }
                .font(.subheadline.weight(.bold))
                .foregroundStyle(.white)
                .padding(.vertical, 11)
                .background(Theme.accent, in: Capsule())
                .contentShape(Capsule())
            }
            .buttonStyle(.plain)
            .disabled(isUpdatingMissingFields)
        }
        .padding(14)
        .liquidGlassCard(cornerRadius: 20, tint: Theme.accent.opacity(0.18))
        .overlay(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .stroke(Theme.accent.opacity(0.55), lineWidth: 1)
                .allowsHitTesting(false)
        )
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
                    Text(displayedEventText(event))
                        .font(.subheadline.weight(isLatest ? .semibold : .medium))
                        .foregroundStyle(isLatest ? Theme.textPrimary : Theme.textPrimary.opacity(0.85))
                        .fixedSize(horizontal: false, vertical: true)
                        .contentTransition(.opacity)
                        .animation(.spring(response: 0.34, dampingFraction: 0.88), value: showTranslated)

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

    private func displayedEventText(_ event: TrackingEvent) -> String {
        let original = event.statusDescription ?? event.statusMilestone ?? "—"
        if showTranslated, let translated = translatedByEventId[event.id], !translated.isEmpty {
            return translated
        }
        return original
    }

    private func resetTranslationState() {
        translatedByEventId = [:]
        showTranslated = false
        translateError = nil
        isTranslating = false
    }

    private func seedMissingFieldInputs() {
        missingPostCode = shipment?.destinationPostCode ?? ""
        missingCountryCode = shipment?.destinationCountryCode ?? "IT"
        missingFieldsError = nil
    }

    private func pollAutoDetectIfNeeded() {
        guard let shipment else { return }
        Task {
            await store.pollAutoDetectIfNeeded(
                for: shipment.id,
                backendURL: settings.normalizedBackendURL
            )
        }
    }

    private func toggleTranslation() async {
        if showTranslated {
            showTranslated = false
            return
        }
        if !translatedByEventId.isEmpty {
            showTranslated = true
            return
        }
        guard let shipment, !shipment.events.isEmpty else { return }

        isTranslating = true
        translateError = nil
        defer { isTranslating = false }

        let texts = shipment.events.map { $0.statusDescription ?? $0.statusMilestone ?? "" }
        do {
            let client = APIClient(baseURL: settings.normalizedBackendURL)
            let translations = try await client.translateTexts(texts, targetLang: settings.language.rawValue)
            var mapped: [String: String] = [:]
            for (index, event) in shipment.events.enumerated() where index < translations.count {
                mapped[event.id] = translations[index]
            }
            translatedByEventId = mapped
            showTranslated = true
        } catch {
            translateError = error.localizedDescription
        }
    }

    private func submitMissingFields(for shipment: Shipment, needsPostCode: Bool, needsCountry: Bool) async {
        if needsPostCode && missingPostCode.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            missingFieldsError = l10n.missingPostCodeError
            return
        }
        if needsCountry && missingCountryCode.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            missingFieldsError = l10n.missingCountryError
            return
        }

        isUpdatingMissingFields = true
        missingFieldsError = nil
        defer { isUpdatingMissingFields = false }

        do {
            try await store.updateMissingFields(
                for: shipment.id,
                postCode: needsPostCode ? missingPostCode : nil,
                countryCode: needsCountry ? missingCountryCode : nil,
                backendURL: settings.normalizedBackendURL
            )
        } catch {
            missingFieldsError = error.localizedDescription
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
