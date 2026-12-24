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

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        ship24EventId = try c.decodeIfPresent(String.self, forKey: .ship24EventId)
        statusMilestone = try c.decodeIfPresent(String.self, forKey: .statusMilestone)
        statusDescription = try c.decodeIfPresent(String.self, forKey: .statusDescription)
        location = try c.decodeIfPresent(String.self, forKey: .location)
        occurredAt = try c.decodeIfPresent(String.self, forKey: .occurredAt)
        courierCode = Self.decodeCourierCode(from: c, forKey: .courierCode)
        latitude = try c.decodeIfPresent(Double.self, forKey: .latitude)
        longitude = try c.decodeIfPresent(Double.self, forKey: .longitude)
    }

    private static func decodeCourierCode(
        from container: KeyedDecodingContainer<CodingKeys>,
        forKey key: CodingKeys
    ) -> String? {
        if let value = (try? container.decodeIfPresent(String.self, forKey: key)) ?? nil {
            let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
            if !trimmed.isEmpty { return trimmed }
        }
        if let values = (try? container.decodeIfPresent([String].self, forKey: key)) ?? nil {
            return values.first { !$0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
        }
        return nil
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
    let destinationPostCode: String?
    let destinationCountryCode: String?
    let detectedCourierRequiredFields: [String]?
    let missingRequiredFields: [String]?

    enum CodingKeys: String, CodingKey {
        case trackerId, trackingNumber, courierCode, courierName
        case statusMilestone, statusCategory, originLocation, destinationLocation
        case latestLocation, lastEventAt, estimatedDeliveryDate, events, syncedAt
        case destinationPostCode, destinationCountryCode
        case detectedCourierRequiredFields, missingRequiredFields
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        trackerId = try c.decodeIfPresent(String.self, forKey: .trackerId)
        trackingNumber = try c.decodeIfPresent(String.self, forKey: .trackingNumber)
        courierCode = Self.decodeCourierCode(from: c, forKey: .courierCode)
        courierName = try c.decodeIfPresent(String.self, forKey: .courierName)
        statusMilestone = try c.decodeIfPresent(String.self, forKey: .statusMilestone)
        statusCategory = try c.decodeIfPresent(String.self, forKey: .statusCategory)
        originLocation = try c.decodeIfPresent(String.self, forKey: .originLocation)
        destinationLocation = try c.decodeIfPresent(String.self, forKey: .destinationLocation)
        latestLocation = try c.decodeIfPresent(String.self, forKey: .latestLocation)
        lastEventAt = try c.decodeIfPresent(String.self, forKey: .lastEventAt)
        estimatedDeliveryDate = try c.decodeIfPresent(String.self, forKey: .estimatedDeliveryDate)
        events = try c.decodeIfPresent([TrackingEvent].self, forKey: .events) ?? []
        syncedAt = try c.decodeIfPresent(String.self, forKey: .syncedAt)
        destinationPostCode = try c.decodeIfPresent(String.self, forKey: .destinationPostCode)
        destinationCountryCode = try c.decodeIfPresent(String.self, forKey: .destinationCountryCode)
        detectedCourierRequiredFields = try c.decodeIfPresent([String].self, forKey: .detectedCourierRequiredFields)
        missingRequiredFields = try c.decodeIfPresent([String].self, forKey: .missingRequiredFields)
    }

    private static func decodeCourierCode(
        from container: KeyedDecodingContainer<CodingKeys>,
        forKey key: CodingKeys
    ) -> String? {
        if let value = (try? container.decodeIfPresent(String.self, forKey: key)) ?? nil {
            let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
            if !trimmed.isEmpty { return trimmed }
        }
        if let values = (try? container.decodeIfPresent([String].self, forKey: key)) ?? nil {
            return values.first { !$0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
        }
        return nil
    }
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
    var destinationPostCode: String?
    var destinationCountryCode: String?
    var detectedCourierRequiredFields: [String]?
    var missingRequiredFields: [String]?

    enum CodingKeys: String, CodingKey {
        case id, trackingNumber, trackerId, nickname, courierCode, courierName
        case statusMilestone, statusCategory, originLocation, destinationLocation
        case latestLocation, lastEventAt, estimatedDeliveryDate, events, syncedAt, createdAt
        case destinationPostCode, destinationCountryCode
        case detectedCourierRequiredFields, missingRequiredFields
    }

    init(
        id: UUID,
        trackingNumber: String,
        trackerId: String?,
        nickname: String,
        courierCode: String?,
        courierName: String?,
        statusMilestone: String?,
        statusCategory: StatusCategory,
        originLocation: String?,
        destinationLocation: String?,
        latestLocation: String?,
        lastEventAt: String?,
        estimatedDeliveryDate: String?,
        events: [TrackingEvent],
        syncedAt: String?,
        createdAt: Date,
        destinationPostCode: String? = nil,
        destinationCountryCode: String? = nil,
        detectedCourierRequiredFields: [String]? = nil,
        missingRequiredFields: [String]? = nil
    ) {
        self.id = id
        self.trackingNumber = trackingNumber
        self.trackerId = trackerId
        self.nickname = nickname
        self.courierCode = courierCode
        self.courierName = courierName
        self.statusMilestone = statusMilestone
        self.statusCategory = statusCategory
        self.originLocation = originLocation
        self.destinationLocation = destinationLocation
        self.latestLocation = latestLocation
        self.lastEventAt = lastEventAt
        self.estimatedDeliveryDate = estimatedDeliveryDate
        self.events = events
        self.syncedAt = syncedAt
        self.createdAt = createdAt
        self.destinationPostCode = destinationPostCode
        self.destinationCountryCode = destinationCountryCode
        self.detectedCourierRequiredFields = detectedCourierRequiredFields
        self.missingRequiredFields = missingRequiredFields
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(UUID.self, forKey: .id)
        trackingNumber = try c.decode(String.self, forKey: .trackingNumber)
        trackerId = try c.decodeIfPresent(String.self, forKey: .trackerId)
        nickname = try c.decodeIfPresent(String.self, forKey: .nickname) ?? ""
        courierCode = try c.decodeIfPresent(String.self, forKey: .courierCode)
        courierName = try c.decodeIfPresent(String.self, forKey: .courierName)
        statusMilestone = try c.decodeIfPresent(String.self, forKey: .statusMilestone)
        statusCategory = try c.decodeIfPresent(StatusCategory.self, forKey: .statusCategory) ?? .pending
        originLocation = try c.decodeIfPresent(String.self, forKey: .originLocation)
        destinationLocation = try c.decodeIfPresent(String.self, forKey: .destinationLocation)
        latestLocation = try c.decodeIfPresent(String.self, forKey: .latestLocation)
        lastEventAt = try c.decodeIfPresent(String.self, forKey: .lastEventAt)
        estimatedDeliveryDate = try c.decodeIfPresent(String.self, forKey: .estimatedDeliveryDate)
        events = try c.decodeIfPresent([TrackingEvent].self, forKey: .events) ?? []
        syncedAt = try c.decodeIfPresent(String.self, forKey: .syncedAt)
        createdAt = try c.decodeIfPresent(Date.self, forKey: .createdAt) ?? Date()
        destinationPostCode = try c.decodeIfPresent(String.self, forKey: .destinationPostCode)
        destinationCountryCode = try c.decodeIfPresent(String.self, forKey: .destinationCountryCode)
        detectedCourierRequiredFields = try c.decodeIfPresent([String].self, forKey: .detectedCourierRequiredFields)
        missingRequiredFields = try c.decodeIfPresent([String].self, forKey: .missingRequiredFields)
    }

    func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encode(id, forKey: .id)
        try c.encode(trackingNumber, forKey: .trackingNumber)
        try c.encodeIfPresent(trackerId, forKey: .trackerId)
        try c.encode(nickname, forKey: .nickname)
        try c.encodeIfPresent(courierCode, forKey: .courierCode)
        try c.encodeIfPresent(courierName, forKey: .courierName)
        try c.encodeIfPresent(statusMilestone, forKey: .statusMilestone)
        try c.encode(statusCategory, forKey: .statusCategory)
        try c.encodeIfPresent(originLocation, forKey: .originLocation)
        try c.encodeIfPresent(destinationLocation, forKey: .destinationLocation)
        try c.encodeIfPresent(latestLocation, forKey: .latestLocation)
        try c.encodeIfPresent(lastEventAt, forKey: .lastEventAt)
        try c.encodeIfPresent(estimatedDeliveryDate, forKey: .estimatedDeliveryDate)
        try c.encode(events, forKey: .events)
        try c.encodeIfPresent(syncedAt, forKey: .syncedAt)
        try c.encode(createdAt, forKey: .createdAt)
        try c.encodeIfPresent(destinationPostCode, forKey: .destinationPostCode)
        try c.encodeIfPresent(destinationCountryCode, forKey: .destinationCountryCode)
        try c.encodeIfPresent(detectedCourierRequiredFields, forKey: .detectedCourierRequiredFields)
        try c.encodeIfPresent(missingRequiredFields, forKey: .missingRequiredFields)
    }

    var needsRequiredFields: Bool {
        !(missingRequiredFields ?? []).isEmpty
    }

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
        if let postCode = response.destinationPostCode, !postCode.isEmpty {
            self.destinationPostCode = postCode
        }
        if let country = response.destinationCountryCode, !country.isEmpty {
            self.destinationCountryCode = country
        }
        if let required = response.detectedCourierRequiredFields {
            self.detectedCourierRequiredFields = required
        }
        if let missing = response.missingRequiredFields {
            self.missingRequiredFields = missing
        }
    }
}

