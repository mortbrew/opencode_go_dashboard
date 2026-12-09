//
//  UsageViewModel.swift
//  OpenCode Go
//
//  Polls usage every 10 seconds while the screen is visible, keeps the last good
//  numbers of every saved key, and exposes the state the screen draws.
//

import Foundation
import Observation

@Observable
final class UsageViewModel {
    /// The key the app's key entry writes; also the first saved account.
    static let primaryKeyName = "OPENCODE_API_KEY"
    static let accountLimit = 5
    /// How many high-water marks each window keeps.
    static let peakHistoryLimit = 5

    private static let accountsKey = "APIKeyAccounts.v1"
    private static let activeAccountKey = "ActiveAPIKeyAccountID.v1"
    private static let cacheKeyPrefix = "UsageCache.v1"

    private(set) var usage: UsageResponse?
    private(set) var lastUpdated: Date?
    private(set) var error: UsageError?
    private(set) var isRefreshing = false
    /// When the next fetch is due, for the footer's countdown.
    private(set) var nextRefresh: Date?
    /// How long the last fetch took, once an attempt has finished.
    private(set) var lastFetchDuration: TimeInterval?
    /// True while the footer's pause has stopped the poll.
    private(set) var isPaused = false
    /// The countdown as it stood when pause was tapped, so it stays frozen.
    private(set) var pausedRemaining: TimeInterval?
    private(set) var rateLimitEvents: [RateLimitEvent] = []
    private(set) var refreshFailures: [RefreshFailure] = []
    private(set) var accounts: [APIKeyAccount] = []
    private(set) var activeAccountID: UUID?
    /// Each window's high-water mark since its last reset.
    private(set) var peaks: [UsagePeriod: UsagePeak] = [:]
    /// A short history of each window's marks, newest first.
    private(set) var peakHistory: [UsagePeriod: [UsagePeakMark]] = [:]

    @ObservationIgnored private let service = UsageService()
    @ObservationIgnored private var pollTask: Task<Void, Never>?
    /// Bumped when the active key changes, so a late response for the old key is dropped.
    @ObservationIgnored private var requestGeneration = 0
    /// The last logged failure, cleared by a success so a repeated failure is one entry.
    @ObservationIgnored private var lastFailureReason: String?

    init() {
        loadAccounts()
        loadCache()
        rateLimitEvents = RateLimitStore.load()
        refreshFailures = RefreshFailureStore.load()
        lastFailureReason = refreshFailures.first?.reason
    }

    // MARK: - Derived state

    /// An error that replaces the dashboard: no key, bad key, no subscription.
    var blockingError: UsageError? {
        guard let error else { return nil }
        if error.isBlocking { return error }
        return usage == nil ? error : nil
    }

    /// Shown above the numbers when a refresh failed but older numbers are on screen.
    var staleNote: String? {
        guard usage != nil, blockingError == nil, let error else { return nil }
        switch error {
        case .offline: return "offline, showing last update"
        default: return "couldn't refresh, showing last update"
        }
    }

    var isLive: Bool {
        error == nil
    }

    /// True while the last refresh failed for want of a connection.
    var isOfflineError: Bool {
        guard let error else { return false }
        if case .offline = error { return true }
        return false
    }

    var connectionLabel: String {
        if isPaused { return "paused" }
        guard let error else { return usage == nil ? "connecting" : "live" }
        switch error {
        case .offline: return "offline"
        case .missingKey, .unauthorized, .notEntitled: return "key issue"
        default: return "issue"
        }
    }

    /// The note the screen shows while a key's first numbers are on their way.
    /// A key that already has numbers never shows it, and a failure replaces it
    /// with its own error state.
    var readingNote: String? {
        guard activeAccount != nil else { return nil }
        guard usage == nil, error == nil else { return nil }
        return "reading usage…"
    }

    var activeAccount: APIKeyAccount? {
        guard let activeAccountID else { return nil }
        return accounts.first { $0.id == activeAccountID }
    }

    /// The saved order of the three windows for the active key, with any window
    /// missing from it appended in the default order.
    var windowOrder: [UsagePeriod] {
        var order: [UsagePeriod] = []
        for rawValue in activeAccount?.windowOrder ?? [] {
            guard let period = UsagePeriod(rawValue: rawValue), !order.contains(period) else { continue }
            order.append(period)
        }
        for period in UsagePeriod.allCases where !order.contains(period) {
            order.append(period)
        }
        return order
    }

