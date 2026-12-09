//
//  UsagePeakMark.swift
//  OpenCode Go
//
//  One high-water mark a window reached, with when it was reached.
//

import Foundation

struct UsagePeakMark: Codable, Identifiable, Equatable {
    let id: UUID
    let percent: Int
    let reachedAt: Date
    /// The reset the mark belongs to.
    let resetsAt: Date

    init(id: UUID = UUID(), percent: Int, reachedAt: Date, resetsAt: Date) {
        self.id = id
        self.percent = Int(min(max(Double(percent), 0), 100).rounded())
        self.reachedAt = reachedAt
        self.resetsAt = resetsAt
    }

    /// "today 14:12", "yesterday 20:31", "Tue 21 Nov 09:40".
    var reachedText: String {
        let calendar = Calendar.current
        let time = UsagePeakMark.timeFormatter.string(from: reachedAt)

        if calendar.isDateInToday(reachedAt) {
            return "today \(time)"
        }
        if calendar.isDateInYesterday(reachedAt) {
            return "yesterday \(time)"
        }
        return "\(UsagePeakMark.dayFormatter.string(from: reachedAt)) \(time)"
    }

    private static let timeFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = .current
        formatter.dateFormat = "HH:mm"
        return formatter
    }()

    private static let dayFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = .current
        formatter.dateFormat = "EEE d MMM"
        return formatter
    }()
}
