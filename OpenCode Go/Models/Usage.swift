//
//  Usage.swift
//  OpenCode Go
//
//  Response models for GET https://opencode.ai/inference/go/v1/usage
//

import Foundation

/// Top level of the usage response: {"usage": { "rolling": …, "weekly": …, "monthly": … }}
struct UsageResponse: Codable, Equatable {
    let usage: UsageWindows
}

struct UsageWindows: Codable, Equatable {
    let rolling: UsageLimit
    let weekly: UsageLimit
    let monthly: UsageLimit

    subscript(_ period: UsagePeriod) -> UsageLimit {
        switch period {
        case .rolling: return rolling
        case .weekly: return weekly
        case .monthly: return monthly
        }
    }
}

/// The highest percent a window reached since its last reset.
struct UsagePeak: Codable, Equatable {
    let percent: Int
    /// The reset time the mark belongs to, so a rolled-over window starts again.
    let resetsAt: Date
}

/// A live "how old" label: "just now", "34s ago", "2m ago", "1h 4m ago", "3d 2h ago".
enum RelativeAge {
    static func text(from date: Date, to now: Date) -> String {
        let seconds = Int(max(now.timeIntervalSince(date), 0).rounded())
        let minutes = seconds / 60
        let hours = seconds / 3_600
        let days = seconds / 86_400

        if seconds < 10 { return "just now" }
        if minutes < 1 { return "\(seconds)s ago" }
        if hours < 1 { return "\(minutes)m ago" }
        if days < 1 { return "\(hours)h \(minutes % 60)m ago" }
        return "\(days)d \(hours % 24)h ago"
    }
}

/// One limit window: percent (0-100 of the shared monthly allowance), status and reset time.
struct UsageLimit: Codable, Equatable {
    let status: String
    let percent: Double
    let resetsAt: Date
}

extension UsageLimit {
    var clampedPercent: Double {
        min(max(percent, 0), 100)
    }

    var roundedPercent: Int {
        Int(clampedPercent.rounded())
    }

    var isRateLimited: Bool {
        status.caseInsensitiveCompare("rate-limited") == .orderedSame
    }

    /// "ok" / "rate limited" as shown in the status badge.
    var statusLabel: String {
        isRateLimited ? "rate limited" : "ok"
    }

    /// True once the reset time has passed.
    func isResetting(from now: Date) -> Bool {
        resetsAt <= now
    }

    /// True when the reset is less than 15 minutes away and has not passed yet.
    func isResettingSoon(from now: Date) -> Bool {
        let remaining = resetsAt.timeIntervalSince(now)
        return remaining > 0 && remaining < 15 * 60
    }

    /// Live countdown: "resets in 2h 14m", "resets in 3d 4h", "resetting now".
    func countdown(from now: Date) -> String {
        let remaining = resetsAt.timeIntervalSince(now)
        guard remaining > 0 else { return "resetting now" }
        return "resets in \(UsageLimit.compact(remaining))"
    }

    /// The time left before the reset on its own: "2h 14m", "resetting now".
    func timeLeft(from now: Date) -> String {
        let remaining = resetsAt.timeIntervalSince(now)
        guard remaining > 0 else { return "resetting now" }
        return UsageLimit.compact(remaining)
    }

    /// "in 2h 14m" for the resets board.
    func relativeCountdown(from now: Date) -> String {
        let remaining = resetsAt.timeIntervalSince(now)
        guard remaining > 0 else { return "resetting now" }
        return "in \(UsageLimit.compact(remaining))"
    }

    private static func compact(_ seconds: TimeInterval) -> String {
        let total = Int(seconds.rounded(.down))
        let days = total / 86_400
        let hours = (total % 86_400) / 3_600
        let minutes = (total % 3_600) / 60
        let seconds = total % 60

        if days > 0 { return "\(days)d \(hours)h" }
        if hours > 0 { return "\(hours)h \(minutes)m" }
        if minutes > 0 { return "\(minutes)m \(seconds)s" }
        return "\(seconds)s"
    }

    /// Absolute reset time, always in UTC like the API or in the device's own zone.
    func resetStamp(useUTC: Bool) -> String {
        let formatter = useUTC ? UsageLimit.utcStampFormatter : UsageLimit.localStampFormatter
        return formatter.string(from: resetsAt)
    }

    private static let utcStampFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = TimeZone(identifier: "UTC")
        formatter.dateFormat = "EEE d MMM HH:mm 'UTC'"
        return formatter
    }()

    private static let localStampFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = .autoupdatingCurrent
        formatter.timeZone = .autoupdatingCurrent
        formatter.dateFormat = "EEE d MMM HH:mm"
        return formatter
    }()
}

/// The three limit windows, in the order the screen shows them.
enum UsagePeriod: String, CaseIterable, Identifiable, Codable {
    case rolling
    case weekly
    case monthly

    var id: String { rawValue }

    var title: String {
        switch self {
        case .rolling: return "5-hour limit"
        case .weekly: return "weekly limit"
        case .monthly: return "monthly limit"
        }
    }

    /// Short form for the rate limit table.
    var shortTitle: String {
        switch self {
        case .rolling: return "5-hour"
        case .weekly: return "weekly"
        case .monthly: return "monthly"
        }
    }

    var detail: String {
        switch self {
        case .rolling: return "20% of the monthly allowance"
        case .weekly: return "50% of the allowance, Mondays"
        case .monthly: return "the paid period allowance"
        }
    }

    /// The moment this window opened, derived from its reset time: 5 hours for the
    /// rolling window, 7 days for the weekly one, one paid month for the monthly one.
    func windowStart(before resetsAt: Date, calendar: Calendar) -> Date {
        switch self {
        case .rolling:
            return resetsAt.addingTimeInterval(-5 * 3_600)
        case .weekly:
            return resetsAt.addingTimeInterval(-7 * 86_400)
        case .monthly:
            return calendar.date(byAdding: .month, value: -1, to: resetsAt)
                ?? resetsAt.addingTimeInterval(-30 * 86_400)
        }
    }
}
