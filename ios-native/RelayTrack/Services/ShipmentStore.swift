import Foundation
import SwiftUI

@MainActor
final class ShipmentStore: ObservableObject {
    @Published var shipments: [Shipment] = []
    @Published var selectedShipmentId: UUID?
    @Published var isLoading: Bool = false
    @Published var lastError: String?
    @Published var courierRequiredFields: [String: [String]] = CourierRequiredFields.fallback
    @Published var courierNames: [String: String] = [:]

    private let fileURL: URL

    init() {
        let docs = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first
            ?? URL(fileURLWithPath: NSTemporaryDirectory())
        self.fileURL = docs.appendingPathComponent("relaytrack-shipments.json")
        loadFromDisk()
        recomputeMissingFieldsForAll()
    }

    var selectedShipment: Shipment? {
        if let id = selectedShipmentId, let match = shipments.first(where: { $0.id == id }) {
            return match
        }
        return shipments.first
    }

    var activeShipments: [Shipment] {
        shipments.filter { $0.statusCategory != .delivered }
    }

    var notifications: [NotificationEntry] {
        var list: [NotificationEntry] = []
        for s in shipments {
            for event in s.events.prefix(3) {
                list.append(
                    NotificationEntry(
                        id: "\(s.id.uuidString)-\(event.id)",
                        shipmentTitle: s.displayTitle,
                        trackingNumber: s.trackingNumber,
                        message: event.statusDescription ?? event.statusMilestone ?? "Aggiornamento",
                        location: event.location,
                        date: event.parsedDate
                    )
                )
            }
        }
        return list.sorted { ($0.date ?? .distantPast) > ($1.date ?? .distantPast) }
    }

    func select(_ shipment: Shipment) {
        selectedShipmentId = shipment.id
    }

    func requiredFields(for courierCode: String?) -> [String] {
        guard let courierCode, !courierCode.isEmpty else { return [] }
        if let live = courierRequiredFields[courierCode] {
            return live
        }
        return CourierRequiredFields.fallback[courierCode] ?? []
    }

    func courierDisplayName(for courierCode: String?) -> String? {
        guard let courierCode, !courierCode.isEmpty else { return nil }
        return courierNames[courierCode] ?? courierCode
    }

    func loadCouriers(backendURL: String) async {
        let client = APIClient(baseURL: backendURL)
        do {
            let couriers = try await client.fetchCouriers()
            var fields = CourierRequiredFields.fallback
            var names: [String: String] = [:]
            for courier in couriers {
                names[courier.courierCode] = courier.courierName
                if let required = courier.requiredFields {
                    fields[courier.courierCode] = required
                }
            }
            courierRequiredFields = fields
            courierNames = names
            recomputeMissingFieldsForAll()
            saveToDisk()
        } catch {
            // Keep the built-in fallback map if the live courier list is unavailable.
        }
    }