struct CourierInfo: Codable, Identifiable, Hashable {
    var id: String { courierCode }
    let courierCode: String
    let courierName: String
    let countryCode: String?
    let requiredFields: [String]?
}

typealias CourierItem = CourierInfo

/// Built-in popular couriers so Add Shipment never collapses to a single chip
/// if the live `/api/couriers` request is still loading or fails.
enum CourierCatalog {
    static let fallback: [CourierInfo] = [
        CourierInfo(courierCode: "mondialrelay", courierName: "Mondial Relay", countryCode: "FR", requiredFields: ["destinationPostCode"]),
        CourierInfo(courierCode: "it-post", courierName: "Poste Italiane", countryCode: "IT", requiredFields: nil),
        CourierInfo(courierCode: "brt-it", courierName: "BRT", countryCode: "IT", requiredFields: nil),
        CourierInfo(courierCode: "gls", courierName: "GLS", countryCode: nil, requiredFields: ["destinationPostCode"]),
        CourierInfo(courierCode: "gls-it", courierName: "GLS Italia", countryCode: "IT", requiredFields: nil),
        CourierInfo(courierCode: "dhl", courierName: "DHL", countryCode: nil, requiredFields: nil),
        CourierInfo(courierCode: "dhl-group", courierName: "DHL Group", countryCode: nil, requiredFields: ["destinationPostCode"]),
        CourierInfo(courierCode: "ups", courierName: "UPS", countryCode: nil, requiredFields: nil),
        CourierInfo(courierCode: "fedex", courierName: "FedEx", countryCode: nil, requiredFields: nil),
        CourierInfo(courierCode: "dpd", courierName: "DPD", countryCode: nil, requiredFields: ["destinationCountryCode", "destinationPostCode"]),
        CourierInfo(courierCode: "nl-post", courierName: "PostNL", countryCode: "NL", requiredFields: ["destinationCountryCode", "destinationPostCode"]),
        CourierInfo(courierCode: "amazon", courierName: "Amazon", countryCode: nil, requiredFields: nil),
        CourierInfo(courierCode: "inpost-it", courierName: "InPost Italia", countryCode: "IT", requiredFields: nil),
        CourierInfo(courierCode: "sda-it", courierName: "SDA", countryCode: "IT", requiredFields: nil),
        CourierInfo(courierCode: "poste-it-delivery", courierName: "Poste Delivery", countryCode: "IT", requiredFields: nil),
    ]
}

