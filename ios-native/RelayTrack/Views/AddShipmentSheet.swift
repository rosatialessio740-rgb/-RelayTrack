import SwiftUI

private struct CourierQuickPick: Identifiable, Hashable {
    let id: String
    let title: String
    let code: String?
}

struct AddShipmentSheet: View {
    @EnvironmentObject private var settings: AppSettings
    @EnvironmentObject private var store: ShipmentStore
    @Environment(\.dismiss) private var dismiss

    let onAdded: (Shipment) -> Void

    @State private var trackingNumber = ""
    @State private var nickname = ""
    @State private var selectedCourierCode: String?
    @State private var courierQuery = ""
    @State private var destinationPostCode = ""
    @State private var destinationCountryCode = "IT"
    @State private var errorMessage: String?
    @State private var isSubmitting = false
    @FocusState private var focusedField: Field?

    private enum Field: Hashable {
        case tracking, nickname, courierSearch, postCode
    }

    private var l10n: L10n { L10n(lang: settings.language) }

    private var courierPicks: [CourierQuickPick] {
        [
            CourierQuickPick(id: "auto", title: l10n.courierAutoDetect, code: nil),
            CourierQuickPick(id: "mondialrelay", title: "Mondial Relay", code: "mondialrelay"),
            CourierQuickPick(id: "it-post", title: "Poste Italiane", code: "it-post"),
            CourierQuickPick(id: "brt-it", title: "BRT", code: "brt-it"),
            CourierQuickPick(id: "gls", title: "GLS", code: "gls"),
            CourierQuickPick(id: "dhl", title: "DHL", code: "dhl"),
            CourierQuickPick(id: "ups", title: "UPS", code: "ups"),
            CourierQuickPick(id: "fedex", title: "FedEx", code: "fedex"),
            CourierQuickPick(id: "amazon", title: "Amazon", code: "amazon"),
        ]
    }

    private var effectiveCourierCode: String? {
        selectedCourierCode
    }

    private var requiredFields: [String] {
        store.requiredFields(for: effectiveCourierCode)
    }

    private var needsPostCode: Bool {
        requiredFields.contains(CourierRequiredFields.destinationPostCode)
    }

    private var needsCountry: Bool {
        requiredFields.contains(CourierRequiredFields.destinationCountryCode)
    }

    private var selectedCourierTitle: String {
        if let code = effectiveCourierCode {
            if let pick = courierPicks.first(where: { $0.code == code }) {
                return pick.title
            }
            return store.courierDisplayName(for: code) ?? code
        }
        return l10n.courierAutoDetect
    }

    private var filteredCouriers: [CourierInfo] {
        let q = courierQuery.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !q.isEmpty else { return store.couriers }
        return store.couriers.filter {
            $0.courierName.localizedCaseInsensitiveContains(q)
                || $0.courierCode.localizedCaseInsensitiveContains(q)
        }
    }

