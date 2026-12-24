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
    @Published var notificationFeed: [NotificationEntry] = []
    @Published var pendingOpenShipmentId: UUID?

    private let fileURL: URL
    private let notificationsURL: URL
    private let watchStateURL: URL
    private var watchStates: [String: ShipmentWatchState] = [:]

    init() {
        let docs = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first
            ?? URL(fileURLWithPath: NSTemporaryDirectory())
        self.fileURL = docs.appendingPathComponent("relaytrack-shipments.json")
        self.notificationsURL = docs.appendingPathComponent("relaytrack-notifications.json")
        self.watchStateURL = docs.appendingPathComponent("relaytrack-watch-state.json")
        loadFromDisk()
        loadNotificationsFromDisk()
        loadWatchStatesFromDisk()
        recomputeMissingFieldsForAll()
        seedWatchStatesIfNeeded()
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

    var unreadNotificationCount: Int {
        notificationFeed.filter { !$0.isRead }.count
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
                let previous = shipments[existingIndex]
                updated.apply(response)
                applyClientRequiredFieldFallback(&updated)
                shipments[existingIndex] = updated
                selectedShipmentId = updated.id
                saveToDisk()
                await evaluateShipmentChanges(previous: previous, updated: updated)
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
                seedWatchState(for: newShipment)
                return newShipment
            }
        } catch {
            lastError = error.localizedDescription
            throw error
        }
    }

    func refreshShipment(
        _ shipment: Shipment,
        backendURL: String,
        language: AppLanguage? = nil,
        notificationsEnabled: Bool? = nil
    ) async {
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
                let previous = shipments[idx]
                shipments[idx].apply(response)
                applyClientRequiredFieldFallback(&shipments[idx])
                saveToDisk()
                await evaluateShipmentChanges(
                    previous: previous,
                    updated: shipments[idx],
                    language: language,
                    notificationsEnabled: notificationsEnabled
                )
            }
        } catch {
            lastError = error.localizedDescription
        }
    }

    func refreshAll(
        backendURL: String,
        language: AppLanguage? = nil,
        notificationsEnabled: Bool? = nil
    ) async {
        guard !shipments.isEmpty else { return }
        let snapshot = shipments
        for shipment in snapshot {
            await refreshShipment(
                shipment,
                backendURL: backendURL,
                language: language,
                notificationsEnabled: notificationsEnabled
            )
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
            let previous = shipments[idx]
            shipments[idx].apply(response)
            applyClientRequiredFieldFallback(&shipments[idx])
            saveToDisk()
            await evaluateShipmentChanges(previous: previous, updated: shipments[idx])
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
        notificationFeed.removeAll { $0.shipmentId == shipment.id }
        watchStates.removeValue(forKey: shipment.id.uuidString)
        saveToDisk()
        saveNotificationsToDisk()
        saveWatchStatesToDisk()
    }

    func clearAll() {
        shipments.removeAll()
        selectedShipmentId = nil
        notificationFeed.removeAll()
        watchStates.removeAll()
        saveToDisk()
        saveNotificationsToDisk()
        saveWatchStatesToDisk()
    }

    func markNotificationRead(_ id: UUID) {
        guard let idx = notificationFeed.firstIndex(where: { $0.id == id }) else { return }
        notificationFeed[idx].isRead = true
        saveNotificationsToDisk()
    }

    func markAllNotificationsRead() {
        for idx in notificationFeed.indices {
            notificationFeed[idx].isRead = true
        }
        saveNotificationsToDisk()
    }

    func clearNotifications() {
        notificationFeed.removeAll()
        saveNotificationsToDisk()
    }

    func appendTestNotification(language: AppLanguage) {
        let l10n = L10n(lang: language)
        let entry = NotificationEntry(
            id: UUID(),
            shipmentId: nil,
            trackingNumber: "",
            title: l10n.testNotificationTitle,
            body: l10n.testNotificationBody,
            location: nil,
            createdAt: Date(),
            isRead: false,
            kind: .test
        )
        notificationFeed.insert(entry, at: 0)
        trimNotificationFeed()
        saveNotificationsToDisk()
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

    private func currentLanguage() -> AppLanguage {
        AppLanguage(rawValue: UserDefaults.standard.string(forKey: "relaytrack.language") ?? "it") ?? .it
    }

    private func currentNotificationsEnabled() -> Bool {
        if UserDefaults.standard.object(forKey: "relaytrack.notificationsEnabled") == nil {
            return true
        }
        return UserDefaults.standard.bool(forKey: "relaytrack.notificationsEnabled")
    }

    private func seedWatchStatesIfNeeded() {
        var changed = false
        for shipment in shipments where watchStates[shipment.id.uuidString] == nil {
            watchStates[shipment.id.uuidString] = ShipmentWatchState(shipment: shipment)
            changed = true
        }
        if changed {
            saveWatchStatesToDisk()
        }
    }

    private func seedWatchState(for shipment: Shipment) {
        watchStates[shipment.id.uuidString] = ShipmentWatchState(shipment: shipment)
        saveWatchStatesToDisk()
    }

    private func evaluateShipmentChanges(
        previous: Shipment,
        updated: Shipment,
        language: AppLanguage? = nil,
        notificationsEnabled: Bool? = nil
    ) async {
        let key = updated.id.uuidString
        let previousState = watchStates[key] ?? ShipmentWatchState(shipment: previous)
        let lang = language ?? currentLanguage()
        let enabled = notificationsEnabled ?? currentNotificationsEnabled()
        let l10n = L10n(lang: lang)

        var pending: [NotificationEntry] = []

        if previousState.statusCategory != updated.statusCategory.rawValue
            || (previousState.statusMilestone ?? "") != (updated.statusMilestone ?? "") {
            let delivered = updated.statusCategory == .delivered
            pending.append(
                NotificationEntry(
                    id: UUID(),
                    shipmentId: updated.id,
                    trackingNumber: updated.trackingNumber,
                    title: delivered ? l10n.notificationDeliveredTitle(updated.displayTitle) : l10n.notificationStatusTitle(updated.displayTitle),
                    body: l10n.notificationStatusBody(
                        status: l10n.statusLabel(updated.statusCategory),
                        milestone: updated.statusMilestone
                    ),
                    location: updated.latestLocation,
                    createdAt: Date(),
                    isRead: false,
                    kind: delivered ? .delivered : .statusChanged
                )
            )
        }

        if previousState.latestEventFingerprint != updated.latestEventFingerprint
            || updated.events.count > previousState.eventCount {
            let latest = updated.events.first
            pending.append(
                NotificationEntry(
                    id: UUID(),
                    shipmentId: updated.id,
                    trackingNumber: updated.trackingNumber,
                    title: l10n.notificationEventTitle(updated.displayTitle),
                    body: latest?.statusDescription ?? latest?.statusMilestone ?? l10n.notificationEventFallbackBody,
                    location: latest?.location ?? updated.latestLocation,
                    createdAt: Date(),
                    isRead: false,
                    kind: .newEvent
                )
            )
        }

        if !previousState.needsRequiredFields && updated.needsRequiredFields {
            pending.append(
                NotificationEntry(
                    id: UUID(),
                    shipmentId: updated.id,
                    trackingNumber: updated.trackingNumber,
                    title: l10n.notificationMissingFieldsTitle(updated.displayTitle),
                    body: l10n.notificationMissingFieldsBody,
                    location: updated.latestLocation,
                    createdAt: Date(),
                    isRead: false,
                    kind: .missingRequiredFields
                )
            )
        }

        watchStates[key] = ShipmentWatchState(shipment: updated)
        saveWatchStatesToDisk()

        guard !pending.isEmpty else { return }

        // Keep one notification per meaningful change, newest first. If status and event
        // both changed, keep both so the feed stays honest about what actually arrived.
        for entry in pending.reversed() {
            notificationFeed.insert(entry, at: 0)
        }
        trimNotificationFeed()
        saveNotificationsToDisk()

        for entry in pending {
            await LocalNotificationService.shared.postShipmentUpdate(entry, enabled: enabled)
        }
    }

    private func trimNotificationFeed() {
        if notificationFeed.count > 120 {
            notificationFeed = Array(notificationFeed.prefix(120))
        }
    }

    private func loadNotificationsFromDisk() {
        guard FileManager.default.fileExists(atPath: notificationsURL.path) else { return }
        do {
            let data = try Data(contentsOf: notificationsURL)
            let decoder = JSONDecoder()
            decoder.dateDecodingStrategy = .iso8601
            notificationFeed = try decoder.decode([NotificationEntry].self, from: data)
        } catch {
            notificationFeed = []
        }
    }

    private func saveNotificationsToDisk() {
        do {
            let encoder = JSONEncoder()
            encoder.dateEncodingStrategy = .iso8601
            encoder.outputFormatting = [.prettyPrinted]
            let data = try encoder.encode(notificationFeed)
            try data.write(to: notificationsURL, options: [.atomic])
        } catch {
            lastError = error.localizedDescription
        }
    }

    private func loadWatchStatesFromDisk() {
        guard FileManager.default.fileExists(atPath: watchStateURL.path) else { return }
        do {
            let data = try Data(contentsOf: watchStateURL)
            watchStates = try JSONDecoder().decode([String: ShipmentWatchState].self, from: data)
        } catch {
            watchStates = [:]
        }
    }

    private func saveWatchStatesToDisk() {
        do {
            let data = try JSONEncoder().encode(watchStates)
            try data.write(to: watchStateURL, options: [.atomic])
        } catch {
            lastError = error.localizedDescription
        }
    }
}
