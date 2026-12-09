//
//  ContentView.swift
//  OpenCode Go
//

import SwiftUI
import UniformTypeIdentifiers

struct ContentView: View {
    @Environment(\.scenePhase) private var scenePhase
    @State private var model = UsageViewModel()
    @State private var isShowingAddKey = false
    @State private var isShowingSettings = false
    @State private var isShowingResets = false
    @State private var isShowingPeaks = false
    @State private var isShowingToday = false
    @State private var isShowingWeek = false
    @State private var isShowingHours = false
    @State private var isShowingMonth = false
    @State private var isShowingYear = false
    @State private var isShowingQuarter = false
    @State private var isShowingCompare = false
    @State private var isShowingNotes = false
    @State private var isShowingWeekday = false
    @State private var isShowingHour = false
    @State private var isShowingWindows = false
    @State private var isShowingCompareKeys = false
    @State private var isShowingStreaks = false
    @State private var isShowingHeatmap = false
    @State private var isShowingWeekdayTime = false
    @State private var isShowingWeekdayWeeks = false
    @State private var isShowingWeekCompare = false
    @State private var isShowingWalkthrough = false
    @State private var dragging: UsagePeriod?
    @State private var selectedPeriod: UsagePeriod?

    var body: some View {
        ZStack {
            Theme.background.ignoresSafeArea()

            VStack(spacing: 0) {
                header

                Rectangle()
                    .fill(Theme.hairline)
                    .frame(height: 1)

                content
            }
        }
        .preferredColorScheme(.dark)
        .task { await model.activate() }
        .onDisappear { Task { await model.endPolling() } }
        .onChange(of: scenePhase) { _, phase in
            Task {
                if phase == .active {
                    await model.activate()
                } else {
                    await model.endPolling()
                }
            }
        }
        .sheet(isPresented: $isShowingSettings) {
            SettingsView(model: model)
        }
        .sheet(isPresented: $isShowingAddKey) {
            AddKeyView(model: model)
        }
        .sheet(isPresented: $isShowingResets) {
            if let usage = model.usage {
                ResetsBoardView(windows: usage.usage, peaks: model.peaks, order: model.windowOrder)
            } else {
                Text("waiting for usage…")
                    .font(.mono(12))
                    .foregroundStyle(Theme.muted)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .background(Theme.background.ignoresSafeArea())
            }
        }
        .sheet(item: $selectedPeriod) { period in
            if let limit = model.usage?.usage[period] {
                WindowDetailView(
                    period: period,
                    limit: limit,
                    peak: model.peaks[period],
                    events: model.rateLimitEvents.filter { $0.period == period },
                    lastUpdated: model.lastUpdated
                )
            } else {
                Text("waiting for usage…")
                    .font(.mono(12))
                    .foregroundStyle(Theme.muted)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .background(Theme.background.ignoresSafeArea())
            }
        }
        .sheet(isPresented: $isShowingWeek) {
            WeekView(
                events: model.rateLimitEvents,
                marks: model.peakHistory,
                order: model.windowOrder
            )
        }
        .sheet(isPresented: $isShowingToday) {
            if let usage = model.usage {
                TodayView(
                    windows: usage.usage,
                    lastUpdated: model.lastUpdated,
                    events: model.rateLimitEvents,
                    marks: model.peakHistory,
                    order: model.windowOrder
                )
            } else {
                Text("waiting for usage…")
                    .font(.mono(12))
                    .foregroundStyle(Theme.muted)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .background(Theme.background.ignoresSafeArea())
            }
        }
        .sheet(isPresented: $isShowingHours) {
            HoursView(events: model.rateLimitEvents, lastUpdated: model.lastUpdated)
        }
        .sheet(isPresented: $isShowingMonth) {
            MonthView(
                events: model.rateLimitEvents,
                marks: model.peakHistory,
                order: model.windowOrder
            )
        }
        .sheet(isPresented: $isShowingYear) {
            YearView(
                events: model.rateLimitEvents,
                marks: model.peakHistory,
                order: model.windowOrder
            )
        }
        .sheet(isPresented: $isShowingQuarter) {
            QuarterView(
                events: model.rateLimitEvents,
                marks: model.peakHistory,
                order: model.windowOrder
            )
        }
        .sheet(isPresented: $isShowingCompare) {
            CompareView(
                events: model.rateLimitEvents,
                marks: model.peakHistory,
                order: model.windowOrder
            )
        }
        .sheet(isPresented: $isShowingNotes) {
            NotesView(events: model.rateLimitEvents) {
                Task { await model.clearRateLimitLog() }
            }
        }
        .sheet(isPresented: $isShowingHour) {
            HourView(events: model.rateLimitEvents)
        }
        .sheet(isPresented: $isShowingWeekday) {
            WeekdayView(events: model.rateLimitEvents, lastUpdated: model.lastUpdated)
        }
        .sheet(isPresented: $isShowingStreaks) {
            StreaksView(events: model.rateLimitEvents)
        }
        .sheet(isPresented: $isShowingHeatmap) {
            HeatmapView(events: model.rateLimitEvents)
        }
        .sheet(isPresented: $isShowingWeekdayTime) {
            WeekdayTimeView(events: model.rateLimitEvents, lastUpdated: model.lastUpdated)
        }
        .sheet(isPresented: $isShowingWeekdayWeeks) {
            WeekdayWeeksView(events: model.rateLimitEvents, lastUpdated: model.lastUpdated)
        }
        .sheet(isPresented: $isShowingWeekCompare) {
            WeekCompareView(events: model.rateLimitEvents)
        }
        .sheet(isPresented: $isShowingWindows) {
            WindowsView(events: model.rateLimitEvents, order: model.windowOrder)
        }
        .sheet(isPresented: $isShowingCompareKeys) {
            CompareKeysView(
                accounts: model.accounts,
                activeID: model.activeAccountID,
                lastRead: { model.lastReading(for: $0) }
            )
        }
        .sheet(isPresented: $isShowingPeaks) {
            PeaksView(marks: model.peakHistory, order: model.windowOrder)
        }
        .sheet(isPresented: $isShowingWalkthrough) {
            WalkthroughView {
                AppSettings.shared.setHasSeenWalkthrough(true)
                isShowingWalkthrough = false
            }
        }
        .onAppear {
            presentWalkthroughIfNeeded()
        }
        .onChange(of: AppSettings.shared.refreshInterval) { _, _ in
            Task { await model.activate() }
        }
    }

