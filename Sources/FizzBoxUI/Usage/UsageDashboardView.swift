import FizzBoxCore
import Foundation
import SwiftUI

public struct UsageDashboardView: View {
    public var store: FizzBoxStore
    public var now: Date
    public var isLiveInteractive: Bool
    public var showBackToControls: Bool
    public var onBackToControls: (() -> Void)?
    public var isPinned: Bool?
    public var onTogglePin: (() -> Void)?
    public var onClose: (() -> Void)?

    @State private var selectedProvider: UsageProviderID?
    @State private var compactListMode: Bool
    @State private var shareRange: UsageTimeRange = .month
    @State private var heatmapMode: HeatmapDisplayMode = .daily

    public init(
        store: FizzBoxStore,
        now: Date,
        isLiveInteractive: Bool,
        showBackToControls: Bool,
        onBackToControls: (() -> Void)? = nil,
        isPinned: Bool? = nil,
        onTogglePin: (() -> Void)? = nil,
        onClose: (() -> Void)? = nil,
        initialProvider: UsageProviderID? = nil,
        initialCompactListMode: Bool = false
    ) {
        self.store = store
        self.now = now
        self.isLiveInteractive = isLiveInteractive
        self.showBackToControls = showBackToControls
        self.onBackToControls = onBackToControls
        self.isPinned = isPinned
        self.onTogglePin = onTogglePin
        self.onClose = onClose
        _selectedProvider = State(initialValue: initialProvider)
        _compactListMode = State(initialValue: initialCompactListMode)
    }

    private var snapshot: UsageDashboardSnapshot? {
        store.snapshot.usage ?? (store.isDemoMode ? UsageDashboardSnapshot.demo(now: now) : nil)
    }

    public var body: some View {
        Group {
            if isLiveInteractive {
                ScrollView(.vertical, showsIndicators: false) {
                    content
                }
            } else {
                content
            }
        }
        .frame(maxWidth: .infinity, alignment: .topLeading)
    }

    private var content: some View {
        VStack(alignment: .leading, spacing: 12) {
            topBar
            tabStrip

            if let snapshot {
                if let providerID = selectedProvider,
                   let provider = snapshot.providers.first(where: { $0.provider == providerID }) {
                    detailView(provider: provider, snapshot: snapshot)
                } else if compactListMode {
                    compactList(snapshot: snapshot)
                } else {
                    overview(snapshot: snapshot)
                }
                statusBar(snapshot: snapshot)
            } else {
                scanningState
            }
        }
        .padding(14)
    }

    private var topBar: some View {
        HStack(spacing: 8) {
            if showBackToControls {
                Button {
                    onBackToControls?()
                } label: {
                    HStack(spacing: 3) {
                        Image(systemName: "chevron.left")
                            .font(.system(size: 8.5, weight: .bold))
                        Text("方屏控制")
                            .font(.system(size: 10.5, weight: .semibold, design: .rounded))
                    }
                    .foregroundStyle(UsagePalette.ink.opacity(0.85))
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(
                        Capsule()
                            .fill(Color.white.opacity(0.06))
                            .overlay(Capsule().stroke(Color.white.opacity(0.12), lineWidth: 0.6))
                    )
                }
                .buttonStyle(.plain)
            } else {
                HStack(spacing: 6) {
                    Text("Usage & Quota")
                        .font(.system(size: 14, weight: .bold, design: .rounded))
                        .foregroundStyle(UsagePalette.ink)

                    if snapshot?.isDemoData == true {
                        Text("DEMO")
                            .font(.system(size: 7.5, weight: .black, design: .monospaced))
                            .tracking(0.6)
                            .foregroundStyle(UsagePalette.emerald)
                            .padding(.horizontal, 5)
                            .padding(.vertical, 2)
                            .background(
                                Capsule()
                                    .fill(UsagePalette.emerald.opacity(0.12))
                                    .overlay(Capsule().stroke(UsagePalette.emerald.opacity(0.35), lineWidth: 0.5))
                            )
                    }
                }
            }

            Spacer(minLength: 0)

            Button {
                selectedProvider = nil
                compactListMode.toggle()
            } label: {
                Image(systemName: compactListMode ? "circle.grid.2x2" : "list.bullet.rectangle")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(UsagePalette.ink.opacity(0.9))
                    .frame(width: 24, height: 24)
                    .background(
                        Circle()
                            .fill(Color.white.opacity(compactListMode ? 0.14 : 0.06))
                            .overlay(Circle().stroke(Color.white.opacity(compactListMode ? 0.24 : 0.10), lineWidth: 0.7))
                    )
            }
            .buttonStyle(.plain)
            .help(compactListMode ? "切换到环形总览" : "切换到紧凑列表")

            if onTogglePin != nil {
                Button {
                    onTogglePin?()
                } label: {
                    Image(systemName: isPinned == true ? "pin.fill" : "pin")
                        .font(.system(size: 10.5, weight: .semibold))
                        .foregroundStyle(UsagePalette.ink.opacity(0.9))
                        .frame(width: 24, height: 24)
                        .background(
                            Circle()
                                .fill(Color.white.opacity(isPinned == true ? 0.14 : 0.06))
                                .overlay(Circle().stroke(Color.white.opacity(0.10), lineWidth: 0.7))
                        )
                }
                .buttonStyle(.plain)
                .help(isPinned == true ? "取消固定面板" : "固定面板")
            }

            if onClose != nil {
                Button {
                    onClose?()
                } label: {
                    Image(systemName: "xmark")
                        .font(.system(size: 9.5, weight: .bold))
                        .foregroundStyle(UsagePalette.ink.opacity(0.9))
                        .frame(width: 24, height: 24)
                        .background(
                            Circle()
                                .fill(Color.white.opacity(0.06))
                                .overlay(Circle().stroke(Color.white.opacity(0.10), lineWidth: 0.7))
                        )
                }
                .buttonStyle(.plain)
                .help("关闭面板")
            }
        }
    }

