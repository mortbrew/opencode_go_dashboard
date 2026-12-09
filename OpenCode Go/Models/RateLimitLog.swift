//
//  RateLimitLog.swift
//  OpenCode Go
//
//  One entry per moment a window's status turns rate-limited, kept locally.
//

import Foundation

struct RateLimitEvent: Codable, Identifiable, Equatable {
    let id: UUID
    let period: UsagePeriod
    let occurredAt: Date
    let percent: Int
    /// When the window came back, once it has; nil while the limit is still on.
    var endedAt: Date?

    init(id: UUID = UUID(), period: UsagePeriod, occurredAt: Date, percent: Double, endedAt: Date? = nil) {
        self.id = id
        self.period = period
        self.occurredAt = occurredAt
        self.percent = Int(min(max(percent, 0), 100).rounded())
        self.endedAt = endedAt
    }

    /// Local time of the entry, e.g. "21 Nov 15:00".
    var timeStamp: String {
        RateLimitEvent.formatter.string(from: occurredAt)
    }

    /// How long the limit stayed on, once it has ended: "42m".
    var lastedText: String? {
        guard let endedAt else { return nil }
        return RateLimitDuration.text(from: occurredAt, to: endedAt)
    }

    private static let formatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = .current
        formatter.dateFormat = "d MMM HH:mm"
        return formatter
    }()
}

enum RateLimitDuration {
    /// "42m", "1h 5m", "2d 3h".
    static func text(from start: Date, to end: Date) -> String {
        total(end.timeIntervalSince(start))
    }

    /// "42m", "1h 5m", "2d 3h" for a total of seconds.
    static func total(_ seconds: TimeInterval) -> String {
        let total = Int(max(seconds, 0).rounded())
        let days = total / 86_400
        let hours = (total % 86_400) / 3_600
        let minutes = (total % 3_600) / 60
        let seconds = total % 60

        if days > 0 { return "\(days)d \(hours)h" }
        if hours > 0 { return "\(hours)h \(minutes)m" }
        if minutes > 0 { return "\(minutes)m" }
        return "\(seconds)s"
    }
}

/// The log as it lives in UserDefaults: newest first, at most `limit` entries.
enum RateLimitStore {
    static let limit = 10

    private static let storageKey = "RateLimitLog.v1"

    static func load() -> [RateLimitEvent] {
        guard let data = UserDefaults.standard.data(forKey: storageKey),
              let events = try? JSONDecoder().decode([RateLimitEvent].self, from: data) else {
            return []
        }
        return events
    }

    static func save(_ events: [RateLimitEvent]) {
        guard let data = try? JSONEncoder().encode(events) else { return }
        UserDefaults.standard.set(data, forKey: storageKey)
    }

    static func clear() {
        UserDefaults.standard.removeObject(forKey: storageKey)
    }
}