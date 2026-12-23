import Foundation
import SwiftUI

@MainActor
final class ShipmentStore: ObservableObject {
    @Published var shipments: [Shipment] = []
    @Published var selectedShipmentId: UUID?
    @Published var isLoading: Bool = false
    @Published var lastError: String?

    private let fileURL: URL

    init() {
        let docs = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first
            ?? URL(fileURLWithPath: NSTemporaryDirectory())
        self.fileURL = docs.appendingPathComponent("relaytrack-shipments.json")
        loadFromDisk()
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

    func addShipment(
        trackingNumber: String,
        nickname: String,
        courierCode: String?,
        backendURL: String
    ) async throws -> Shipment {
        let cleaned = trackingNumber
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .replacingOccurrences(of: " ", with: "")
        let client = APIClient(baseURL: backendURL)
        isLoading = true
        lastError = nil
        defer { isLoading = false }

        do {
            let response = try await client.track(trackingNumber: cleaned, courierCode: courierCode)
            if let existingIndex = shipments.firstIndex(where: {
                $0.trackingNumber.caseInsensitiveCompare(cleaned) == .orderedSame
            }) {
                var updated = shipments[existingIndex]
                if !nickname.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                    updated.nickname = nickname.trimmingCharacters(in: .whitespacesAndNewlines)
                }
                updated.apply(response)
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
                    courierCode: response.courierCode,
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
                    createdAt: Date()
                )
                newShipment.apply(response)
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
                response = try await client.track(trackingNumber: shipment.trackingNumber, courierCode: shipment.courierCode)
            }
            if let idx = shipments.firstIndex(where: { $0.id == shipment.id }) {
                shipments[idx].apply(response)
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
}