    var body: some View {
        NavigationStack {
            ZStack {
                Theme.background.ignoresSafeArea()

                ScrollView {
                    VStack(alignment: .leading, spacing: 18) {
                        fieldCard(label: l10n.trackingCodeLabel, icon: "barcode") {
                            TextField(l10n.trackingCodePlaceholder, text: $trackingNumber)
                                .font(.system(.body, design: .monospaced))
                                .textInputAutocapitalization(.characters)
                                .autocorrectionDisabled()
                                .foregroundStyle(Theme.textPrimary)
                                .focused($focusedField, equals: .tracking)
                                .submitLabel(.next)
                        }

                        fieldCard(label: l10n.nicknameLabel, icon: "tag") {
                            TextField(l10n.nicknamePlaceholder, text: $nickname)
                                .foregroundStyle(Theme.textPrimary)
                                .focused($focusedField, equals: .nickname)
                        }

                        courierSection

                        if needsPostCode || needsCountry {
                            VStack(alignment: .leading, spacing: 12) {
                                Text(l10n.requiredByCourier(selectedCourierTitle))
                                    .font(.caption)
                                    .foregroundStyle(Theme.accent)
                                    .fixedSize(horizontal: false, vertical: true)

                                if needsPostCode {
                                    fieldCard(label: l10n.destinationPostCodeLabel, icon: "mailbox") {
                                        TextField(l10n.destinationPostCodePlaceholder, text: $destinationPostCode)
                                            .textInputAutocapitalization(.characters)
                                            .autocorrectionDisabled()
                                            .foregroundStyle(Theme.textPrimary)
                                            .focused($focusedField, equals: .postCode)
                                    }
                                }

                                if needsCountry {
                                    VStack(alignment: .leading, spacing: 8) {
                                        Text(l10n.destinationCountryLabel)
                                            .font(.caption.weight(.semibold))
                                            .foregroundStyle(Theme.textSecondary)
                                        Picker(l10n.destinationCountryLabel, selection: $destinationCountryCode) {
                                            ForEach(CourierRequiredFields.commonCountryCodes, id: \.self) { code in
                                                Text(code).tag(code)
                                            }
                                        }
                                        .pickerStyle(.menu)
                                        .tint(Theme.accent)
                                        .padding(.horizontal, 14)
                                        .padding(.vertical, 10)
                                        .frame(maxWidth: .infinity, alignment: .leading)
                                        .contentShape(Rectangle())
                                        .liquidGlassCard(cornerRadius: 18, interactive: true)
                                    }
                                }
                            }
                            .transition(.opacity.combined(with: .move(edge: .top)))
                        }

                        if let errorMessage {
                            HStack(spacing: 10) {
                                Image(systemName: "exclamationmark.triangle.fill")
                                    .foregroundStyle(Theme.danger)
                                Text(errorMessage)
                                    .font(.caption)
                                    .foregroundStyle(Theme.danger)
                            }
                            .padding(12)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .liquidGlassCard(cornerRadius: 16)
                        }
                    }
                    .padding(.horizontal, 20)
                    .padding(.top, 12)
                    .padding(.bottom, 20)
                    .animation(.spring(response: 0.38, dampingFraction: 0.86), value: requiredFields)
                    .animation(.spring(response: 0.38, dampingFraction: 0.86), value: effectiveCourierCode)
                    .animation(.spring(response: 0.38, dampingFraction: 0.86), value: store.couriers.count)
                }
                .scrollDismissesKeyboard(.interactively)
            }
            .safeAreaInset(edge: .bottom, spacing: 0) {
                trackButton
                    .padding(.horizontal, 20)
                    .padding(.top, 10)
                    .padding(.bottom, 12)
                    .background(Theme.background.opacity(0.96))
            }
            .navigationTitle(l10n.addShipment)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(l10n.cancel) { dismiss() }
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(Theme.textPrimary)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 7)
                        .contentShape(Capsule())
                        .liquidGlassCapsule(interactive: true)
                }
            }
        }
        .presentationDetents([.large])
        .presentationDragIndicator(.visible)
        .task {
            await store.loadCouriers(backendURL: settings.normalizedBackendURL)
        }
    }

    private var courierSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text(l10n.courierCodeLabel)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(Theme.textSecondary)
                Spacer()
                Text(l10n.couriersCount(store.couriers.count))
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(Theme.accent)
            }

            GlassGroup(spacing: 8) {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ForEach(courierPicks) { pick in
                            courierChip(pick)
                        }
                    }
                    .padding(.vertical, 2)
                }
            }

            Text("\(l10n.selectedCourierLabel): \(selectedCourierTitle)")
                .font(.caption.weight(.semibold))
                .foregroundStyle(Theme.accent)

            fieldCard(label: l10n.allCouriersTitle, icon: "magnifyingglass") {
                TextField(l10n.searchCouriersPlaceholder, text: $courierQuery)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .foregroundStyle(Theme.textPrimary)
                    .focused($focusedField, equals: .courierSearch)
            }

            if store.couriersLoading {
                HStack(spacing: 8) {
                    ProgressView()
                        .tint(Theme.accent)
                    Text(l10n.couriersLoading)
                        .font(.caption)
                        .foregroundStyle(Theme.textSecondary)
                }
            }

            if let error = store.couriersError, !store.couriersAreLive {
                HStack(alignment: .top, spacing: 8) {
                    Text(error)
                        .font(.caption)
                        .foregroundStyle(Theme.danger)
                    Spacer()
                    Button(l10n.retryAction) {
                        Task { await store.loadCouriers(backendURL: settings.normalizedBackendURL) }
                    }
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(Theme.accent)
                }
            }

            if filteredCouriers.isEmpty {
                Text(l10n.noCouriersMatch)
                    .font(.subheadline)
                    .foregroundStyle(Theme.textSecondary)
                    .padding(.vertical, 8)
            } else {
                LazyVStack(spacing: 8) {
                    ForEach(filteredCouriers) { courier in
                        courierRow(courier)
                    }
                }
            }
        }
    }

    private var trackButton: some View {
        Button {
            Task { await submit() }
        } label: {
            HStack(spacing: 8) {
                Spacer()
                if isSubmitting {
                    ProgressView()
                        .tint(.white)
                    Text(l10n.trackingInProgress)
                        .font(.headline)
                } else {
                    Image(systemName: "shippingbox.fill")
                    Text(l10n.trackNow)
                        .font(.headline)
                }
                Spacer()
            }
            .foregroundStyle(.white)
            .padding(.vertical, 16)
            .background(Theme.accent, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
            .contentShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
        }
        .buttonStyle(.plain)
        .disabled(isSubmitting || trackingNumber.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
        .opacity(trackingNumber.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? 0.55 : 1)
    }

    private func fieldCard<Content: View>(
        label: String,
        icon: String,
        @ViewBuilder content: () -> Content
    ) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(label)
                .font(.caption.weight(.semibold))
                .foregroundStyle(Theme.textSecondary)
            HStack(spacing: 10) {
                Image(systemName: icon)
                    .foregroundStyle(Theme.accent)
                content()
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 14)
            .liquidGlassCard(cornerRadius: 18, interactive: true)
        }
    }

    private func courierChip(_ pick: CourierQuickPick) -> some View {
        let selected = selectedCourierCode == pick.code
        return Button {
            withAnimation(.spring(response: 0.38, dampingFraction: 0.86)) {
                selectedCourierCode = pick.code
            }
        } label: {
            Text(pick.title)
                .font(.caption.weight(.semibold))
                .foregroundStyle(selected ? .white : Theme.textPrimary)
                .padding(.horizontal, 14)
                .padding(.vertical, 9)
                .background(selected ? Theme.accent : Color.clear, in: Capsule())
                .contentShape(Capsule())
                .liquidGlassCapsule(interactive: true, tint: selected ? Theme.accent : nil)
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(selected ? .isSelected : [])
        .accessibilityLabel(pick.title)
    }

    private func courierRow(_ courier: CourierInfo) -> some View {
        let selected = selectedCourierCode?.caseInsensitiveCompare(courier.courierCode) == .orderedSame
        return Button {
            withAnimation(.spring(response: 0.38, dampingFraction: 0.86)) {
                selectedCourierCode = courier.courierCode
                focusedField = nil
            }
        } label: {
            HStack {
                VStack(alignment: .leading, spacing: 3) {
                    Text(courier.courierName)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(Theme.textPrimary)
                    Text(courier.courierCode)
                        .font(.caption.monospaced())
                        .foregroundStyle(Theme.textSecondary)
                }
                Spacer()
                if selected {
                    Image(systemName: "checkmark")
                        .foregroundStyle(Theme.accent)
                }
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 12)
            .contentShape(Rectangle())
            .liquidGlassCard(cornerRadius: 16, interactive: true, tint: selected ? Theme.accent : nil)
        }
        .buttonStyle(.plain)
    }

    private func submit() async {
        focusedField = nil
        let cleaned = trackingNumber.trimmingCharacters(in: .whitespacesAndNewlines).replacingOccurrences(of: " ", with: "")
        guard cleaned.count >= 4 else {
            errorMessage = l10n.invalidCodeError
            return
        }
        if needsPostCode && destinationPostCode.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            errorMessage = l10n.missingPostCodeError
            return
        }
        if needsCountry && destinationCountryCode.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            errorMessage = l10n.missingCountryError
            return
        }

        isSubmitting = true
        errorMessage = nil
        defer { isSubmitting = false }

        do {
            let shipment = try await store.addShipment(
                trackingNumber: cleaned,
                nickname: nickname,
                courierCode: effectiveCourierCode,
                destinationPostCode: needsPostCode ? destinationPostCode : nil,
                destinationCountryCode: needsCountry ? destinationCountryCode : nil,
                backendURL: settings.normalizedBackendURL
            )
            onAdded(shipment)
            dismiss()
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}
