import Foundation

enum APIError: LocalizedError {
    case invalidURL
    case network(String)
    case server(status: Int, code: String?, message: String)
    case decoding(String)

    var errorDescription: String? {
        switch self {
        case .invalidURL:
            return "URL backend non valido"
        case .network(let detail):
            return detail
        case .server(_, _, let message):
            return message
        case .decoding(let detail):
            return "Risposta non valida dal server: \(detail)"
        }
    }
}

struct HealthCheckResult {
    let response: HealthResponse
    let latencyMs: Int
}

struct APIClient {
    let baseURL: String

    private var session: URLSession {
        let config = URLSessionConfiguration.default
        config.timeoutIntervalForRequest = 35
        config.timeoutIntervalForResource = 75
        return URLSession(configuration: config)
    }

    private func makeURL(_ path: String) throws -> URL {
        let cleanBase = baseURL.trimmingCharacters(in: .whitespacesAndNewlines)
        let trimmedBase = cleanBase.hasSuffix("/") ? String(cleanBase.dropLast()) : cleanBase
        guard let url = URL(string: trimmedBase + path) else {
            throw APIError.invalidURL
        }
        return url
    }

    func checkHealth() async throws -> HealthCheckResult {
        let url = try makeURL("/health")
        var req = URLRequest(url: url)
        req.httpMethod = "GET"
        req.timeoutInterval = 8
        let start = Date()
        let (data, http) = try await perform(req)
        let ms = Int(Date().timeIntervalSince(start) * 1000)
        guard (200...299).contains(http.statusCode) else {
            throw parseServerError(status: http.statusCode, data: data)
        }
        do {
            let decoded = try JSONDecoder().decode(HealthResponse.self, from: data)
            return HealthCheckResult(response: decoded, latencyMs: ms)
        } catch {
            throw APIError.decoding(error.localizedDescription)
        }
    }

    func fetchCouriers() async throws -> [CourierInfo] {
        let url = try makeURL("/api/couriers")
        var req = URLRequest(url: url)
        req.httpMethod = "GET"
        let (data, http) = try await perform(req)
        guard (200...299).contains(http.statusCode) else {
            throw parseServerError(status: http.statusCode, data: data)
        }
        do {
            let decoded = try JSONDecoder().decode(CouriersResponse.self, from: data).couriers
            if decoded.isEmpty {
                throw APIError.decoding("elenco corrieri vuoto")
            }
            return decoded
        } catch let apiError as APIError {
            throw apiError
        } catch {
            throw APIError.decoding(error.localizedDescription)
        }
    }

    func track(trackingNumber: String, courierCode: String?) async throws -> NormalizedTrackingResponse {
        try await trackShipment(trackingNumber: trackingNumber, courierCode: courierCode)
    }

    func trackShipment(
        trackingNumber: String,
        courierCode: String? = nil,
        destinationPostCode: String? = nil,
        destinationCountryCode: String? = nil
    ) async throws -> NormalizedTrackingResponse {
        let url = try makeURL("/api/track")
        var req = URLRequest(url: url)
        req.httpMethod = "POST"
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        var body: [String: String] = ["trackingNumber": trackingNumber]
        if let courierCode {
            let cleanedCourier = courierCode.trimmingCharacters(in: .whitespacesAndNewlines)
            let lower = cleanedCourier.lowercased()
            if !cleanedCourier.isEmpty && !["auto", "autodetect", "auto-detect", "automatic"].contains(lower) {
                body["courierCode"] = cleanedCourier
            }
        }
        if let destinationPostCode {
            let cleaned = destinationPostCode.trimmingCharacters(in: .whitespacesAndNewlines)
            if !cleaned.isEmpty { body["destinationPostCode"] = cleaned }
        }
        if let destinationCountryCode {
            let cleaned = destinationCountryCode.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
            if !cleaned.isEmpty { body["destinationCountryCode"] = cleaned }
        }
        req.httpBody = try JSONSerialization.data(withJSONObject: body)

        let (data, http) = try await perform(req)
        guard (200...299).contains(http.statusCode) else {
            throw parseServerError(status: http.statusCode, data: data)
        }
        do {
            return try JSONDecoder().decode(NormalizedTrackingResponse.self, from: data)
        } catch {
            throw APIError.decoding(error.localizedDescription)
        }
    }

    func updateTrackerDetails(
        trackerId: String,
        destinationPostCode: String?,
        destinationCountryCode: String?
    ) async throws -> NormalizedTrackingResponse {
        let encoded = trackerId.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed) ?? trackerId
        let url = try makeURL("/api/track/\(encoded)")
        var req = URLRequest(url: url)
        req.httpMethod = "PATCH"
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        var body: [String: String] = [:]
        if let destinationPostCode {
            let cleaned = destinationPostCode.trimmingCharacters(in: .whitespacesAndNewlines)
            if !cleaned.isEmpty { body["destinationPostCode"] = cleaned }
        }
        if let destinationCountryCode {
            let cleaned = destinationCountryCode.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
            if !cleaned.isEmpty { body["destinationCountryCode"] = cleaned }
        }
        req.httpBody = try JSONSerialization.data(withJSONObject: body)

        let (data, http) = try await perform(req)
        guard (200...299).contains(http.statusCode) else {
            throw parseServerError(status: http.statusCode, data: data)
        }
        do {
            return try JSONDecoder().decode(NormalizedTrackingResponse.self, from: data)
        } catch {
            throw APIError.decoding(error.localizedDescription)
        }
    }

    func translateTexts(_ texts: [String], targetLang: String) async throws -> [String] {
        let url = try makeURL("/api/translate")
        var req = URLRequest(url: url)
        req.httpMethod = "POST"
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        let payload: [String: Any] = [
            "texts": texts,
            "targetLang": targetLang,
        ]
        req.httpBody = try JSONSerialization.data(withJSONObject: payload)

        let (data, http) = try await perform(req)
        guard (200...299).contains(http.statusCode) else {
            throw parseServerError(status: http.statusCode, data: data)
        }
        do {
            return try JSONDecoder().decode(TranslateResponse.self, from: data).translations
        } catch {
            throw APIError.decoding(error.localizedDescription)
        }
    }

    func refresh(trackerId: String) async throws -> NormalizedTrackingResponse {
        let encoded = trackerId.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed) ?? trackerId
        let url = try makeURL("/api/track/\(encoded)")
        var req = URLRequest(url: url)
        req.httpMethod = "GET"
        let (data, http) = try await perform(req)
        guard (200...299).contains(http.statusCode) else {
            throw parseServerError(status: http.statusCode, data: data)
        }
        do {
            return try JSONDecoder().decode(NormalizedTrackingResponse.self, from: data)
        } catch {
            throw APIError.decoding(error.localizedDescription)
        }
    }

    private func perform(_ request: URLRequest) async throws -> (Data, HTTPURLResponse) {
        do {
            let (data, response) = try await session.data(for: request)
            guard let http = response as? HTTPURLResponse else {
                throw APIError.network("Risposta HTTP non valida")
            }
            return (data, http)
        } catch let apiError as APIError {
            throw apiError
        } catch {
            throw APIError.network(error.localizedDescription)
        }
    }

    private func parseServerError(status: Int, data: Data) -> APIError {
        if let err = try? JSONDecoder().decode(BackendErrorResponse.self, from: data) {
            let msg = err.message ?? err.error ?? "Errore server (HTTP \(status))"
            return .server(status: status, code: err.error, message: msg)
        }
        return .server(status: status, code: nil, message: "Errore server (HTTP \(status))")
    }
}
