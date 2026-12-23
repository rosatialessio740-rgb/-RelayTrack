import Foundation
import CoreLocation

enum StatusCategory: String, Codable, CaseIterable, Hashable {
    case pending = "pending"
    case onDelivery = "on_delivery"
    case delivered = "delivered"
    case exception = "exception"

    var progressStep: Int {
        switch self {
        case .pending: return 1
        case .onDelivery: return 3
        case .delivered: return 4
        case .exception: return 2
        }
    }
}

enum ShipmentFilter: String, CaseIterable, Identifiable {
    case all
    case pending
    case onDelivery
    case delivered

    var id: String { rawValue }
}

struct TrackingEvent: Codable, Identifiable, Hashable {
    var id: String {
        ship24EventId ?? "\(occurredAt ?? "no-date")-\(statusDescription ?? "event")-\(location ?? "loc")"
    }

    let ship24EventId: String?
    let statusMilestone: String?
    let statusDescription: String?
    let location: String?
    let occurredAt: String?
    let courierCode: String?
    let latitude: Double?
    let longitude: Double?

    enum CodingKeys: String, CodingKey {
        case ship24EventId = "ship24_event_id"
        case statusMilestone = "status_milestone"
        case statusDescription = "status_description"
        case location
        case occurredAt = "occurred_at"
        case courierCode = "courier_code"
        case latitude
        case longitude
    }

    var coordinate: CLLocationCoordinate2D? {
        guard let lat = latitude, let lon = longitude,
              lat.isFinite, lon.isFinite,
              (-90.0...90.0).contains(lat),
              (-180.0...180.0).contains(lon) else {
            return nil
        }
        return CLLocationCoordinate2D(latitude: lat, longitude: lon)
    }

    var parsedDate: Date? {
        guard let occurredAt else { return nil }
        return DateParser.parseISO(occurredAt)
    }
}

struct NormalizedTrackingResponse: Codable {
    let trackerId: String?
    let trackingNumber: String?
    let courierCode: String?
    let courierName: String?
    let statusMilestone: String?
    let statusCategory: String?
    let originLocation: String?
    let destinationLocation: String?
    let latestLocation: String?
    let lastEventAt: String?
    let estimatedDeliveryDate: String?
    let events: [TrackingEvent]
    let syncedAt: String?
}

struct Shipment: Codable, Identifiable, Hashable {
    let id: UUID
    var trackingNumber: String
    var trackerId: String?
    var nickname: String
    var courierCode: String?
    var courierName: String?
    var statusMilestone: String?
    var statusCategory: StatusCategory
    var originLocation: String?
    var destinationLocation: String?
    var latestLocation: String?
    var lastEventAt: String?
    var estimatedDeliveryDate: String?
    var events: [TrackingEvent]
    var syncedAt: String?
    var createdAt: Date

    var displayTitle: String {
        let trimmed = nickname.trimmingCharacters(in: .whitespacesAndNewlines)
        if !trimmed.isEmpty { return trimmed }
        if let courier = courierName, !courier.isEmpty { return courier }
        return trackingNumber
    }

    /// Real geocoded coordinates in chronological order (oldest -> newest) for drawing MapPolyline.
    /// Never invents coordinates; only returns coordinates provided by the backend.
    var chronologicalGeocodedEvents: [TrackingEvent] {
        events
            .filter { $0.coordinate != nil }
            .reversed()
    }

    var latestGeocodedEvent: TrackingEvent? {
        events.first { $0.coordinate != nil }
    }

    mutating func apply(_ response: NormalizedTrackingResponse) {
        if let tid = response.trackerId, !tid.isEmpty {
            self.trackerId = tid
        }
        if let tn = response.trackingNumber, !tn.isEmpty {
            self.trackingNumber = tn
        }
        self.courierCode = response.courierCode ?? self.courierCode
        self.courierName = response.courierName ?? self.courierName
        self.statusMilestone = response.statusMilestone
        self.statusCategory = StatusCategory(rawValue: response.statusCategory ?? "") ?? .pending
        self.originLocation = response.originLocation
        self.destinationLocation = response.destinationLocation
        self.latestLocation = response.latestLocation
        self.lastEventAt = response.lastEventAt
        self.estimatedDeliveryDate = response.estimatedDeliveryDate
        self.events = response.events
        self.syncedAt = response.syncedAt
    }
}

struct CourierItem: Codable, Identifiable, Hashable {
    var id: String { courierCode }
    let courierCode: String
    let courierName: String
}

struct CouriersResponse: Codable {
    let couriers: [CourierItem]
}

struct HealthResponse: Codable {
    let ok: Bool
    let ship24Configured: Bool
    let geocoding: Bool?
}

struct BackendErrorResponse: Codable {
    let error: String?
    let message: String?
    let retryAfterSeconds: Double?
}

struct NotificationEntry: Identifiable, Hashable {
    let id: String
    let shipmentTitle: String
    let trackingNumber: String
    let message: String
    let location: String?
    let date: Date?
}

enum DateParser {
    private static let isoWithFractional: ISO8601DateFormatter = {
        let f = ISO8601DateFormatter()
        f.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        return f
    }()

    private static let isoStandard: ISO8601DateFormatter = {
        let f = ISO8601DateFormatter()
        f.formatOptions = [.withInternetDateTime]
        return f
    }()

    static func parseISO(_ raw: String) -> Date? {
        isoWithFractional.date(from: raw) ?? isoStandard.date(from: raw)
    }

    static func shortDisplay(_ raw: String?, language: AppLanguage) -> String {
        guard let raw, let date = parseISO(raw) else { return "—" }
        let df = DateFormatter()
        df.locale = Locale(identifier: language == .it ? "it_IT" : "en_US")
        df.dateFormat = "d MMM HH:mm"
        return df.string(from: date)
    }
}