struct CouriersResponse: Decodable {
    let couriers: [CourierInfo]

    enum CodingKeys: String, CodingKey {
        case couriers
    }

    init(from decoder: Decoder) throws {
        if let keyed = try? decoder.container(keyedBy: CodingKeys.self), keyed.contains(.couriers) {
            couriers = try Self.decodeLossyList(from: keyed, forKey: .couriers)
            return
        }
        var unkeyed = try decoder.unkeyedContainer()
        var items: [CourierInfo] = []
        while !unkeyed.isAtEnd {
            let lossy = try unkeyed.decode(LossyCourier.self)
            if let courier = lossy.value, !courier.courierCode.isEmpty {
                items.append(courier)
            }
        }
        couriers = items
    }

    private static func decodeLossyList(
        from container: KeyedDecodingContainer<CodingKeys>,
        forKey key: CodingKeys
    ) throws -> [CourierInfo] {
        var nested = try container.nestedUnkeyedContainer(forKey: key)
        var items: [CourierInfo] = []
        while !nested.isAtEnd {
            let lossy = try nested.decode(LossyCourier.self)
            if let courier = lossy.value, !courier.courierCode.isEmpty {
                items.append(courier)
            }
        }
        return items
    }
}

private struct LossyCourier: Decodable {
    let value: CourierInfo?

