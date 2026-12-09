//
//  AppSettings.swift
//  OpenCode Go
//
//  The values the settings sheet edits, persisted in UserDefaults and read by the
//  dashboard as they change.
//

import Foundation
import Observation

@Observable
final class AppSettings {
    static let shared = AppSettings()

    static let refreshChoices = [5, 10, 30]
    static let logSizeChoices = [5, 10, 20]
    static let amberRange = 50...90
    static let redRange = 85...100

    private(set) var refreshInterval: Int
    private(set) var amberThreshold: Int
    private(set) var redThreshold: Int
    private(set) var usesUTC: Bool
    private(set) var showLogs: Bool
    private(set) var logSize: Int
    private(set) var hasSeenWalkthrough: Bool
    private(set) var compactLayout: Bool

    private enum Key {
        static let refreshInterval = "SettingsRefreshInterval.v1"
        static let amber = "SettingsAmberThreshold.v1"
        static let red = "SettingsRedThreshold.v1"
        static let utc = "SettingsUsesUTC.v1"
        static let logs = "SettingsShowLogs.v1"
        static let logSize = "SettingsLogSize.v1"
        static let walkthrough = "SettingsHasSeenWalkthrough.v1"
        static let compact = "SettingsCompactLayout.v1"
    }

    private init() {
        let defaults = UserDefaults.standard

        let storedInterval = defaults.object(forKey: Key.refreshInterval) as? Int ?? 10
        refreshInterval = Self.refreshChoices.contains(storedInterval) ? storedInterval : 10

        let storedAmber = defaults.object(forKey: Key.amber) as? Int ?? 75
        let storedRed = defaults.object(forKey: Key.red) as? Int ?? 90
        let amber = min(max(storedAmber, 50), 90)
        let red = min(max(storedRed, 85), 100)
        amberThreshold = amber >= red ? max(50, red - 1) : amber
        redThreshold = red
        usesUTC = defaults.object(forKey: Key.utc) as? Bool ?? true
        showLogs = defaults.object(forKey: Key.logs) as? Bool ?? true
        let storedLogSize = defaults.object(forKey: Key.logSize) as? Int ?? 10
        logSize = Self.logSizeChoices.contains(storedLogSize) ? storedLogSize : 10
        hasSeenWalkthrough = defaults.object(forKey: Key.walkthrough) as? Bool ?? false
        compactLayout = defaults.object(forKey: Key.compact) as? Bool ?? false
    }

    // MARK: - Refresh

    func setRefreshInterval(_ seconds: Int) {
        guard Self.refreshChoices.contains(seconds), seconds != refreshInterval else { return }
        refreshInterval = seconds
        UserDefaults.standard.set(seconds, forKey: Key.refreshInterval)
    }

    // MARK: - Thresholds, amber always below red

    var canLowerAmber: Bool {
        amberThreshold > 50
    }

    var canRaiseAmber: Bool {
        amberThreshold < min(90, redThreshold - 1)
    }

    var canLowerRed: Bool {
        redThreshold > max(85, amberThreshold + 1)
    }

    var canRaiseRed: Bool {
        redThreshold < 100
    }

    func stepAmber(by delta: Int) {
        let upper = max(50, min(90, redThreshold - 1))
        let next = min(max(amberThreshold + delta, 50), upper)
        guard next != amberThreshold else { return }
        amberThreshold = next
        UserDefaults.standard.set(next, forKey: Key.amber)
    }

    func stepRed(by delta: Int) {
        let lower = min(100, max(85, amberThreshold + 1))
        let next = min(max(redThreshold + delta, lower), 100)
        guard next != redThreshold else { return }
        redThreshold = next
        UserDefaults.standard.set(next, forKey: Key.red)
    }

    // MARK: - Reset times

    func setUsesUTC(_ value: Bool) {
        guard value != usesUTC else { return }
        usesUTC = value
        UserDefaults.standard.set(value, forKey: Key.utc)
    }

    // MARK: - Logs

    func setShowLogs(_ value: Bool) {
        guard value != showLogs else { return }
        showLogs = value
        UserDefaults.standard.set(value, forKey: Key.logs)
    }

    // MARK: - Log size

    func setLogSize(_ value: Int) {
        guard Self.logSizeChoices.contains(value), value != logSize else { return }
        logSize = value
        UserDefaults.standard.set(value, forKey: Key.logSize)
    }

    // MARK: - Layout

    func setCompactLayout(_ value: Bool) {
        guard value != compactLayout else { return }
        compactLayout = value
        UserDefaults.standard.set(value, forKey: Key.compact)
    }

    // MARK: - Walkthrough

    func setHasSeenWalkthrough(_ value: Bool) {
        guard value != hasSeenWalkthrough else { return }
        hasSeenWalkthrough = value
        UserDefaults.standard.set(value, forKey: Key.walkthrough)
    }

    // MARK: - Reset

    /// Puts every setting back to its default. Saved keys, their cached numbers
    /// and the logs themselves are not touched.
    func resetToDefaults() {
        refreshInterval = 10
        amberThreshold = 75
        redThreshold = 90
        usesUTC = true
        showLogs = true
        logSize = 10

        let defaults = UserDefaults.standard
        defaults.set(10, forKey: Key.refreshInterval)
        defaults.set(75, forKey: Key.amber)
        defaults.set(90, forKey: Key.red)
        defaults.set(true, forKey: Key.utc)
        defaults.set(true, forKey: Key.logs)
        defaults.set(10, forKey: Key.logSize)
    }
}