    func addShipment(
        trackingNumber: String,
        nickname: String,
        courierCode: String?,
        destinationPostCode: String? = nil,
        destinationCountryCode: String? = nil,
        backendURL: String
    ) async throws -> Shipment {
        let cleaned = trackingNumber
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .replacingOccurrences(of: " ", with: "")
        let cleanedPostCode = destinationPostCode?.trimmingCharacters(in: .whitespacesAndNewlines)
        let cleanedCountry = destinationCountryCode?.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        let client = APIClient(baseURL: backendURL)
        isLoading = true
        lastError = nil
        defer { isLoading = false }

        do {
            let response = try await client.trackShipment(
                trackingNumber: cleaned,
                courierCode: courierCode,
                destinationPostCode: cleanedPostCode,
                destinationCountryCode: cleanedCountry
            )
            if let existingIndex = shipments.firstIndex(where: {
                $0.trackingNumber.caseInsensitiveCompare(cleaned) == .orderedSame
            }) {
                var updated = shipments[existingIndex]
                if !nickname.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                    updated.nickname = nickname.trimmingCharacters(in: .whitespacesAndNewlines)
                }
                if let cleanedPostCode, !cleanedPostCode.isEmpty {
                    updated.destinationPostCode = cleanedPostCode
                }
                if let cleanedCountry, !cleanedCountry.isEmpty {
                    updated.destinationCountryCode = cleanedCountry
                }
                updated.apply(response)
                applyClientRequiredFieldFallback(&updated)
                shipments[existingIndex] = updated
                selectedShipmentId = updated.id
                saveToDisk()
                return updated
            } else {
                var newShipment = Shipment(
                    id: UUID(),
                    trackingNumber: response.trackingNumber ?? cleaned,
                    trackerId: response.trackerId,
                    nickname: nickname.trimmingCharacters(in: .whitespacesAndNewlines),
                    courierCode: response.courierCode ?? courierCode,
                    courierName: response.courierName,
                    statusMilestone: response.statusMilestone,
                    statusCategory: StatusCategory(rawValue: response.statusCategory ?? "") ?? .pending,
                    originLocation: response.originLocation,
                    destinationLocation: response.destinationLocation,
                    latestLocation: response.latestLocation,
                    lastEventAt: response.lastEventAt,
                    estimatedDeliveryDate: response.estimatedDeliveryDate,
                    events: response.events,
                    syncedAt: response.syncedAt,
                    createdAt: Date(),
                    destinationPostCode: cleanedPostCode?.isEmpty == false ? cleanedPostCode : nil,
                    destinationCountryCode: cleanedCountry?.isEmpty == false ? cleanedCountry : nil
                )
                newShipment.apply(response)
                applyClientRequiredFieldFallback(&newShipment)
                shipments.insert(newShipment, at: 0)
                selectedShipmentId = newShipment.id
                saveToDisk()
                return newShipment
            }
        } catch {
            lastError = error.localizedDescription
            throw error
        }
    }

    func refreshShipment(_ shipment: Shipment, backendURL: String) async {
        let client = APIClient(baseURL: backendURL)
        isLoading = true
        lastError = nil
        defer { isLoading = false }

        do {
            let response: NormalizedTrackingResponse
            if let trackerId = shipment.trackerId, !trackerId.isEmpty {
                response = try await client.refresh(trackerId: trackerId)
            } else {
                response = try await client.trackShipment(
                    trackingNumber: shipment.trackingNumber,
                    courierCode: shipment.courierCode,
                    destinationPostCode: shipment.destinationPostCode,
                    destinationCountryCode: shipment.destinationCountryCode
                )
            }
            if let idx = shipments.firstIndex(where: { $0.id == shipment.id }) {
                shipments[idx].apply(response)
                applyClientRequiredFieldFallback(&shipments[idx])
                saveToDisk()
            }
        } catch {
            lastError = error.localizedDescription
        }
    }

    func refreshAll(backendURL: String) async {
        guard !shipments.isEmpty else { return }
        let snapshot = shipments
        for shipment in snapshot {
            await refreshShipment(shipment, backendURL: backendURL)
        }
    }

    func updateMissingFields(
        for shipmentId: UUID,
        postCode: String?,
        countryCode: String?,
        backendURL: String
    ) async throws {
        guard let idx = shipments.firstIndex(where: { $0.id == shipmentId }) else { return }
        guard let trackerId = shipments[idx].trackerId, !trackerId.isEmpty else {
            throw APIError.server(status: 400, code: "missing_tracker_id", message: "Tracker ID mancante")
        }

        let cleanedPostCode = postCode?.trimmingCharacters(in: .whitespacesAndNewlines)
        let cleanedCountry = countryCode?.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        let client = APIClient(baseURL: backendURL)
        isLoading = true
        lastError = nil
        defer { isLoading = false }

        do {
            let response = try await client.updateTrackerDetails(
                trackerId: trackerId,
                destinationPostCode: cleanedPostCode,
                destinationCountryCode: cleanedCountry
            )
            if let cleanedPostCode, !cleanedPostCode.isEmpty {
                shipments[idx].destinationPostCode = cleanedPostCode
            }
            if let cleanedCountry, !cleanedCountry.isEmpty {
                shipments[idx].destinationCountryCode = cleanedCountry
            }
            shipments[idx].apply(response)
            applyClientRequiredFieldFallback(&shipments[idx])
            saveToDisk()
        } catch {
            lastError = error.localizedDescription
            throw error
        }
    }

    func delete(_ shipment: Shipment) {
        shipments.removeAll { $0.id == shipment.id }
        if selectedShipmentId == shipment.id {
            selectedShipmentId = shipments.first?.id
        }
        saveToDisk()
    }

    func clearAll() {
        shipments.removeAll()
        selectedShipmentId = nil
        saveToDisk()
    }

    private func loadFromDisk() {
        guard FileManager.default.fileExists(atPath: fileURL.path) else { return }
        do {
            let data = try Data(contentsOf: fileURL)
            let decoder = JSONDecoder()
            decoder.dateDecodingStrategy = .iso8601
            shipments = try decoder.decode([Shipment].self, from: data)
            selectedShipmentId = shipments.first?.id
        } catch {
            shipments = []
        }
    }

    private func saveToDisk() {
        do {
            let encoder = JSONEncoder()
            encoder.dateEncodingStrategy = .iso8601
            encoder.outputFormatting = [.prettyPrinted]
            let data = try encoder.encode(shipments)
            try data.write(to: fileURL, options: [.atomic])
        } catch {
            lastError = error.localizedDescription
        }
    }

    private func recomputeMissingFieldsForAll() {
        for idx in shipments.indices {
            applyClientRequiredFieldFallback(&shipments[idx])
        }
    }

    private func applyClientRequiredFieldFallback(_ shipment: inout Shipment) {
        if let backendMissing = shipment.missingRequiredFields, !backendMissing.isEmpty {
            shipment.missingRequiredFields = backendMissing.filter { field in
                isFieldStillMissing(field, shipment: shipment)
            }
            if shipment.missingRequiredFields?.isEmpty == true {
                shipment.missingRequiredFields = []
            }
            return
        }

        let required = shipment.detectedCourierRequiredFields
            ?? requiredFields(for: shipment.courierCode)
        shipment.detectedCourierRequiredFields = required
        shipment.missingRequiredFields = required.filter { field in
            isFieldStillMissing(field, shipment: shipment)
        }
    }

    private func isFieldStillMissing(_ field: String, shipment: Shipment) -> Bool {
        switch field {
        case CourierRequiredFields.destinationPostCode:
            return (shipment.destinationPostCode ?? "").trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        case CourierRequiredFields.destinationCountryCode:
            return (shipment.destinationCountryCode ?? "").trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        default:
            return false
        }
    }
}