    /// Moves a window to where another one sits, saving the order for this key.
    @MainActor
    func moveWindow(_ moving: UsagePeriod, to target: UsagePeriod) {
        var order = windowOrder
        guard let from = order.firstIndex(of: moving),
              let to = order.firstIndex(of: target),
              from != to else { return }

        order.remove(at: from)
        order.insert(moving, at: min(to, order.count))

        guard let activeAccountID,
              let index = accounts.firstIndex(where: { $0.id == activeAccountID }) else { return }

        accounts[index].windowOrder = order.map { $0.rawValue }
        saveAccounts()
    }

    // MARK: - Accounts

    /// Switches the active key and shows that key's last numbers right away.
    @MainActor
    func selectAccount(_ id: UUID) {
        guard id != activeAccountID, accounts.contains(where: { $0.id == id }) else { return }

        activeAccountID = id
        saveActiveAccountID()
        requestGeneration += 1
        isRefreshing = false
        error = nil
        usage = nil
        lastUpdated = nil
        loadCache()

        Task { await refresh() }
    }

    /// Saves a new key in the keychain and makes it the active one.
    @DiscardableResult
    @MainActor
    func addAccount(label: String, value: String) -> Bool {
        guard accounts.count < Self.accountLimit else { return false }

        let key = value.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !key.isEmpty else { return false }

        let trimmedLabel = label.trimmingCharacters(in: .whitespacesAndNewlines)
        let account = APIKeyAccount(
            label: trimmedLabel.isEmpty ? "key \(accounts.count + 1)" : trimmedLabel,
            keyName: "OPENCODE_API_KEY_" + String(UUID().uuidString.prefix(8))
        )
        guard ApiKeyManager.shared.set(key: account.keyName, value: key) else { return false }

        accounts.append(account)
        saveAccounts()
        selectAccount(account.id)
        return true
    }

    /// Checks a key with one request, for the first-key sheet, without
    /// touching the active key or the dashboard's state.
    @MainActor
    func checkKey(_ key: String) async -> UsageError? {
        let trimmed = key.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return .missingKey }

