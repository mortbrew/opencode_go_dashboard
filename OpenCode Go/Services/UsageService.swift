//
//  UsageService.swift
//  OpenCode Go
//
//  Fetches subscription usage from the OpenCode Go API.
//

import Foundation

struct UsageService {
    static let endpoint = URL(string: "https://opencode.ai/inference/go/v1/usage")!

    private let session: URLSession

    init(session: URLSession = UsageService.makeSession()) {
        self.session = session
    }

    static func makeSession() -> URLSession {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.timeoutIntervalForRequest = 15
        configuration.timeoutIntervalForResource = 20
        configuration.waitsForConnectivity = false
        configuration.requestCachePolicy = .reloadIgnoringLocalCacheData
        return URLSession(configuration: configuration)
    }

    func fetch(apiKey: String) async throws -> UsageResponse {
        var request = URLRequest(url: Self.endpoint)
        request.httpMethod = "GET"
        request.setValue("Bearer \(apiKey)", forHTTPHeaderField: "Authorization")
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        request.timeoutInterval = 15
        request.cachePolicy = .reloadIgnoringLocalCacheData

        let outcome: (data: Data, response: URLResponse)
        do {
            outcome = try await session.data(for: request)
        } catch is CancellationError {
            throw CancellationError()
        } catch let urlError as URLError {
            if urlError.code == .cancelled {
                throw CancellationError()
            }
            throw urlError.isOffline ? UsageError.offline : UsageError.transport(urlError.localizedDescription)
        } catch {
            throw UsageError.transport(error.localizedDescription)
        }

        let data = outcome.data
        let response = outcome.response

        guard let http = response as? HTTPURLResponse else {
            throw UsageError.transport("The server sent a response this app could not read.")
        }

        switch http.statusCode {
        case 200...299:
            do {
                return try Self.decoder.decode(UsageResponse.self, from: data)
            } catch {
                throw UsageError.decoding
            }
        case 401:
            throw UsageError.unauthorized
        case 403:
            throw UsageError.notEntitled
        default:
            throw UsageError.http(http.statusCode)
        }
    }

    /// The API sends ISO 8601 with milliseconds ("2026-11-21T15:00:00.000Z"),
    /// but plain ISO 8601 dates are accepted too.
    private static let decoder: JSONDecoder = {
        let decoder = JSONDecoder()
        let fractional = ISO8601DateFormatter()
        fractional.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        let plain = ISO8601DateFormatter()
        plain.formatOptions = [.withInternetDateTime]

        decoder.dateDecodingStrategy = .custom { decoder in
            let container = try decoder.singleValueContainer()
            let string = try container.decode(String.self)
            if let date = fractional.date(from: string) ?? plain.date(from: string) {
                return date
            }
            throw DecodingError.dataCorruptedError(
                in: container,
                debugDescription: "Unsupported date: \(string)"
            )
        }
        return decoder
    }()
}

private extension URLError {
    var isOffline: Bool {
        switch code {
        case .notConnectedToInternet,
             .networkConnectionLost,
             .timedOut,
             .cannotFindHost,
             .cannotConnectToHost,
             .dnsLookupFailed,
             .dataNotAllowed,
             .internationalRoamingOff,
             .callIsActive:
            return true
        default:
            return false
        }
    }
}