    private func beginDrag(for period: UsagePeriod) {
        dragging = period

        Task { @MainActor in
            try? await Task.sleep(for: .seconds(10))
            if dragging == period {
                dragging = nil
            }
        }
    }

    private func presentWalkthroughIfNeeded() {
        guard !AppSettings.shared.hasSeenWalkthrough else { return }
        guard model.accounts.isEmpty else { return }
        isShowingWalkthrough = true
    }

    // MARK: - Header

    private var header: some View {
        HStack(spacing: 8) {
            (
                Text(">").foregroundStyle(Theme.green)
                + Text(" opencode").foregroundStyle(Theme.text)
                + Text(" go").foregroundStyle(Theme.green)
            )
            .font(.mono(15, .semibold))

            Spacer(minLength: 8)

            if model.isRefreshing {
                ProgressView()
                    .controlSize(.mini)
                    .tint(Theme.muted)
            }

            Button {
                AppSettings.shared.setCompactLayout(!AppSettings.shared.compactLayout)
            } label: {
                Image(systemName: AppSettings.shared.compactLayout ? "rectangle.grid.1x2" : "list.bullet")
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(Theme.muted)
                    .frame(width: 24, height: 24)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(
                AppSettings.shared.compactLayout ? "show gauge cards" : "show compact list"
            )

            Button {
                isShowingSettings = true
            } label: {
                Image(systemName: "gearshape")
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(Theme.muted)
                    .frame(width: 24, height: 24)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)

            if let monthly = model.usage?.usage.monthly {
                Text("\(monthly.roundedPercent)%")
                    .font(.mono(12, .semibold))
                    .foregroundStyle(
                        UsageTint.color(percent: monthly.clampedPercent, isRateLimited: monthly.isRateLimited)
                    )
                    .opacity(model.error == nil ? 1 : 0.5)
            }

            accountMenu
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
    }

    private var accountMenu: some View {
        Menu {
            ForEach(model.accounts) { account in
                Button {
                    Task { await model.selectAccount(account.id) }
                } label: {
                    if account.id == model.activeAccountID {
                        Label(menuTitle(for: account), systemImage: "checkmark")
                    } else {
                        Text(menuTitle(for: account))
                    }
                }
            }

            if !model.accounts.isEmpty {
                Divider()
            }

            if model.accounts.count < UsageViewModel.accountLimit {
                Button("add key…") {
                    isShowingAddKey = true
                }
            }

            if model.activeAccount != nil {
                Button("remove this key", role: .destructive) {
                    Task { await model.removeActiveAccount() }
                }
            }
        } label: {
            statusPill
        }
    }

    private var statusPill: some View {
        HStack(spacing: 5) {
            Circle()
                .fill(statusColor)
                .frame(width: 6, height: 6)
                .shadow(color: statusColor.opacity(0.7), radius: 4)

            Text(model.connectionLabel)
                .font(.mono(10, .medium))
                .foregroundStyle(Theme.muted)

            Image(systemName: "chevron.down")
                .font(.system(size: 8, weight: .semibold))
                .foregroundStyle(Theme.muted)
        }
        .contentShape(Rectangle())
    }

    private func menuTitle(for account: APIKeyAccount) -> String {
        if let percent = account.lastPercent {
            return "\(account.label) · \(percent)%"
        }
        return account.label
    }

    private var statusColor: Color {
        switch model.connectionLabel {
        case "live": return Theme.green
        case "offline": return Theme.amber
        case "connecting": return Theme.muted
        case "paused": return Theme.muted
        default: return Theme.red
        }
    }

    // MARK: - Content

    @ViewBuilder
    private var content: some View {
        if let blocking = model.blockingError {
            StatusScreenView(
                presentation: blocking.presentation,
                showsAddKey: model.accounts.isEmpty
            ) {
                isShowingAddKey = true
            } onRetry: {
                Task { await model.refresh() }
            }
        } else if let usage = model.usage {
            dashboard(usage)
        } else {
            loading
        }
    }

    private var loading: some View {
        VStack(spacing: 0) {
            Spacer(minLength: 0)

            ProgressView()
                .tint(Theme.green)

            if model.readingNote == nil {
                Text("fetching usage…")
                    .font(.mono(12))
                    .foregroundStyle(Theme.muted)
                    .padding(.top, 12)
            }

            Spacer(minLength: 0)

            if let note = model.readingNote {
                Text(note)
                    .font(.mono(10))
                    .foregroundStyle(Theme.muted)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, 18)
                    .padding(.bottom, 24)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private func dashboard(_ response: UsageResponse) -> some View {
        ScrollView {
            VStack(spacing: 12) {
                if model.staleNote != nil {
                    TimelineView(.periodic(from: .now, by: 1)) { context in
                        staleBanner(now: context.date)
                    }
                }

                if AppSettings.shared.compactLayout {
                    VStack(spacing: 6) {
                        ForEach(model.windowOrder) { period in
                            CompactUsageRow(
                                period: period,
                                limit: response.usage[period],
                                limitCount: model.limitCount(for: period)
                            ) {
                                selectedPeriod = period
                            }
                        }
                    }
                } else {
                    ForEach(model.windowOrder) { period in
                        UsageCardView(
                            period: period,
                            limit: response.usage[period],
                            peak: model.peaks[period]
                        ) {
                            selectedPeriod = period
                        }
                        .onDrag {
                            beginDrag(for: period)
                            return NSItemProvider(object: period.rawValue as NSString)
                        }
                        .onDrop(
                            of: [UTType.text],
                            delegate: WindowDropDelegate(period: period, dragging: $dragging) { moving, target in
                                Task { await model.moveWindow(moving, to: target) }
                            }
                        )
                    }

                    if dragging != nil {
                        Text("drag to reorder")
                            .font(.mono(10))
                            .foregroundStyle(Theme.muted)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(.horizontal, 2)
                    }
                }

                if AppSettings.shared.showLogs {
                    RecentLimitsSection(
                        events: model.rateLimitEvents,
                        limitedPeriods: Set(
                            UsagePeriod.allCases.filter { model.usage?.usage[$0].isRateLimited ?? false }
                        )
                    ) {
                        Task { await model.clearRateLimitLog() }
                    }
                }

                resetsRow

                peaksRow

                todayRow

                weekRow

                hoursRow

                monthRow

                yearRow

                quarterRow

                compareRow

                hourRow

                notesRow

                weekdayRow

                streaksRow

                heatmapRow

                weekdayTimeRow

                weekdayWeeksRow

                weekCompareRow

                windowsRow

                compareKeysRow

                if AppSettings.shared.showLogs {
                    RecentErrorsSection(failures: model.refreshFailures) {
                        Task { await model.clearFailureLog() }
                    }
                }

                footer
            }
            .padding(.horizontal, 16)
            .padding(.top, 14)
            .padding(.bottom, 28)
        }
        .refreshable {
            await model.refresh()
        }
    }

    private func staleBanner(now: Date) -> some View {
        HStack(spacing: 6) {
            Image(systemName: "wifi.slash")
                .font(.system(size: 10, weight: .semibold))
            Text(staleNoteText(now: now))
                .font(.mono(11))
            Spacer(minLength: 0)
        }
        .foregroundStyle(Theme.amber)
        .padding(.horizontal, 10)
        .padding(.vertical, 8)
        .background(Theme.amber.opacity(0.08), in: RoundedRectangle(cornerRadius: 8))
        .overlay(
            RoundedRectangle(cornerRadius: 8)
                .stroke(Theme.amber.opacity(0.25), lineWidth: 1)
        )
    }

    private func staleNoteText(now: Date) -> String {
        guard model.isOfflineError else {
            return "couldn't refresh, showing last update"
        }
        guard let lastUpdated = model.lastUpdated else {
            return "offline, last update"
        }
        return "offline, last update \(RelativeAge.text(from: lastUpdated, to: now))"
    }

    private var resetsRow: some View {
        Button {
            isShowingResets = true
        } label: {
            HStack(spacing: 8) {
                Image(systemName: "calendar.badge.clock")
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(Theme.green)

                Text("resets")
                    .font(.mono(12, .semibold))
                    .foregroundStyle(Theme.text)

                Spacer(minLength: 0)

                Image(systemName: "chevron.right")
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundStyle(Theme.muted)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 12)
            .background(Theme.panel, in: RoundedRectangle(cornerRadius: 12))
            .overlay(
                RoundedRectangle(cornerRadius: 12)
                    .stroke(Theme.hairline, lineWidth: 1)
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private var peaksRow: some View {
        Button {
            isShowingPeaks = true
        } label: {
            HStack(spacing: 8) {
                Image(systemName: "chart.line.uptrend.xyaxis")
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(Theme.green)

                Text("peaks")
                    .font(.mono(12, .semibold))
                    .foregroundStyle(Theme.text)

                Spacer(minLength: 0)

                Image(systemName: "chevron.right")
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundStyle(Theme.muted)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 12)
            .background(Theme.panel, in: RoundedRectangle(cornerRadius: 12))
            .overlay(
                RoundedRectangle(cornerRadius: 12)
                    .stroke(Theme.hairline, lineWidth: 1)
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private var todayRow: some View {
        Button {
            isShowingToday = true
        } label: {
            HStack(spacing: 8) {
                Image(systemName: "calendar")
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(Theme.green)

                Text("today")
                    .font(.mono(12, .semibold))
                    .foregroundStyle(Theme.text)

                Spacer(minLength: 0)

                Image(systemName: "chevron.right")
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundStyle(Theme.muted)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 12)
            .background(Theme.panel, in: RoundedRectangle(cornerRadius: 12))
            .overlay(
                RoundedRectangle(cornerRadius: 12)
                    .stroke(Theme.hairline, lineWidth: 1)
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private var weekRow: some View {
        Button {
            isShowingWeek = true
        } label: {
            HStack(spacing: 8) {
                Image(systemName: "calendar.day.timeline.left")
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(Theme.green)

                Text("week")
                    .font(.mono(12, .semibold))
                    .foregroundStyle(Theme.text)

                Spacer(minLength: 0)

                Image(systemName: "chevron.right")
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundStyle(Theme.muted)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 12)
            .background(Theme.panel, in: RoundedRectangle(cornerRadius: 12))
            .overlay(
                RoundedRectangle(cornerRadius: 12)
                    .stroke(Theme.hairline, lineWidth: 1)
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private var hoursRow: some View {
        Button {
            isShowingHours = true
        } label: {
            HStack(spacing: 8) {
                Image(systemName: "chart.bar.xaxis")
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(Theme.green)

                Text("hours")
                    .font(.mono(12, .semibold))
                    .foregroundStyle(Theme.text)

                Spacer(minLength: 0)

                Image(systemName: "chevron.right")
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundStyle(Theme.muted)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 12)
            .background(Theme.panel, in: RoundedRectangle(cornerRadius: 12))
            .overlay(
                RoundedRectangle(cornerRadius: 12)
                    .stroke(Theme.hairline, lineWidth: 1)
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private var monthRow: some View {
        Button {
            isShowingMonth = true
        } label: {
            HStack(spacing: 8) {
                Image(systemName: "calendar")
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(Theme.green)

                Text("month")
                    .font(.mono(12, .semibold))
                    .foregroundStyle(Theme.text)

                Spacer(minLength: 0)

                Image(systemName: "chevron.right")
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundStyle(Theme.muted)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 12)
            .background(Theme.panel, in: RoundedRectangle(cornerRadius: 12))
            .overlay(
                RoundedRectangle(cornerRadius: 12)
                    .stroke(Theme.hairline, lineWidth: 1)
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private var yearRow: some View {
        Button {
            isShowingYear = true
        } label: {
            HStack(spacing: 8) {
                Image(systemName: "square.grid.2x2")
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(Theme.green)

                Text("year")
                    .font(.mono(12, .semibold))
                    .foregroundStyle(Theme.text)

                Spacer(minLength: 0)

                Image(systemName: "chevron.right")
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundStyle(Theme.muted)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 12)
            .background(Theme.panel, in: RoundedRectangle(cornerRadius: 12))
            .overlay(
                RoundedRectangle(cornerRadius: 12)
                    .stroke(Theme.hairline, lineWidth: 1)
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private var quarterRow: some View {
        Button {
            isShowingQuarter = true
        } label: {
            HStack(spacing: 8) {
                Image(systemName: "square.grid.3x3")
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(Theme.green)

                Text("quarter")
                    .font(.mono(12, .semibold))
                    .foregroundStyle(Theme.text)

                Spacer(minLength: 0)

                Image(systemName: "chevron.right")
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundStyle(Theme.muted)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 12)
            .background(Theme.panel, in: RoundedRectangle(cornerRadius: 12))
            .overlay(
                RoundedRectangle(cornerRadius: 12)
                    .stroke(Theme.hairline, lineWidth: 1)
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private var compareRow: some View {
        Button {
            isShowingCompare = true
        } label: {
            HStack(spacing: 8) {
                Image(systemName: "rectangle.split.3x1")
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(Theme.green)

                Text("compare")
                    .font(.mono(12, .semibold))
                    .foregroundStyle(Theme.text)

                Spacer(minLength: 0)

                Image(systemName: "chevron.right")
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundStyle(Theme.muted)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 12)
            .background(Theme.panel, in: RoundedRectangle(cornerRadius: 12))
            .overlay(
                RoundedRectangle(cornerRadius: 12)
                    .stroke(Theme.hairline, lineWidth: 1)
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private var hourRow: some View {
        Button {
            isShowingHour = true
        } label: {
            HStack(spacing: 8) {
                Image(systemName: "clock")
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(Theme.green)

                Text("hour")
                    .font(.mono(12, .semibold))
                    .foregroundStyle(Theme.text)

                Spacer(minLength: 0)

                Image(systemName: "chevron.right")
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundStyle(Theme.muted)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 12)
            .background(Theme.panel, in: RoundedRectangle(cornerRadius: 12))
            .overlay(
                RoundedRectangle(cornerRadius: 12)
                    .stroke(Theme.hairline, lineWidth: 1)
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private var notesRow: some View {
        Button {
            isShowingNotes = true
        } label: {
            HStack(spacing: 8) {
                Image(systemName: "list.bullet.rectangle")
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(Theme.green)

                Text("notes")
                    .font(.mono(12, .semibold))
                    .foregroundStyle(Theme.text)

                Spacer(minLength: 0)

                Image(systemName: "chevron.right")
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundStyle(Theme.muted)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 12)
            .background(Theme.panel, in: RoundedRectangle(cornerRadius: 12))
            .overlay(
                RoundedRectangle(cornerRadius: 12)
                    .stroke(Theme.hairline, lineWidth: 1)
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private var weekdayRow: some View {
        Button {
            isShowingWeekday = true
        } label: {
            HStack(spacing: 8) {
                Image(systemName: "chart.bar.fill")
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(Theme.green)

                Text("weekday")
                    .font(.mono(12, .semibold))
                    .foregroundStyle(Theme.text)

                Spacer(minLength: 0)

                Image(systemName: "chevron.right")
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundStyle(Theme.muted)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 12)
            .background(Theme.panel, in: RoundedRectangle(cornerRadius: 12))
            .overlay(
                RoundedRectangle(cornerRadius: 12)
                    .stroke(Theme.hairline, lineWidth: 1)
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private var streaksRow: some View {
        Button {
            isShowingStreaks = true
        } label: {
            HStack(spacing: 8) {
                Image(systemName: "link")
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(Theme.green)

                Text("streaks")
                    .font(.mono(12, .semibold))
                    .foregroundStyle(Theme.text)

                Spacer(minLength: 0)

                Image(systemName: "chevron.right")
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundStyle(Theme.muted)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 12)
            .background(Theme.panel, in: RoundedRectangle(cornerRadius: 12))
            .overlay(
                RoundedRectangle(cornerRadius: 12)
                    .stroke(Theme.hairline, lineWidth: 1)
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private var heatmapRow: some View {
        Button {
            isShowingHeatmap = true
        } label: {
            HStack(spacing: 8) {
                Image(systemName: "square.grid.3x3.fill")
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(Theme.green)

                Text("heatmap")
                    .font(.mono(12, .semibold))
                    .foregroundStyle(Theme.text)

                Spacer(minLength: 0)

                Image(systemName: "chevron.right")
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundStyle(Theme.muted)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 12)
            .background(Theme.panel, in: RoundedRectangle(cornerRadius: 12))
            .overlay(
                RoundedRectangle(cornerRadius: 12)
                    .stroke(Theme.hairline, lineWidth: 1)
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private var weekdayTimeRow: some View {
        Button {
            isShowingWeekdayTime = true
        } label: {
            HStack(spacing: 8) {
                Image(systemName: "moon")
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(Theme.green)

                Text("weekday time")
                    .font(.mono(12, .semibold))
                    .foregroundStyle(Theme.text)

                Spacer(minLength: 0)

                Image(systemName: "chevron.right")
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundStyle(Theme.muted)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 12)
            .background(Theme.panel, in: RoundedRectangle(cornerRadius: 12))
            .overlay(
                RoundedRectangle(cornerRadius: 12)
                    .stroke(Theme.hairline, lineWidth: 1)
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private var weekdayWeeksRow: some View {
        Button {
            isShowingWeekdayWeeks = true
        } label: {
            HStack(spacing: 8) {
                Image(systemName: "tablecells")
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(Theme.green)

                Text("weeks")
                    .font(.mono(12, .semibold))
                    .foregroundStyle(Theme.text)

                Spacer(minLength: 0)

                Image(systemName: "chevron.right")
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundStyle(Theme.muted)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 12)
            .background(Theme.panel, in: RoundedRectangle(cornerRadius: 12))
            .overlay(
                RoundedRectangle(cornerRadius: 12)
                    .stroke(Theme.hairline, lineWidth: 1)
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private var weekCompareRow: some View {
        Button {
            isShowingWeekCompare = true
        } label: {
            HStack(spacing: 8) {
                Image(systemName: "rectangle.split.2x1")
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(Theme.green)

                Text("week compare")
                    .font(.mono(12, .semibold))
                    .foregroundStyle(Theme.text)

                Spacer(minLength: 0)

                Image(systemName: "chevron.right")
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundStyle(Theme.muted)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 12)
            .background(Theme.panel, in: RoundedRectangle(cornerRadius: 12))
            .overlay(
                RoundedRectangle(cornerRadius: 12)
                    .stroke(Theme.hairline, lineWidth: 1)
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private var windowsRow: some View {
        Button {
            isShowingWindows = true
        } label: {
            HStack(spacing: 8) {
                Image(systemName: "chart.bar")
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(Theme.green)

                Text("windows")
                    .font(.mono(12, .semibold))
                    .foregroundStyle(Theme.text)

                Spacer(minLength: 0)

                Image(systemName: "chevron.right")
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundStyle(Theme.muted)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 12)
            .background(Theme.panel, in: RoundedRectangle(cornerRadius: 12))
            .overlay(
                RoundedRectangle(cornerRadius: 12)
                    .stroke(Theme.hairline, lineWidth: 1)
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private var compareKeysRow: some View {
        Button {
            isShowingCompareKeys = true
        } label: {
            HStack(spacing: 8) {
                Image(systemName: "key")
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(Theme.green)

                Text("compare keys")
                    .font(.mono(12, .semibold))
                    .foregroundStyle(Theme.text)

                Spacer(minLength: 0)

                Image(systemName: "chevron.right")
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundStyle(Theme.muted)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 12)
            .background(Theme.panel, in: RoundedRectangle(cornerRadius: 12))
            .overlay(
                RoundedRectangle(cornerRadius: 12)
                    .stroke(Theme.hairline, lineWidth: 1)
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private var footer: some View {
        TimelineView(.periodic(from: .now, by: 1)) { context in
            HStack(spacing: 8) {
                Text(updatedText(now: context.date))
                    .font(.mono(10))
                    .foregroundStyle(Theme.muted)

                Spacer(minLength: 0)

                Text("refresh \(AppSettings.shared.refreshInterval)s · \(nextRefreshText(now: context.date))")
                    .font(.mono(10))
                    .foregroundStyle(Theme.muted)

                Button(action: togglePause) {
                    Image(systemName: model.isPaused ? "play.fill" : "pause.fill")
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundStyle(Theme.muted)
                        .frame(width: 22, height: 22)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(model.isPaused ? "resume refreshing" : "pause refreshing")
            }
        }
        .padding(.top, 4)
        .padding(.horizontal, 2)
    }

    private func togglePause() {
        Task {
            if model.isPaused {
                await model.resumePolling()
            } else {
                await model.pausePolling()
            }
        }
    }

    private func nextRefreshText(now: Date) -> String {
        if let frozen = model.pausedRemaining {
            return "next in \(max(0, Int(frozen.rounded(.up))))s"
        }
        guard let nextRefresh = model.nextRefresh else { return "next soon" }
        let seconds = max(0, Int(nextRefresh.timeIntervalSince(now).rounded(.up)))
        return "next in \(seconds)s"
    }

    private func updatedText(now: Date) -> String {
        guard let date = model.lastUpdated else { return "no update yet" }
        let time = date.formatted(date: .omitted, time: .standard)
        return "updated \(time) · \(RelativeAge.text(from: date, to: now))"
    }
}

#Preview {
    ContentView()
}

/// Places a lifted gauge where it is dropped.
struct WindowDropDelegate: DropDelegate {
    let period: UsagePeriod
    @Binding var dragging: UsagePeriod?
    let onMove: (UsagePeriod, UsagePeriod) -> Void

    func dropUpdated(info: DropInfo) -> DropProposal? {
        DropProposal(operation: .move)
    }

    func performDrop(info: DropInfo) -> Bool {
        guard let moving = dragging, moving != period else {
            dragging = nil
            return false
        }

        onMove(moving, period)
        dragging = nil
        return true
    }
}
