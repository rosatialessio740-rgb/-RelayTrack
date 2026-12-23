import SwiftUI

struct AddShipmentSheet: View {
    @EnvironmentObject private var settings: AppSettings
    @EnvironmentObject private var store: ShipmentStore
    @Environment(\.dismiss) private var dismiss

    let onAdded: (Shipment) -> Void

    @State private var trackingNumber = ""
    @State private var nickname = ""
    @State private var courierCode = ""
    @State private var errorMessage: String?
    @State private var isSubmitting = false

    private var l10n: L10n { L10n(lang: settings.language) }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    VStack(alignment: .leading, spacing: 6) {
                        Text(l10n.trackingCodeLabel)
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(Theme.textSecondary)
                        TextField(l10n.trackingCodePlaceholder, text: $trackingNumber)
                            .font(.system(.body, design: .monospaced))
                            .textInputAutocapitalization(.characters)
                            .autocorrectionDisabled()
                    }
                    .padding(.vertical, 4)

                    VStack(alignment: .leading, spacing: 6) {
                        Text(l10n.nicknameLabel)
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(Theme.textSecondary)
                        TextField(l10n.nicknamePlaceholder, text: $nickname)
                    }
                    .padding(.vertical, 4)

                    VStack(alignment: .leading, spacing: 6) {
                        Text(l10n.courierCodeLabel)
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(Theme.textSecondary)
                        TextField(l10n.courierCodePlaceholder, text: $courierCode)
                            .textInputAutocapitalization(.never)
                            .autocorrectionDisabled()
                    }
                    .padding(.vertical, 4)
                }

                if let errorMessage {
                    Section {
                        HStack(spacing: 10) {
                            Image(systemName: "exclamationmark.triangle.fill")
                                .foregroundStyle(Theme.danger)
                            Text(errorMessage)
                                .font(.caption)
                                .foregroundStyle(Theme.danger)
                        }
                    }
                }

                Section {
                    Button {
                        Task { await submit() }
                    } label: {
                        HStack {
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
                        .padding(.vertical, 6)
                    }
                    .glassPrimaryButton()
                    .disabled(isSubmitting || trackingNumber.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                    .listRowBackground(Color.clear)
                }
            }
            .scrollContentBackground(.hidden)
            .background(Theme.background.ignoresSafeArea())
            .navigationTitle(l10n.addShipment)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(l10n.cancel) { dismiss() }
                }
            }
        }
        .presentationDetents([.medium, .large])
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
                courierCode: courierCode.isEmpty ? nil : courierCode,
                backendURL: settings.normalizedBackendURL
            )
            onAdded(shipment)
            dismiss()
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}
