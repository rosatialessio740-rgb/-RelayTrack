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
    @State private var errorMessage: String?
    @State private var isSubmitting = false

    private var l10n: L10n { L10n(lang: settings.language) }

    private var courierPicks: [CourierQuickPick] {
        [
            CourierQuickPick(id: "auto", title: l10n.courierAutoDetect, code: nil),
            CourierQuickPick(id: "mondialrelay", title: "Mondial Relay", code: "mondialrelay"),
            CourierQuickPick(id: "it-post", title: "Poste Italiane", code: "it-post"),
            CourierQuickPick(id: "dhl", title: "DHL", code: "dhl"),
            CourierQuickPick(id: "ups", title: "UPS", code: "ups"),
            CourierQuickPick(id: "fedex", title: "FedEx", code: "fedex"),
            CourierQuickPick(id: "gls", title: "GLS", code: "gls"),
            CourierQuickPick(id: "brt-it", title: "BRT", code: "brt-it"),
            CourierQuickPick(id: "amazon", title: "Amazon", code: "amazon"),
        ]
    }

    var body: some View {
        NavigationStack {
            ZStack {
                Theme.background.ignoresSafeArea()

                ScrollView {
                    VStack(alignment: .leading, spacing: 18) {
                        fieldCard(
                            label: l10n.trackingCodeLabel,
                            icon: "barcode"
                        ) {
                            TextField(l10n.trackingCodePlaceholder, text: $trackingNumber)
                                .font(.system(.body, design: .monospaced))
                                .textInputAutocapitalization(.characters)
                                .autocorrectionDisabled()
                                .foregroundStyle(Theme.textPrimary)
                        }

                        fieldCard(
                            label: l10n.nicknameLabel,
                            icon: "tag"
                        ) {
                            TextField(l10n.nicknamePlaceholder, text: $nickname)
                                .foregroundStyle(Theme.textPrimary)
                        }

                        VStack(alignment: .leading, spacing: 10) {
                            Text(l10n.courierCodeLabel)
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(Theme.textSecondary)

                            ScrollView(.horizontal, showsIndicators: false) {
                                GlassGroup(spacing: 8) {
                                    HStack(spacing: 8) {
                                        ForEach(courierPicks) { pick in
                                            courierChip(pick)
                                        }
                                    }
                                }
                            }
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
                        }
                        .buttonStyle(.plain)
                        .disabled(isSubmitting || trackingNumber.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                        .opacity(trackingNumber.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? 0.55 : 1)
                    }
                    .padding(.horizontal, 20)
                    .padding(.top, 12)
                    .padding(.bottom, 28)
                }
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
                        .liquidGlassCapsule(interactive: true)
                }
            }
        }
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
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
            withAnimation(.snappy(duration: 0.2)) {
                selectedCourierCode = pick.code
            }
        } label: {
            Text(pick.title)
                .font(.caption.weight(.semibold))
                .foregroundStyle(selected ? .white : Theme.textPrimary)
                .padding(.horizontal, 14)
                .padding(.vertical, 9)
                .background(selected ? Theme.accent : Color.clear, in: Capsule())
                .liquidGlassCapsule(interactive: true, tint: selected ? Theme.accent : nil)
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(selected ? .isSelected : [])
        .accessibilityLabel(pick.title)
    }

    private func submit() async {
        let cleaned = trackingNumber.trimmingCharacters(in: .whitespacesAndNewlines).replacingOccurrences(of: " ", with: "")
        guard cleaned.count >= 4 else {
            errorMessage = l10n.invalidCodeError
            return
        }
        isSubmitting = true
        errorMessage = nil
        defer { isSubmitting = false }

        do {
            let shipment = try await store.addShipment(
                trackingNumber: cleaned,
                nickname: nickname,
                courierCode: selectedCourierCode,
                backendURL: settings.normalizedBackendURL
            )
            onAdded(shipment)
            dismiss()
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}
