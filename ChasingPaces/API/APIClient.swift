import Foundation

struct APIError: Error, Equatable, LocalizedError {
    let status: Int
    let code: String
    let message: String

    var errorDescription: String? { message }

    static let offline = APIError(status: 0, code: "offline",
                                  message: "Can't reach the server. Check your connection and try again.")
    static let unexpected = APIError(status: 0, code: "unexpected", message: "Something went wrong. Try again.")
}

final class APIClient {
    let baseURL: URL
    var token: String?
    private let session: URLSession

    init(baseURL: URL = APIClient.configuredBaseURL, session: URLSession = .shared) {
        self.baseURL = baseURL
        self.session = session
    }

    static var configuredBaseURL: URL {
        let value = Bundle.main.object(forInfoDictionaryKey: "APIBaseURL") as? String
        return value.flatMap(URL.init(string:)) ?? URL(string: "https://chasing-paces.vercel.app")!
    }

    func get<Response: Decodable>(_ path: String, query: [String: String] = [:]) async throws -> Response {
        try decode(await data("GET", path, query: query, body: nil))
    }

    func send<Body: Encodable, Response: Decodable>(_ method: String, _ path: String, body: Body) async throws -> Response {
        try decode(await data(method, path, body: Self.encoder.encode(body)))
    }

    func send(_ method: String, _ path: String) async throws {
        _ = try await data(method, path, body: nil)
    }

    private func data(_ method: String, _ path: String, query: [String: String] = [:], body: Data?) async throws -> Data {
        var components = URLComponents(url: baseURL.appendingPathComponent(path), resolvingAgainstBaseURL: false)!
        if !query.isEmpty {
            components.queryItems = query.sorted { $0.key < $1.key }.map { URLQueryItem(name: $0.key, value: $0.value) }
        }
        var request = URLRequest(url: components.url!)
        request.httpMethod = method
        if let token {
            request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        }
        if let body {
            request.httpBody = body
            request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        }

        let data: Data, response: URLResponse
        do {
            (data, response) = try await session.data(for: request)
        } catch {
            throw APIError.offline
        }
        guard let http = response as? HTTPURLResponse else { throw APIError.unexpected }
        guard (200..<300).contains(http.statusCode) else {
            let detail = (try? Self.decoder.decode(ErrorEnvelope.self, from: data))?.error
            throw APIError(status: http.statusCode, code: detail?.code ?? "unexpected",
                           message: detail?.message ?? APIError.unexpected.message)
        }
        return data
    }

    private func decode<Response: Decodable>(_ data: Data) throws -> Response {
        do {
            return try Self.decoder.decode(Response.self, from: data)
        } catch {
            throw APIError.unexpected
        }
    }

    private struct ErrorEnvelope: Decodable {
        struct Detail: Decodable {
            let code: String
            let message: String
        }
        let error: Detail
    }

    // The server writes dates like 2026-12-17T07:00:00.000Z; the built-in
    // .iso8601 strategy rejects the fractional seconds.
    private static let dateFormat = Date.ISO8601FormatStyle(includingFractionalSeconds: true)

    static let decoder: JSONDecoder = {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .custom { decoder in
            let text = try decoder.singleValueContainer().decode(String.self)
            if let date = (try? dateFormat.parse(text)) ?? (try? Date.ISO8601FormatStyle().parse(text)) { return date }
            throw DecodingError.dataCorrupted(.init(codingPath: decoder.codingPath, debugDescription: "Bad date \(text)"))
        }
        return decoder
    }()

    static let encoder: JSONEncoder = {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .custom { date, encoder in
            var container = encoder.singleValueContainer()
            try container.encode(date.formatted(dateFormat))
        }
        return encoder
    }()
}
