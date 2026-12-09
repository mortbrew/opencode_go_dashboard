//
//  RefreshFailureLog.swift
//  OpenCode Go
//
//  One entry per failed refresh: when it happened and why, in a line.
//

import Foundation

struct RefreshFailure: Codable, Identifiable, Equatable {
    let id: UUID
    let occurredAt: Date
    let reason: String

    init(id: UUID = UUID(), occurredAt: Date, reason: String) {
        self.id = id
        self.occurredAt = occurredAt
        self.reason = reason
    }

    /// Local time of the failure, e.g. "21 Nov 15:00".
    var timeStamp: String {
        RefreshFailure.formatter.string(from: occurredAt)
    }

    private static let formatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = .current
        formatter.dateFormat = "d MMM HH:mm"
        return formatter
    }()
}

/// The log as it lives in UserDefaults: newest first, at most `limit` entries.
enum RefreshFailureStore {
    static let limit = 10

    private static let storageKey = "RefreshFailureLog.v1"

    static func load() -> [RefreshFailure] {
        guard let data = UserDefaults.standard.data(forKey: storageKey),
              let failures = try? JSONDecoder().decode([RefreshFailure].self, from: data) else {
            return []
        }
        return failures
    }

    static func save(_ failures: [RefreshFailure]) {
        guard let data = try? JSONEncoder().encode(failures) else { return }
        UserDefaults.standard.set(data, forKey: storageKey)
    }

    static func clear() {
        UserDefaults.standard.removeObject(forKey: storageKey)
    }
}