        do {
            _ = try await service.fetch(apiKey: trimmed)
            return nil
        } catch is CancellationError {
            return nil
        } catch let usageError as UsageError {
            return usageError
        } catch {
            return .transport(error.localizedDescription)
        }
    }

    /// Saves a new short label for the active key. The key menu and the about
    /// sheet read it from this account, so they update right away.
    @MainActor
    func renameActiveAccount(label: String) {
        guard let activeAccountID else { return }
        renameAccount(activeAccountID, label: label)
    }

    /// Saves a new short label for one saved key.
    @MainActor
    func renameAccount(_ id: UUID, label: String) {
        guard let index = accounts.firstIndex(where: { $0.id == id }) else { return }

        let trimmed = label.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, accounts[index].label != trimmed else { return }

        accounts[index].label = trimmed
        saveAccounts()
    }

    /// Removes the active key from the keychain and its cached numbers, then falls
    /// back to another saved key — or to the explanatory screen when none is left.
    @MainActor
    func removeActiveAccount() {
        guard let account = activeAccount else { return }

        ApiKeyManager.shared.remove(key: account.keyName)
        UserDefaults.standard.removeObject(forKey: cacheKey(for: account.id))

        accounts.removeAll { $0.id == account.id }
        saveAccounts()

        activeAccountID = accounts.first?.id
        saveActiveAccountID()
        requestGeneration += 1
        isRefreshing = false
        error = nil
        usage = nil
        lastUpdated = nil
        loadCache()

        if activeAccount == nil {
            error = .missingKey
        } else {
            Task { await refresh() }
        }
    }

    private func loadAccounts() {
        let defaults = UserDefaults.standard

        if let data = defaults.data(forKey: Self.accountsKey),
           let saved = try? JSONDecoder().decode([APIKeyAccount].self, from: data) {
            accounts = saved
        }

        // The key the app is given always has an account to belong to.
        if accounts.isEmpty, ApiKeyManager.shared.has(key: Self.primaryKeyName) {
            accounts = [APIKeyAccount(label: "personal", keyName: Self.primaryKeyName)]
            saveAccounts()
        }

        if let raw = defaults.string(forKey: Self.activeAccountKey),
           let id = UUID(uuidString: raw),
           accounts.contains(where: { $0.id == id }) {
            activeAccountID = id
        } else {
            activeAccountID = accounts.first?.id
        }
        saveActiveAccountID()
    }

    /// Brings the app's main key back into the list after every key was removed.
    @MainActor
    private func restorePrimaryAccountIfPossible() {
        guard accounts.isEmpty else { return }

        guard let stored = ApiKeyManager.shared.get(key: Self.primaryKeyName),
              !stored.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            return
        }

        let primary = APIKeyAccount(label: "personal", keyName: Self.primaryKeyName)
        accounts = [primary]
        activeAccountID = primary.id
        saveAccounts()
        saveActiveAccountID()
    }

    private func saveAccounts() {
        guard let data = try? JSONEncoder().encode(accounts) else { return }
        UserDefaults.standard.set(data, forKey: Self.accountsKey)
    }

    private func saveActiveAccountID() {
        let defaults = UserDefaults.standard
        if let activeAccountID {
            defaults.set(activeAccountID.uuidString, forKey: Self.activeAccountKey)
        } else {
            defaults.removeObject(forKey: Self.activeAccountKey)
        }
    }

    // MARK: - Polling

    /// Refresh now and restart the 10 second poll. Safe to call repeatedly.
    @MainActor
    func activate() {
        guard !isPaused else { return }
        endPolling()
        beginPolling()
    }

    /// Stops the poll and freezes the next-refresh countdown.
    @MainActor
    func pausePolling() {
        guard !isPaused else { return }

        pausedRemaining = nextRefresh.map { max($0.timeIntervalSince(Date()), 0) }
        isPaused = true
        endPolling()
    }

    /// Back to live: refresh now and restart the poll.
    @MainActor
    func resumePolling() {
        guard isPaused else { return }

        isPaused = false
        pausedRemaining = nil
        activate()
    }

    @MainActor
    func beginPolling() {
        guard pollTask == nil else { return }
        nextRefresh = Date().addingTimeInterval(TimeInterval(AppSettings.shared.refreshInterval))

        pollTask = Task { [weak self] in
            await self?.refresh()
            while !Task.isCancelled {
                do {
                    try await Task.sleep(for: .seconds(AppSettings.shared.refreshInterval))
                } catch {
                    return
                }
                await self?.refresh()
            }
        }
    }

    @MainActor
    func endPolling() {
        pollTask?.cancel()
        pollTask = nil
    }

    // MARK: - Fetching

    @MainActor
    func refresh() async {
        if accounts.isEmpty {
            restorePrimaryAccountIfPossible()
        }
        let generation = requestGeneration

        guard let account = activeAccount,
              let stored = ApiKeyManager.shared.get(key: account.keyName) else {
            error = .missingKey
            return
        }
        let key = stored.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !key.isEmpty else {
            error = .missingKey
            return
        }

        isRefreshing = true
        defer {
            if generation == requestGeneration {
                isRefreshing = false
                // Every attempt, successful or failed, schedules the next fetch.
                nextRefresh = Date().addingTimeInterval(TimeInterval(AppSettings.shared.refreshInterval))
            }
        }

        let requestStarted = Date()

        do {
            let response = try await service.fetch(apiKey: key)
            lastFetchDuration = Date().timeIntervalSince(requestStarted)
            guard generation == requestGeneration else { return }

            let previous = usage?.usage
            let now = Date()
            usage = response
            lastUpdated = now
            error = nil
            updatePeaks(for: response.usage)
            saveCache()
            recordRateLimits(from: previous, to: response.usage, at: now)
            rememberPercent(of: response.usage.monthly)
            lastFailureReason = nil
        } catch is CancellationError {
            return
        } catch let usageError as UsageError {
            lastFetchDuration = Date().timeIntervalSince(requestStarted)
            guard generation == requestGeneration else { return }
            error = usageError
            recordFailure(usageError.failureReason, at: Date())
        } catch {
            lastFetchDuration = Date().timeIntervalSince(requestStarted)
            guard generation == requestGeneration else { return }
            error = .transport(error.localizedDescription)
            recordFailure("request failed", at: Date())
        }
    }

    /// How many limits this window has had in the last 24 hours.
    func limitCount(for period: UsagePeriod, now: Date = Date()) -> Int {
        let dayAgo = now.addingTimeInterval(-86_400)
        return rateLimitEvents.filter { $0.period == period && $0.occurredAt >= dayAgo }.count
    }

    /// Keeps the active key's monthly percent for the menu.
    @MainActor
    private func rememberPercent(of limit: UsageLimit) {
        guard let activeAccountID,
              let index = accounts.firstIndex(where: { $0.id == activeAccountID }) else { return }

        let percent = limit.roundedPercent
        guard accounts[index].lastPercent != percent else { return }
        accounts[index].lastPercent = percent
        saveAccounts()
    }

    // MARK: - Peaks

    /// Keeps the highest percent each window reached since its reset. A different
    /// reset time means the window rolled over, so its mark starts again from now.
    /// Every mark that beats the stored one is also kept in a short history.
    @MainActor
    private func updatePeaks(for windows: UsageWindows) {
        var updated = peaks
        var history = peakHistory
        var didRecord = false
        let reachedAt = Date()

        for period in UsagePeriod.allCases {
            let limit = windows[period]
            let percent = limit.roundedPercent

            let beatsStoredPeak: Bool
            if let peak = peaks[period], peak.resetsAt == limit.resetsAt {
                beatsStoredPeak = percent > peak.percent
            } else {
                // A fresh window: its mark starts here.
                beatsStoredPeak = true
            }

            guard beatsStoredPeak else { continue }

            updated[period] = UsagePeak(percent: percent, resetsAt: limit.resetsAt)

            var marks = history[period] ?? []
            marks.insert(
                UsagePeakMark(percent: percent, reachedAt: reachedAt, resetsAt: limit.resetsAt),
                at: 0
            )
            history[period] = Array(marks.prefix(Self.peakHistoryLimit))
            didRecord = true
        }

        if updated != peaks {
            peaks = updated
        }
        if didRecord {
            peakHistory = history
        }
    }

    // MARK: - Rate limit log

    /// Logs every window that flipped to rate-limited since the last reading, so a
    /// limit that stays on is one entry, not one per refresh. The previous reading
    /// comes from the cache after a relaunch, which keeps that true across launches.
    @MainActor
    private func recordRateLimits(from previous: UsageWindows?, to current: UsageWindows, at now: Date) {
        var didChange = false

        for period in UsagePeriod.allCases {
            let isLimited = current[period].isRateLimited
            let wasLimited = previous?[period].isRateLimited ?? false

            if isLimited, !wasLimited {
                let event = RateLimitEvent(period: period, occurredAt: now, percent: current[period].percent)
                rateLimitEvents.insert(event, at: 0)
                didChange = true
            } else if !isLimited, wasLimited {
                // The window came back: close the stretch it just left.
                if let index = rateLimitEvents.firstIndex(where: { $0.period == period && $0.endedAt == nil }) {
                    rateLimitEvents[index].endedAt = now
                    didChange = true
                }
            }
        }

        guard didChange else { return }

        rateLimitEvents = Array(rateLimitEvents.prefix(AppSettings.shared.logSize))
        RateLimitStore.save(rateLimitEvents)
    }

    @MainActor
    func clearRateLimitLog() {
        rateLimitEvents = []
        RateLimitStore.clear()
    }

    // MARK: - Failed refresh log

    /// Records a failed refresh, newest first, without adding the same failure again
    /// while it keeps repeating.
    @MainActor
    private func recordFailure(_ reason: String, at now: Date) {
        guard reason != lastFailureReason else { return }

        lastFailureReason = reason
        refreshFailures.insert(RefreshFailure(occurredAt: now, reason: reason), at: 0)
        refreshFailures = Array(refreshFailures.prefix(AppSettings.shared.logSize))
        RefreshFailureStore.save(refreshFailures)
    }

    @MainActor
    func clearFailureLog() {
        refreshFailures = []
        lastFailureReason = nil
        RefreshFailureStore.clear()
    }

    /// Trims both logs to the size chosen in settings, keeping the newest entries.
    @MainActor
    func applyLogSize() {
        let limit = AppSettings.shared.logSize

        if rateLimitEvents.count > limit {
            rateLimitEvents = Array(rateLimitEvents.prefix(limit))
            RateLimitStore.save(rateLimitEvents)
        }

        if refreshFailures.count > limit {
            refreshFailures = Array(refreshFailures.prefix(limit))
            RefreshFailureStore.save(refreshFailures)
        }
    }

    // MARK: - Settings support

    /// The active key as the settings sheet shows it: "oc_sk_••••3f9a".
    var maskedKey: String {
        guard let account = activeAccount,
              let stored = ApiKeyManager.shared.get(key: account.keyName),
              !stored.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            return "no key"
        }
        return APIKeyAccount.mask(stored)
    }

    /// The plain-text snapshot the settings sheet puts on the clipboard.
    var usageSummary: String {
        var lines = ["OpenCode Go", "key: \(activeAccount?.label ?? "no key")"]

        if let usage {
            for period in UsagePeriod.allCases {
                let limit = usage.usage[period]
                lines.append(
                    "\(period.title): \(limit.roundedPercent)% · \(limit.statusLabel) · \(limit.resetStamp(useUTC: AppSettings.shared.usesUTC))"
                )
            }
        } else {
            lines.append("no usage yet")
        }

        if let lastUpdated {
            lines.append("updated: \(lastUpdated.formatted(date: .omitted, time: .standard))")
        } else {
            lines.append("updated: no update yet")
        }

        return lines.joined(separator: "\n")
    }

    struct KeyTestResult: Equatable {
        let text: String
        let isError: Bool
    }

    /// Runs one request with the active key, for the settings sheet's test button.
    @MainActor
    func testActiveKey() async -> KeyTestResult {
        guard let account = activeAccount,
              let stored = ApiKeyManager.shared.get(key: account.keyName) else {
            return KeyTestResult(text: "no key · add one first", isError: true)
        }
        let key = stored.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !key.isEmpty else {
            return KeyTestResult(text: "no key · add one first", isError: true)
        }

        do {
            let response = try await service.fetch(apiKey: key)
            let windows = response.usage
            return KeyTestResult(
                text: "ok · 200 · rolling \(windows.rolling.roundedPercent)% · weekly \(windows.weekly.roundedPercent)% · monthly \(windows.monthly.roundedPercent)%",
                isError: false
            )
        } catch is CancellationError {
            return KeyTestResult(text: "cancelled", isError: true)
        } catch let usageError as UsageError {
            return KeyTestResult(text: usageError.testDescription, isError: true)
        } catch {
            return KeyTestResult(text: "failed · \(error.localizedDescription)", isError: true)
        }
    }

    // MARK: - Cache

    private struct CachedUsage: Codable {
        let usage: UsageResponse
        let savedAt: Date
        /// The peaks keyed by period raw value; missing in caches from older builds.
        var peaks: [String: UsagePeak]?
        /// The mark history keyed by period raw value; missing in older builds.
        var peakHistory: [String: [UsagePeakMark]]?
    }

    private func cacheKey(for id: UUID) -> String {
        "\(Self.cacheKeyPrefix).\(id.uuidString)"
    }

    /// When a key's cached numbers were last saved, for the key manager's rows.
    func lastReading(for id: UUID) -> Date? {
        guard let data = UserDefaults.standard.data(forKey: cacheKey(for: id)),
              let cached = try? JSONDecoder().decode(CachedUsage.self, from: data) else {
            return nil
        }
        return cached.savedAt
    }

    private func loadCache() {
        guard let activeAccountID,
              let data = UserDefaults.standard.data(forKey: cacheKey(for: activeAccountID)),
              let cached = try? JSONDecoder().decode(CachedUsage.self, from: data) else {
            peaks = [:]
            peakHistory = [:]
            return
        }
        usage = cached.usage
        lastUpdated = cached.savedAt
        peaks = Self.decodePeaks(cached.peaks)
        peakHistory = Self.decodePeakHistory(cached.peakHistory)
    }

    private func saveCache() {
        guard let activeAccountID, let usage else { return }

        var storedPeaks: [String: UsagePeak] = [:]
        for (period, peak) in peaks {
            storedPeaks[period.rawValue] = peak
        }

        var storedHistory: [String: [UsagePeakMark]] = [:]
        for (period, marks) in peakHistory {
            storedHistory[period.rawValue] = marks
        }

        let cached = CachedUsage(
            usage: usage,
            savedAt: lastUpdated ?? Date(),
            peaks: storedPeaks,
            peakHistory: storedHistory
        )
        guard let data = try? JSONEncoder().encode(cached) else { return }
        UserDefaults.standard.set(data, forKey: cacheKey(for: activeAccountID))
    }

    private static func decodePeaks(_ stored: [String: UsagePeak]?) -> [UsagePeriod: UsagePeak] {
        guard let stored else { return [:] }

        var decoded: [UsagePeriod: UsagePeak] = [:]
        for (rawValue, peak) in stored {
            guard let period = UsagePeriod(rawValue: rawValue) else { continue }
            decoded[period] = peak
        }
        return decoded
    }

    private static func decodePeakHistory(_ stored: [String: [UsagePeakMark]]?) -> [UsagePeriod: [UsagePeakMark]] {
        guard let stored else { return [:] }

        var decoded: [UsagePeriod: [UsagePeakMark]] = [:]
        for (rawValue, marks) in stored {
            guard let period = UsagePeriod(rawValue: rawValue) else { continue }
            decoded[period] = marks
        }
        return decoded
    }
}