    init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()
        value = try? container.decode(CourierInfo.self)
    }
}

struct TranslateResponse: Codable {
    let translations: [String]
}

enum CourierRequiredFields {
    static let destinationPostCode = "destinationPostCode"
    static let destinationCountryCode = "destinationCountryCode"

    /// Built-in fallback so CAP/Country detection works before `/api/couriers` returns.
    static let fallback: [String: [String]] = [
        "mondialrelay": [destinationPostCode],
        "gls": [destinationPostCode],
        "gls-group": [destinationPostCode],
        "gls-de": [destinationPostCode],
        "gls-es": [destinationPostCode],
        "gls-nl": [destinationPostCode],
        "gls-pt": [destinationPostCode],
        "dpd-group": [destinationPostCode],
        "dpd-de": [destinationPostCode],
        "dpd-uk": [destinationPostCode],
        "dhl-group": [destinationPostCode],
        "dhl-be": [destinationPostCode],
        "be-post": [destinationPostCode],
        "inpost-es": [destinationPostCode],
        "paack": [destinationPostCode],
        "yodel": [destinationPostCode],
        "dpd": [destinationCountryCode, destinationPostCode],
        "nl-post": [destinationCountryCode, destinationPostCode],
        "nl-post-int": [destinationCountryCode, destinationPostCode],
        "b2ceurope": [destinationCountryCode, destinationPostCode],
        "trackyourparcel": [destinationCountryCode, destinationPostCode],
    ]

    static let commonCountryCodes = ["IT", "FR", "DE", "ES", "NL", "BE", "GB", "CH", "AT", "US"]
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

enum NotificationKind: String, Codable, Hashable {
    case statusChanged
    case newEvent
    case delivered
    case missingRequiredFields
    case test
}

struct NotificationEntry: Codable, Identifiable, Hashable {
    let id: UUID
    let shipmentId: UUID?
    let trackingNumber: String
    let title: String
    let body: String
    let location: String?
    let createdAt: Date
    var isRead: Bool
    let kind: NotificationKind
}

struct ShipmentWatchState: Codable, Hashable {
    var statusCategory: String
    var statusMilestone: String?
    var latestEventFingerprint: String
    var eventCount: Int
    var needsRequiredFields: Bool

    init(shipment: Shipment) {
        statusCategory = shipment.statusCategory.rawValue
        statusMilestone = shipment.statusMilestone
        latestEventFingerprint = shipment.latestEventFingerprint
        eventCount = shipment.events.count
        needsRequiredFields = shipment.needsRequiredFields
    }
}

extension Shipment {
    var latestEventFingerprint: String {
        if let latest = events.first {
            return latest.id
        }
        return "none|\(statusCategory.rawValue)|\(statusMilestone ?? "")|\(lastEventAt ?? "")"
    }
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
        if let date = isoWithFractional.date(from: raw) ?? isoStandard.date(from: raw) {
            return date
        }
        let normalized = raw.replacingOccurrences(of: " ", with: "T")
        if let date = isoWithFractional.date(from: normalized) ?? isoStandard.date(from: normalized) {
            return date
        }
        let fallback = DateFormatter()
        fallback.locale = Locale(identifier: "en_US_POSIX")
        fallback.timeZone = TimeZone(secondsFromGMT: 0)
        fallback.dateFormat = "yyyy-MM-dd'T'HH:mm:ss"
        return fallback.date(from: String(normalized.prefix(19)))
    }

    static func shortDisplay(_ raw: String?, language: AppLanguage) -> String {
        guard let raw, let date = parseISO(raw) else { return "—" }
        let df = DateFormatter()
        df.locale = Locale(identifier: language == .it ? "it_IT" : "en_US")
        df.dateFormat = "d MMM HH:mm"
        return df.string(from: date)
    }
}