    private var tabStrip: some View {
        let providers = snapshot?.providers ?? []
        return Group {
            if isLiveInteractive {
                ScrollView(.horizontal, showsIndicators: false) {
                    tabRow(providers: providers)
                }
            } else if providers.count > 3 {
                VStack(alignment: .leading, spacing: 4) {
                    tabRow(providers: Array(providers.prefix(3)))
                    tabRow(providers: Array(providers.dropFirst(3)), includesOverview: false)
                }
            } else {
                tabRow(providers: providers)
            }
        }
    }

    private func tabRow(
        providers: [ProviderUsageSummary],
        includesOverview: Bool = true
    ) -> some View {
        HStack(spacing: 5) {
            if includesOverview {
                Button {
                    selectedProvider = nil
                } label: {
                    HStack(spacing: 4) {
                        Image(systemName: compactListMode ? "list.bullet.rectangle" : "circle.grid.2x2")
                            .font(.system(size: 9, weight: .semibold))
                        Text("Overview")
                            .font(.system(size: 10, weight: .semibold, design: .rounded))
                    }
                    .foregroundStyle(selectedProvider == nil ? UsagePalette.ink : UsagePalette.muted)
                    .padding(.horizontal, 9)
                    .padding(.vertical, 5)
                    .background(tabBackground(active: selectedProvider == nil))
                }
                .buttonStyle(.plain)
            }

            ForEach(providers) { provider in
                Button {
                    selectedProvider = provider.provider
                } label: {
                    HStack(spacing: 4) {
                        AgentIconView(
                            agent: provider.provider.agentKind,
                            size: 12,
                            monochromeInk: selectedProvider == provider.provider ? UsagePalette.ink : UsagePalette.muted
                        )
                        Text(isLiveInteractive ? provider.displayName : provider.provider.shortName)
                            .font(.system(size: 10, weight: .semibold, design: .rounded))
                            .lineLimit(1)
                    }
                    .foregroundStyle(selectedProvider == provider.provider ? UsagePalette.ink : UsagePalette.muted)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 5)
                    .background(tabBackground(active: selectedProvider == provider.provider))
                }
                .buttonStyle(.plain)
            }
        }
    }

    private func tabBackground(active: Bool) -> some View {
        Capsule()
            .fill(Color.white.opacity(active ? 0.16 : 0.045))
            .overlay(
                Capsule()
                    .stroke(Color.white.opacity(active ? 0.24 : 0.06), lineWidth: 0.7)
            )
    }

    private func overview(snapshot: UsageDashboardSnapshot) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            LazyVGrid(
                columns: [
                    GridItem(.flexible(), spacing: 8),
                    GridItem(.flexible(), spacing: 8),
                    GridItem(.flexible(), spacing: 8)
                ],
                spacing: 8
            ) {
                ForEach(snapshot.providers.prefix(6)) { provider in
                    providerCard(provider: provider)
                }
            }

            tokenOverview(snapshot: snapshot)
            shareSection(snapshot: snapshot)
            activitySection(buckets: snapshot.dailyHeatmap)
        }
    }

    private func providerCard(provider: ProviderUsageSummary) -> some View {
        Button {
            selectedProvider = provider.provider
        } label: {
            VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: 4) {
                    Text(provider.displayName)
                        .font(.system(size: 10, weight: .bold, design: .rounded))
                        .foregroundStyle(UsagePalette.ink)
                        .lineLimit(1)
                        .minimumScaleFactor(0.75)

                    if provider.isPrimary {
                        Text("Primary")
                            .font(.system(size: 6.5, weight: .bold, design: .rounded))
                            .foregroundStyle(UsagePalette.emerald)
                            .padding(.horizontal, 3.5)
                            .padding(.vertical, 1.5)
                            .background(Capsule().fill(UsagePalette.emerald.opacity(0.12)))
                    }

                    Spacer(minLength: 0)
                }

                Spacer(minLength: 2)
                cardChart(provider: provider)
                Spacer(minLength: 2)
            }
            .padding(9)
            .frame(maxWidth: .infinity, minHeight: 118, alignment: .topLeading)
            .background(recessedCard)
        }
        .buttonStyle(.plain)
    }

    @ViewBuilder
    private func cardChart(provider: ProviderUsageSummary) -> some View {
        let percentWindows = provider.windows.filter { $0.remainingPercent != nil }
        let namedWindows = percentWindows.filter { $0.label.contains("·") }

        if let balance = provider.balanceAmount,
           percentWindows.isEmpty || provider.provider == .deepseek {
            VStack(alignment: .leading, spacing: 2) {
                HStack(alignment: .firstTextBaseline, spacing: 3) {
                    Text(String(format: "%.2f", balance))
                        .font(.system(size: 21, weight: .bold, design: .rounded))
                        .monospacedDigit()
                        .foregroundStyle(UsagePalette.ink)
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                    Text(provider.balanceCurrency ?? "USD")
                        .font(.system(size: 8, weight: .bold, design: .rounded))
                        .foregroundStyle(UsagePalette.muted)
                }
                Text("Account balance")
                    .font(.system(size: 8, weight: .medium))
                    .foregroundStyle(UsagePalette.muted)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        } else if provider.provider == .antigravity, namedWindows.count >= 2 {
            HStack(spacing: 7) {
                dualRing(window: namedWindows[0], caption: "Gemini")
                dualRing(window: namedWindows[1], caption: "Claude/GPT")
            }
            .frame(maxWidth: .infinity)
        } else if (provider.provider == .claudeCode || provider.provider == .kimiCode), percentWindows.count >= 2 {
            concentricGauge(provider: provider, windows: percentWindows)
                .frame(maxWidth: .infinity)
        } else {
            singleRing(
                provider: provider,
                window: percentWindows.first(where: \.isPrimaryWindow) ?? percentWindows.first
            )
                .frame(maxWidth: .infinity)
        }
    }

    private func dualRing(window: QuotaWindowMetric, caption: String) -> some View {
        let remaining = window.remainingPercent ?? 0
        return VStack(spacing: 3) {
            ZStack {
                Circle()
                    .stroke(Color.white.opacity(0.10), lineWidth: 3.2)
                Circle()
                    .trim(from: 0, to: max(0.02, remaining / 100))
                    .stroke(quotaColor(percent: remaining), style: StrokeStyle(lineWidth: 3.2, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                    .shadow(color: quotaColor(percent: remaining).opacity(0.45), radius: 2.5)
                Text("\(Int(remaining.rounded()))%")
                    .font(.system(size: 9.5, weight: .bold, design: .rounded))
                    .monospacedDigit()
                    .foregroundStyle(UsagePalette.ink)
            }
            .frame(width: 44, height: 44)

            Text(caption)
                .font(.system(size: 7, weight: .semibold))
                .foregroundStyle(UsagePalette.muted)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
        }
        .frame(maxWidth: .infinity)
    }

    private func concentricGauge(provider: ProviderUsageSummary, windows: [QuotaWindowMetric]) -> some View {
        let primary = windows.first(where: \.isPrimaryWindow) ?? windows[0]
        let secondary = windows.first(where: { $0.id != primary.id })
        let outer = primary.remainingPercent ?? 0
        let inner = secondary?.remainingPercent ?? 0

        return VStack(spacing: 3) {
            ZStack {
                Circle()
                    .stroke(Color.white.opacity(0.10), lineWidth: 3.4)
                Circle()
                    .trim(from: 0, to: max(0.02, outer / 100))
                    .stroke(quotaColor(percent: outer), style: StrokeStyle(lineWidth: 3.4, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                    .shadow(color: quotaColor(percent: outer).opacity(0.45), radius: 2.5)

                if secondary != nil {
                    Circle()
                        .stroke(Color.white.opacity(0.10), lineWidth: 2.6)
                        .padding(9)
                    Circle()
                        .trim(from: 0, to: max(0.02, inner / 100))
                        .stroke(quotaColor(percent: inner), style: StrokeStyle(lineWidth: 2.6, lineCap: .round))
                        .rotationEffect(.degrees(-90))
                        .padding(9)
                }

                Text("\(Int(outer.rounded()))%")
                    .font(.system(size: 11, weight: .bold, design: .rounded))
                    .monospacedDigit()
                    .foregroundStyle(UsagePalette.ink)
            }
            .frame(width: 54, height: 54)

            HStack(spacing: 4) {
                Text("● \(primary.label)")
                    .foregroundStyle(quotaColor(percent: outer))
                if let secondary {
                    Text("● \(secondary.label)")
                        .foregroundStyle(quotaColor(percent: inner))
                }
            }
            .font(.system(size: 7, weight: .semibold))
            .lineLimit(1)
        }
    }

    private func singleRing(provider: ProviderUsageSummary, window: QuotaWindowMetric?) -> some View {
        let remaining = window?.remainingPercent
        let progress = remaining.map { max(0.02, $0 / 100) } ?? 0.35
        let tint = provider.hasLiveQuota ? quotaColor(percent: remaining ?? 0) : UsagePalette.violet
        let text: String
        if let remaining {
            text = "\(Int(remaining.rounded()))%"
        } else {
            text = UsageFormatter.compactTokens(provider.monthTokens)
        }

        return VStack(spacing: 3) {
            ZStack {
                Circle()
                    .stroke(Color.white.opacity(0.10), lineWidth: 4)
                Circle()
                    .trim(from: 0, to: progress)
                    .stroke(tint, style: StrokeStyle(lineWidth: 4, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                    .shadow(color: tint.opacity(0.5), radius: 3)
                Text(text)
                    .font(.system(size: 13, weight: .bold, design: .rounded))
                    .monospacedDigit()
                    .foregroundStyle(UsagePalette.ink)
                    .minimumScaleFactor(0.6)
                    .lineLimit(1)
            }
            .frame(width: 56, height: 56)

            Text(window?.label ?? (provider.hasLiveQuota ? "Quota" : "Local"))
                .font(.system(size: 7.5, weight: .semibold))
                .foregroundStyle(UsagePalette.muted)
                .lineLimit(1)
        }
    }

    private func tokenOverview(snapshot: UsageDashboardSnapshot) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Token overview")
                .font(.system(size: 10.5, weight: .bold, design: .rounded))
                .foregroundStyle(UsagePalette.ink.opacity(0.9))

            HStack(spacing: 6) {
                tokenMetric(label: "1 day", tokens: snapshot.totals.day)
                tokenMetric(label: "1 week", tokens: snapshot.totals.week)
                tokenMetric(label: "1 month", tokens: snapshot.totals.month)
                tokenMetric(label: "1 year", tokens: snapshot.totals.year)
            }
            .padding(10)
            .background(recessedCard)
        }
    }

    private func tokenMetric(label: String, tokens: Int64) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(label)
                .font(.system(size: 8, weight: .medium))
                .foregroundStyle(UsagePalette.muted)
            Text(UsageFormatter.compactTokens(tokens))
                .font(.system(size: 16, weight: .bold, design: .rounded))
                .monospacedDigit()
                .foregroundStyle(UsagePalette.ink)
                .lineLimit(1)
                .minimumScaleFactor(0.6)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func shareSection(snapshot: UsageDashboardSnapshot) -> some View {
        let shares = snapshot.sourceShares(for: shareRange)
        let total = snapshot.totalTokens(for: shareRange)
        return VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 6) {
                Text("Share by reporting source")
                    .font(.system(size: 10.5, weight: .bold, design: .rounded))
                    .foregroundStyle(UsagePalette.ink.opacity(0.9))

                Spacer(minLength: 0)

                ForEach(UsageTimeRange.allCases) { range in
                    Button {
                        shareRange = range
                    } label: {
                        Text(range.rawValue)
                            .font(.system(size: 8, weight: .bold, design: .monospaced))
                            .foregroundStyle(shareRange == range ? UsagePalette.ink : UsagePalette.muted)
                            .padding(.horizontal, 5)
                            .padding(.vertical, 2)
                            .background(
                                Capsule()
                                    .fill(Color.white.opacity(shareRange == range ? 0.14 : 0.04))
                            )
                    }
                    .buttonStyle(.plain)
                }
            }

            GeometryReader { geo in
                let spacing: CGFloat = 2
                HStack(spacing: spacing) {
                    ForEach(shares) { slice in
                        ZStack {
                            RoundedRectangle(cornerRadius: 4, style: .continuous)
                                .fill(sourceColor(slice.provider))
                            if slice.sharePercent >= 16 {
                                Text("\(Int(slice.sharePercent.rounded()))%")
                                    .font(.system(size: 7.5, weight: .bold, design: .rounded))
                                    .foregroundStyle(Color.white.opacity(0.95))
                            }
                        }
                        .frame(width: max(1, (geo.size.width - spacing * CGFloat(max(0, shares.count - 1))) * slice.sharePercent / 100))
                    }
                }
            }
            .frame(height: 18)

            LazyVGrid(
                columns: [GridItem(.flexible(), spacing: 8), GridItem(.flexible(), spacing: 8)],
                spacing: 4
            ) {
                ForEach(shares) { slice in
                    HStack(spacing: 4) {
                        Circle()
                            .fill(sourceColor(slice.provider))
                            .frame(width: 5, height: 5)
                        Text(shortSourceName(slice.provider))
                            .font(.system(size: 8.5, weight: .medium))
                            .foregroundStyle(UsagePalette.muted)
                            .lineLimit(1)
                        Spacer(minLength: 0)
                        Text(UsageFormatter.compactTokens(slice.tokens))
                            .font(.system(size: 8.5, weight: .semibold, design: .rounded))
                            .monospacedDigit()
                            .foregroundStyle(UsagePalette.ink.opacity(0.82))
                    }
                }
            }

            HStack {
                Spacer(minLength: 0)
                Text("\(UsageFormatter.compactTokens(total)) Tokens")
                    .font(.system(size: 9, weight: .bold, design: .rounded))
                    .monospacedDigit()
                    .foregroundStyle(UsagePalette.ink.opacity(0.8))
            }
        }
    }

    private func activitySection(buckets: [DailyTokenBucket]) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 6) {
                Text("Token Activity")
                    .font(.system(size: 10.5, weight: .bold, design: .rounded))
                    .foregroundStyle(UsagePalette.ink.opacity(0.9))

                Spacer(minLength: 0)

                ForEach(HeatmapDisplayMode.allCases) { mode in
                    Button {
                        heatmapMode = mode
                    } label: {
                        Text(mode.rawValue)
                            .font(.system(size: 8, weight: .bold, design: .rounded))
                            .foregroundStyle(heatmapMode == mode ? UsagePalette.ink : UsagePalette.muted)
                            .padding(.horizontal, 5)
                            .padding(.vertical, 2)
                            .background(
                                Capsule()
                                    .fill(Color.white.opacity(heatmapMode == mode ? 0.14 : 0.04))
                            )
                    }
                    .buttonStyle(.plain)
                }
            }

            UsageHeatmapCanvas(buckets: buckets, mode: heatmapMode)
                .frame(height: 74)

            monthLabels(buckets: buckets)
        }
    }

    private func monthLabels(buckets: [DailyTokenBucket]) -> some View {
        let calendar = Calendar.current
        let symbols = ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"]
        var labels: [(Int, String)] = []
        var lastMonth = -1
        if !buckets.isEmpty {
            for column in 0..<36 {
                let index = min(buckets.count - 1, column * 7 + 3)
                let month = calendar.component(.month, from: buckets[index].dayStart)
                if month != lastMonth {
                    labels.append((column, symbols[min(11, max(0, month - 1))]))
                    lastMonth = month
                }
            }
        }
        return HStack(spacing: 0) {
            ForEach(labels, id: \.0) { label in
                Text(label.1)
                    .font(.system(size: 7.5, weight: .medium))
                    .foregroundStyle(UsagePalette.muted)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
    }

    private func compactList(snapshot: UsageDashboardSnapshot) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            ForEach(snapshot.providers) { provider in
                let percentWindows = provider.windows.filter { $0.remainingPercent != nil }
                let isBalanceOnly = provider.provider == .deepseek || percentWindows.isEmpty
                VStack(alignment: .leading, spacing: 6) {
                    HStack(spacing: 6) {
                        AgentIconView(agent: provider.provider.agentKind, size: 15)
                        Text(provider.displayName)
                            .font(.system(size: 11.5, weight: .bold, design: .rounded))
                            .foregroundStyle(UsagePalette.ink)
                        if let plan = provider.planLabel {
                            Text(plan)
                                .font(.system(size: 8, weight: .semibold))
                                .foregroundStyle(UsagePalette.muted)
                        }
                        Spacer(minLength: 0)
                        if isBalanceOnly, let balance = provider.balanceAmount {
                            Text("余额 \(UsageFormatter.currency(balance, code: provider.balanceCurrency ?? "USD"))")
                                .font(.system(size: 10, weight: .bold, design: .rounded))
                                .monospacedDigit()
                                .foregroundStyle(UsagePalette.ink.opacity(0.9))
                        }
                    }

                    if !isBalanceOnly {
                        VStack(spacing: 5) {
                            ForEach(percentWindows) { window in
                                compactWindowRow(window: window)
                            }
                        }
                        .padding(8)
                        .background(recessedCard)
                    }
                }
            }
        }
    }

    private func compactWindowRow(window: QuotaWindowMetric) -> some View {
        let remaining = window.remainingPercent ?? 0
        let tint = quotaColor(percent: remaining)
        let countdown = UsageFormatter.resetCountdown(from: now, to: window.resetsAt)
        return HStack(spacing: 7) {
            Text(window.label)
                .font(.system(size: 9.5, weight: .semibold, design: .rounded))
                .foregroundStyle(UsagePalette.ink.opacity(0.85))
                .frame(width: 58, alignment: .leading)
                .lineLimit(1)
                .minimumScaleFactor(0.7)

            Text(countdown ?? "—")
                .font(.system(size: 8.5, weight: .medium, design: .monospaced))
                .foregroundStyle(UsagePalette.muted)
                .frame(width: 42, alignment: .trailing)

            Circle()
                .fill(remaining <= 15 ? UsagePalette.coral : tint)
                .frame(width: 4, height: 4)

            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule()
                        .fill(Color.white.opacity(0.08))
                    Capsule()
                        .fill(remaining <= 15 ? UsagePalette.coral : tint)
                        .frame(width: geo.size.width * max(0.02, remaining / 100))
                        .shadow(color: tint.opacity(0.35), radius: 1.5)
                }
            }
            .frame(height: 5)

            Text("\(Int(remaining.rounded()))%")
                .font(.system(size: 10, weight: .bold, design: .rounded))
                .monospacedDigit()
                .foregroundStyle(UsagePalette.ink)
                .frame(width: 30, alignment: .trailing)
        }
    }

    private func detailView(provider: ProviderUsageSummary, snapshot: UsageDashboardSnapshot) -> some View {
        let percentWindows = provider.windows.filter { $0.remainingPercent != nil }
        let primary = percentWindows.first(where: \.isPrimaryWindow) ?? percentWindows.first
        let remaining = primary?.remainingPercent
        let used = primary?.usedPercent
        let countdown = UsageFormatter.resetCountdown(from: now, to: primary?.resetsAt)
        let percentText = remaining.map { "\(Int($0.rounded()))%" } ?? UsageFormatter.compactTokens(provider.monthTokens)
        let title = quotaTitle(provider: provider, window: primary)
        let tint = provider.hasLiveQuota ? quotaColor(percent: remaining ?? 0) : UsagePalette.violet

        return VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 6) {
                AgentIconView(agent: provider.provider.agentKind, size: 16)
                Text(provider.displayName)
                    .font(.system(size: 14, weight: .bold, design: .rounded))
                    .foregroundStyle(UsagePalette.ink)
                if !provider.hasLiveQuota {
                    Text("Local telemetry")
                        .font(.system(size: 7.5, weight: .semibold))
                        .foregroundStyle(UsagePalette.muted)
                        .padding(.horizontal, 5)
                        .padding(.vertical, 2)
                        .background(Capsule().fill(Color.white.opacity(0.06)))
                }
                Spacer(minLength: 0)
            }

            HStack(alignment: .top, spacing: 9) {
                VStack(alignment: .leading, spacing: 5) {
                    HStack(spacing: 4) {
                        Text(title)
                            .font(.system(size: 9, weight: .semibold))
                            .foregroundStyle(UsagePalette.muted)
                        Spacer(minLength: 0)
                        if let countdown {
                            Text("Resets \(countdown)")
                                .font(.system(size: 8, weight: .medium, design: .monospaced))
                                .foregroundStyle(UsagePalette.muted)
                        }
                    }

                    HStack(alignment: .firstTextBaseline, spacing: 4) {
                        Text(percentText)
                            .font(.system(size: 26, weight: .bold, design: .rounded))
                            .monospacedDigit()
                            .foregroundStyle(UsagePalette.ink)
                            .lineLimit(1)
                            .minimumScaleFactor(0.7)
                        if remaining != nil {
                            Text("left")
                                .font(.system(size: 10.5, weight: .medium))
                                .foregroundStyle(UsagePalette.muted)
                        }
                        Spacer(minLength: 0)
                        Text(primary?.usedText ?? used.map { "\(Int($0.rounded()))% used" } ?? "—")
                            .font(.system(size: 9, weight: .semibold))
                            .foregroundStyle(UsagePalette.muted)
                    }

                    GeometryReader { geo in
                        ZStack(alignment: .leading) {
                            Capsule()
                                .fill(Color.white.opacity(0.09))
                            Capsule()
                                .fill(tint)
                                .frame(width: geo.size.width * max(0.02, (remaining ?? 35) / 100))
                                .shadow(color: tint.opacity(0.55), radius: 3)
                        }
                    }
                    .frame(height: 6)

                    HStack(spacing: 6) {
                        detailMetric(label: "Latest tokens", tokens: provider.latestTokens)
                        detailMetric(label: "30-day tokens", tokens: provider.monthTokens)
                        detailMetric(label: "Total tokens", tokens: provider.totalTokens)
                    }
                    .padding(.top, 2)
                }
                .frame(maxWidth: .infinity)

                VStack(alignment: .leading, spacing: 5) {
                    Text("Account")
                        .font(.system(size: 8.5, weight: .semibold))
                        .foregroundStyle(UsagePalette.muted)
                    Text(provider.planLabel ?? "Local")
                        .font(.system(size: 12, weight: .bold, design: .rounded))
                        .foregroundStyle(UsagePalette.ink)
                        .lineLimit(1)

                    Divider().overlay(Color.white.opacity(0.08))

                    HStack {
                        Text("Credits")
                            .font(.system(size: 8.5, weight: .medium))
                            .foregroundStyle(UsagePalette.muted)
                        Spacer(minLength: 0)
                        Text(provider.balanceAmount.map { UsageFormatter.currency($0, code: provider.balanceCurrency ?? "USD") } ?? "—")
                            .font(.system(size: 9.5, weight: .bold, design: .rounded))
                            .monospacedDigit()
                            .foregroundStyle(UsagePalette.ink.opacity(0.9))
                    }

                    HStack(spacing: 4) {
                        AgentIconView(agent: provider.provider.agentKind, size: 10)
                        Text(provider.provider.shortName)
                            .font(.system(size: 8, weight: .semibold, design: .rounded))
                            .foregroundStyle(UsagePalette.muted)
                    }
                    .padding(.horizontal, 5)
                    .padding(.vertical, 3)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(
                        RoundedRectangle(cornerRadius: 6, style: .continuous)
                            .fill(Color.white.opacity(0.05))
                            .overlay(
                                RoundedRectangle(cornerRadius: 6, style: .continuous)
                                    .stroke(Color.white.opacity(0.08), lineWidth: 0.5)
                            )
                    )

                    HStack {
                        Text("Quota reset")
                            .font(.system(size: 8.5, weight: .medium))
                            .foregroundStyle(UsagePalette.muted)
                        Spacer(minLength: 0)
                        Text(provider.quotaResetCountText ?? countdown ?? "Active")
                            .font(.system(size: 9, weight: .semibold, design: .rounded))
                            .foregroundStyle(UsagePalette.ink.opacity(0.82))
                            .lineLimit(1)
                    }
                }
                .padding(9)
                .frame(width: 142, alignment: .leading)
                .background(recessedCard)
            }

            costEstimate(provider: provider)
            activitySection(buckets: provider.dailyBuckets)
        }
    }

    private func detailMetric(label: String, tokens: Int64) -> some View {
        VStack(alignment: .leading, spacing: 1) {
            Text(label)
                .font(.system(size: 7, weight: .medium))
                .foregroundStyle(UsagePalette.muted)
                .lineLimit(1)
                .minimumScaleFactor(0.75)
            Text(UsageFormatter.compactTokens(tokens))
                .font(.system(size: 9.5, weight: .bold, design: .rounded))
                .monospacedDigit()
                .foregroundStyle(UsagePalette.ink.opacity(0.9))
                .lineLimit(1)
                .minimumScaleFactor(0.7)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func costEstimate(provider: ProviderUsageSummary) -> some View {
        let buckets = Array(provider.dailyBuckets.suffix(18))
        let values = buckets.map(\.costUSD)
        let maxValue = values.max() ?? 0
        return HStack(alignment: .center, spacing: 8) {
            VStack(alignment: .leading, spacing: 2) {
                Text("Cost estimate")
                    .font(.system(size: 9, weight: .semibold))
                    .foregroundStyle(UsagePalette.muted)
                Text(UsageFormatter.currency(provider.estimatedCost30dUSD))
                    .font(.system(size: 20, weight: .bold, design: .rounded))
                    .monospacedDigit()
                    .foregroundStyle(UsagePalette.ink)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                Text("30 days")
                    .font(.system(size: 7.5, weight: .medium))
                    .foregroundStyle(UsagePalette.muted)
            }

            Canvas { context, size in
                guard !values.isEmpty else { return }
                let gap: CGFloat = 2.5
                let barWidth = max(1.5, (size.width - gap * CGFloat(values.count - 1)) / CGFloat(values.count))
                for (index, value) in values.enumerated() {
                    let ratio = maxValue > 0 ? value / maxValue : 0
                    let height = max(2, size.height * ratio)
                    let rect = CGRect(
                        x: CGFloat(index) * (barWidth + gap),
                        y: size.height - height,
                        width: barWidth,
                        height: height
                    )
                    let path = Path(roundedRect: rect, cornerRadius: barWidth * 0.45)
                    context.fill(
                        path,
                        with: .linearGradient(
                            Gradient(colors: [
                                Color.white.opacity(0.92),
                                Color.white.opacity(0.34)
                            ]),
                            startPoint: CGPoint(x: rect.midX, y: rect.minY),
                            endPoint: CGPoint(x: rect.midX, y: rect.maxY)
                        )
                    )
                }
            }
            .frame(height: 46)
            .frame(maxWidth: .infinity)
            .padding(.horizontal, 2)
            .overlay(alignment: .bottom) {
                Rectangle()
                    .fill(Color.white.opacity(0.10))
                    .frame(height: 0.6)
            }

            VStack(alignment: .trailing, spacing: 2) {
                Text("Latest")
                    .font(.system(size: 8, weight: .medium))
                    .foregroundStyle(UsagePalette.muted)
                Text(UsageFormatter.currency(provider.estimatedCostLatestUSD))
                    .font(.system(size: 16, weight: .bold, design: .rounded))
                    .monospacedDigit()
                    .foregroundStyle(UsagePalette.ink)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                Text("Estimated")
                    .font(.system(size: 7.5, weight: .medium))
                    .foregroundStyle(UsagePalette.muted)
            }
        }
        .padding(9)
        .background(recessedCard)
    }

    private func statusBar(snapshot: UsageDashboardSnapshot) -> some View {
        HStack(spacing: 6) {
            Text(statusText(snapshot: snapshot))
                .font(.system(size: 8.5, weight: .medium, design: .rounded))
                .foregroundStyle(UsagePalette.muted)

            Spacer(minLength: 0)

            Button {
                store.refreshUsageTelemetry()
            } label: {
                Image(systemName: "arrow.clockwise")
                    .font(.system(size: 9.5, weight: .semibold))
                    .foregroundStyle(UsagePalette.ink.opacity(0.85))
                    .frame(width: 22, height: 22)
                    .background(
                        Circle()
                            .fill(Color.white.opacity(0.06))
                            .overlay(Circle().stroke(Color.white.opacity(0.10), lineWidth: 0.6))
                    )
            }
            .buttonStyle(.plain)
            .help("刷新用量遥测")
        }
    }

    private func statusText(snapshot: UsageDashboardSnapshot) -> String {
        let time = GlancePalette.formattedClock(snapshot.updatedAt)
        if selectedProvider == nil {
            return "\(snapshot.providers.count) sources · Updated \(time)"
        }
        return "Updated \(time)"
    }

    private var scanningState: some View {
        VStack(spacing: 6) {
            Circle()
                .fill(Color.white.opacity(0.14))
                .frame(width: 6, height: 6)
            Text("Scanning local usage…")
                .font(.system(size: 10, weight: .medium, design: .rounded))
                .foregroundStyle(UsagePalette.muted)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 34)
    }

    private var recessedCard: some View {
        RoundedRectangle(cornerRadius: 12, style: .continuous)
            .fill(Color.white.opacity(0.038))
            .overlay(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .stroke(Color.white.opacity(0.075), lineWidth: 0.75)
            )
    }

    private func quotaTitle(provider: ProviderUsageSummary, window: QuotaWindowMetric?) -> String {
        guard provider.hasLiveQuota else { return "7d activity" }
        guard let label = window?.label else { return "Quota" }
        if label.localizedCaseInsensitiveContains("week") { return "Weekly quota" }
        if label.localizedCaseInsensitiveContains("month") { return "Monthly quota" }
        if label.localizedCaseInsensitiveContains("30d") { return "Monthly quota" }
        return "\(label) quota"
    }

    private func quotaColor(percent: Double) -> Color {
        if percent >= 40 { return UsagePalette.emerald }
        if percent >= 16 { return UsagePalette.amber }
        return UsagePalette.coral
    }

    private func sourceColor(_ provider: UsageProviderID) -> Color {
        switch provider {
        case .codex: return Color(hex: 0x2E6BB8)
        case .claudeCode: return Color(hex: 0xB67E3A)
        case .antigravity: return Color(hex: 0x7C42C2)
        case .cursor: return Color(hex: 0x2F8A57)
        case .kimiCode: return Color(hex: 0x388996)
        case .deepseek: return Color(hex: 0x4B6CB7)
        }
    }

    private func shortSourceName(_ provider: UsageProviderID) -> String {
        switch provider {
        case .antigravity: return "AGY"
        case .claudeCode: return "Claude"
        case .kimiCode: return "Kimi"
        default: return provider.shortName
        }
    }
}

private enum UsagePalette {
    static let ink = Color(hex: 0xF5F7FA)
    static let muted = Color(hex: 0x8E95A4)
    static let emerald = Color(hex: 0x22D867)
    static let amber = Color(hex: 0xF5A623)
    static let coral = Color(hex: 0xFF5247)
    static let violet = Color(hex: 0x8B7BFF)
}

private struct UsageHeatmapCanvas: View {
    let buckets: [DailyTokenBucket]
    let mode: HeatmapDisplayMode

    var body: some View {
        let values = resolvedValues
        let maxValue = values.max() ?? 0
        Canvas { context, size in
            let columns = 36
            let rows = 7
            let gap: CGFloat = 1.6
            let cell = min(
                (size.width - gap * CGFloat(columns - 1)) / CGFloat(columns),
                (size.height - gap * CGFloat(rows - 1)) / CGFloat(rows)
            )
            guard cell > 0 else { return }
            for index in 0..<(columns * rows) {
                let column = index / rows
                let row = index % rows
                let origin = CGPoint(
                    x: CGFloat(column) * (cell + gap),
                    y: CGFloat(row) * (cell + gap)
                )
                let rect = CGRect(origin: origin, size: CGSize(width: cell, height: cell))
                let path = Path(roundedRect: rect, cornerRadius: cell * 0.24)
                let raw = index < values.count ? values[index] : 0
                let intensity = maxValue > 0 ? raw / maxValue : 0
                let opacity = 0.05 + 0.95 * pow(intensity, 0.75)
                if intensity >= 0.9 {
                    context.drawLayer { layer in
                        layer.addFilter(.shadow(color: .white.opacity(0.5), radius: cell * 0.5))
                        layer.fill(path, with: .color(Color.white.opacity(0.98)))
                    }
                } else {
                    context.fill(path, with: .color(Color.white.opacity(opacity)))
                }
            }
        }
    }

    private var resolvedValues: [Double] {
        let raw = buckets.map { Double($0.tokens) }
        switch mode {
        case .daily:
            return raw
        case .weekly:
            return raw.indices.map { index in
                let lower = max(0, index - 6)
                return raw[lower...index].reduce(0, +)
            }
        case .cumulative:
            var running: Double = 0
            return raw.map { value in
                running += value
                return running
            }
        }
    }
}
