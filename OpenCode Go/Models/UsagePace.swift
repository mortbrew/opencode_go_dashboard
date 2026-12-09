//
//  UsagePace.swift
//  OpenCode Go
//
//  Projects where a limit window is heading from the percent used and the
//  time left until its reset.
//

import Foundation

struct UsagePace {
    /// The line shown under the countdown.
    let text: String
    /// Projected usage at the reset time, 0-100, or nil until there is enough signal.
    let projectedPercent: Double?
    /// True when this pace runs out before the window resets.
    let exhaustsBeforeReset: Bool

    /// A window needs at least 5% of its time elapsed before its pace means anything.
    private static let minimumElapsedFraction = 0.05

    /// Always measured in UTC, like the API's reset times.
    private static let utcCalendar: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0) ?? .current
        return calendar
    }()

    static func make(period: UsagePeriod, limit: UsageLimit, now: Date) -> UsagePace {
        let resetsAt = limit.resetsAt
        let start = period.windowStart(before: resetsAt, calendar: utcCalendar)
        let duration = resetsAt.timeIntervalSince(start)

        guard duration > 0, now > start else {
            return measuring
        }

        let elapsed = min(now.timeIntervalSince(start), duration)
        guard elapsed / duration >= minimumElapsedFraction else {
            return measuring
        }

        let used = limit.clampedPercent
        if used >= 100 {
            return UsagePace(text: "at this pace: exhausted now", projectedPercent: 100, exhaustsBeforeReset: true)
        }
        if used <= 0 {
            return UsagePace(text: "on pace to last", projectedPercent: 0, exhaustsBeforeReset: false)
        }

        let projected = used * duration / elapsed
        if projected <= 100 {
            return UsagePace(text: "on pace to last", projectedPercent: projected, exhaustsBeforeReset: false)
        }

        let secondsToExhaustion = (100 - used) * elapsed / used
        return UsagePace(
            text: "at this pace: exhausted in \(span(secondsToExhaustion))",
            projectedPercent: 100,
            exhaustsBeforeReset: true
        )
    }

    private static var measuring: UsagePace {
        UsagePace(text: "measuring pace…", projectedPercent: nil, exhaustsBeforeReset: false)
    }

    /// "3h 12m", "45m", "2d 4h".
    private static func span(_ seconds: TimeInterval) -> String {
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
