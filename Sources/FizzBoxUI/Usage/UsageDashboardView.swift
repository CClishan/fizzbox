import FizzBoxCore
import Foundation
import SwiftUI

public struct UsageDashboardView: View {
    @Environment(\.appFontStyle) private var appFontStyle

    public var store: FizzBoxStore
    public var now: Date
    public var isLiveInteractive: Bool
    public var showBackToControls: Bool
    public var onBackToControls: (() -> Void)?
    public var isPinned: Bool?
    public var onTogglePin: (() -> Void)?
    public var onClose: (() -> Void)?
    public var showsLanguageToggle: Bool
    public var onOpenControls: (() -> Void)?
    public var usesScrollView: Bool?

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
        initialCompactListMode: Bool = false,
        showsLanguageToggle: Bool = true,
        onOpenControls: (() -> Void)? = nil,
        usesScrollView: Bool? = nil
    ) {
        self.store = store
        self.now = now
        self.isLiveInteractive = isLiveInteractive
        self.showBackToControls = showBackToControls
        self.onBackToControls = onBackToControls
        self.isPinned = isPinned
        self.onTogglePin = onTogglePin
        self.onClose = onClose
        self.showsLanguageToggle = showsLanguageToggle
        self.onOpenControls = onOpenControls
        self.usesScrollView = usesScrollView
        _selectedProvider = State(initialValue: initialProvider)
        _compactListMode = State(initialValue: initialCompactListMode)
    }

    private var snapshot: UsageDashboardSnapshot? {
        store.snapshot.usage ?? (store.isDemoMode ? UsageDashboardSnapshot.demo(now: now) : nil)
    }

    private var strings: AppStrings {
        AppStrings(store.preferences.language)
    }

    public var body: some View {
        Group {
            if usesScrollView ?? isLiveInteractive {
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
        let s = strings
        return VStack(alignment: .leading, spacing: 12) {
            topBar(s)
            tabStrip(s)

            if let snapshot {
                if let providerID = selectedProvider,
                   let provider = snapshot.providers.first(where: { $0.provider == providerID }) {
                    detailView(s, provider: provider, snapshot: snapshot)
                } else if compactListMode {
                    compactList(s, snapshot: snapshot)
                } else {
                    overview(s, snapshot: snapshot)
                }
                footerBar(s, snapshot: snapshot)
            } else {
                scanningState(s)
            }
        }
        .padding(14)
    }

    private func topBar(_ s: AppStrings) -> some View {
        HStack(spacing: 8) {
            if showBackToControls {
                Button {
                    onBackToControls?()
                } label: {
                    HStack(spacing: 3) {
                        Image(systemName: "chevron.left")
                            .font(.system(size: 8.5, weight: .bold))
                        Text(s.tasksLabel)
                        .font(AppFontRegistry.font(size: 10.5, weight: .semibold, style: appFontStyle))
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
                    Text(s.dashboardTitle)
                        .font(AppFontRegistry.font(size: 14, weight: .bold, style: appFontStyle))
                        .foregroundStyle(UsagePalette.ink)

                    if snapshot?.isDemoData == true {
                        Text(s.demoBadge)
                            .font(GlancePalette.monoFont(size: 7.5, weight: .black, style: appFontStyle))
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

            if showsLanguageToggle {
                LanguageTogglePill(language: store.preferences.language) {
                    store.toggleLanguage()
                }
                .help(s.languageHelp)
            }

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
            .help(compactListMode ? s.ringGridHelp : s.compactListHelp)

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
                .help(isPinned == true ? s.unpinHelp : s.pinHelp)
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
                .help(s.closeHelp)
            }
        }
    }

    private func tabStrip(_ s: AppStrings) -> some View {
        let providers = snapshot?.providers ?? []
        return Group {
            if isLiveInteractive {
                ScrollView(.horizontal, showsIndicators: false) {
                    tabRow(s, providers: providers)
                }
                .frame(height: 28)
                .mask(trailingFade(for: providers.count))
            } else {
                GeometryReader { geo in
                    tabRow(s, providers: providers)
                        .fixedSize(horizontal: true, vertical: false)
                        .frame(width: geo.size.width, alignment: .leading)
                        .clipped()
                        .mask(trailingFade(for: providers.count))
                }
                .frame(height: 28)
            }
        }
    }

    @ViewBuilder
    private func trailingFade(for count: Int) -> some View {
        if count > 3 {
            HStack(spacing: 0) {
                Rectangle()
                    .fill(Color.white)
                LinearGradient(
                    colors: [
                        Color.white,
                        Color.white.opacity(0)
                    ],
                    startPoint: .leading,
                    endPoint: .trailing
                )
                .frame(width: 24)
            }
        } else {
            Rectangle()
                .fill(Color.white)
        }
    }

    private func tabRow(
        _ s: AppStrings,
        providers: [ProviderUsageSummary]
    ) -> some View {
        HStack(spacing: 6) {
            Button {
                selectedProvider = nil
            } label: {
                HStack(spacing: 4) {
                    Image(systemName: compactListMode ? "list.bullet.rectangle" : "circle.grid.2x2")
                        .font(.system(size: 9, weight: .semibold))
                    Text(s.overview)
                        .font(AppFontRegistry.font(size: 10, weight: .semibold, style: appFontStyle))
                        .fixedSize(horizontal: true, vertical: false)
                }
                .foregroundStyle(selectedProvider == nil ? UsagePalette.ink : UsagePalette.muted)
                .padding(.horizontal, 9)
                .padding(.vertical, 5)
                .background(tabBackground(active: selectedProvider == nil))
            }
            .buttonStyle(.plain)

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
                        Text(provider.displayName)
                            .font(.system(size: 10, weight: .semibold, design: .rounded))
                            .lineLimit(1)
                            .fixedSize(horizontal: true, vertical: false)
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
            .fill(Color.white.opacity(active ? 0.14 : 0.04))
            .overlay(
                Capsule()
                    .stroke(Color.white.opacity(active ? 0.22 : 0.07), lineWidth: 0.75)
            )
    }

    private func overview(_ s: AppStrings, snapshot: UsageDashboardSnapshot) -> some View {
        let maxMonthTokens = snapshot.providers.map(\.monthTokens).max() ?? 0
        return VStack(alignment: .leading, spacing: 12) {
            LazyVGrid(
                columns: [
                    GridItem(.flexible(), spacing: 8),
                    GridItem(.flexible(), spacing: 8),
                    GridItem(.flexible(), spacing: 8)
                ],
                spacing: 8
            ) {
                ForEach(snapshot.providers.prefix(6)) { provider in
                    providerCard(s, provider: provider, maxMonthTokens: maxMonthTokens)
                }
            }

            tokenOverview(s, snapshot: snapshot)
            shareSection(s, snapshot: snapshot)
            activitySection(s, buckets: snapshot.dailyHeatmap)
        }
    }

    private func providerCard(
        _ s: AppStrings,
        provider: ProviderUsageSummary,
        maxMonthTokens: Int64
    ) -> some View {
        Button {
            selectedProvider = provider.provider
        } label: {
            VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: 4) {
                    Text(provider.displayName)
                        .font(AppFontRegistry.font(size: 10, weight: .bold, style: appFontStyle))
                        .foregroundStyle(UsagePalette.ink)
                        .lineLimit(1)
                        .minimumScaleFactor(0.75)

                    if provider.isPrimary {
                        primaryPill(s)
                    }

                    Spacer(minLength: 0)
                }

                Spacer(minLength: 2)
                cardChart(s, provider: provider, maxMonthTokens: maxMonthTokens)
                Spacer(minLength: 2)
            }
            .padding(9)
            .frame(maxWidth: .infinity, minHeight: 118, alignment: .topLeading)
            .background(recessedQuotaCard)
        }
        .buttonStyle(.plain)
    }

    private func primaryPill(_ s: AppStrings) -> some View {
        Text(s.primaryBadge)
            .font(.system(size: 6.5, weight: .bold, design: .rounded))
            .foregroundStyle(UsagePalette.mint)
            .padding(.horizontal, 4)
            .padding(.vertical, 1.5)
            .background(
                Capsule()
                    .fill(Color(hex: 0x0D4D2B).opacity(0.85))
                    .overlay(
                        Capsule()
                            .stroke(UsagePalette.greenStroke.opacity(0.45), lineWidth: 0.75)
                    )
            )
    }

    @ViewBuilder
    private func cardChart(
        _ s: AppStrings,
        provider: ProviderUsageSummary,
        maxMonthTokens: Int64
    ) -> some View {
        let percentWindows = provider.windows.filter { $0.remainingPercent != nil }
        let namedWindows = percentWindows.filter { $0.label.contains("·") }

        if let balance = provider.balanceAmount,
           percentWindows.isEmpty || provider.provider == .deepseek {
            VStack(alignment: .leading, spacing: 2) {
                HStack(alignment: .firstTextBaseline, spacing: 3) {
                    Text(String(format: "%.2f", balance))
                        .font(AppFontRegistry.font(size: 21, weight: .bold, style: appFontStyle))
                        .monospacedDigit()
                        .foregroundStyle(UsagePalette.ink)
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                    Text(provider.balanceCurrency ?? "USD")
                        .font(AppFontRegistry.font(size: 8, weight: .bold, style: appFontStyle))
                        .foregroundStyle(UsagePalette.muted)
                }
                Text(s.balanceLabel)
                    .font(AppFontRegistry.font(size: 8, weight: .medium, style: appFontStyle))
                    .foregroundStyle(UsagePalette.muted)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        } else if provider.provider == .antigravity, namedWindows.count >= 2 {
            HStack(spacing: 7) {
                dualRing(window: namedWindows[0], caption: s.gemini)
                dualRing(window: namedWindows[1], caption: s.claudeGpt)
            }
            .frame(maxWidth: .infinity)
        } else if (provider.provider == .claudeCode || provider.provider == .kimiCode), percentWindows.count >= 2 {
            concentricGauge(s, windows: percentWindows)
                .frame(maxWidth: .infinity)
        } else {
            singleRing(
                s,
                provider: provider,
                window: percentWindows.first(where: \.isPrimaryWindow) ?? percentWindows.first,
                maxMonthTokens: maxMonthTokens
            )
            .frame(maxWidth: .infinity)
        }
    }

    private func dualRing(window: QuotaWindowMetric, caption: String) -> some View {
        let remaining = window.remainingPercent ?? 0
        let outer = max(0.02, remaining / 100)
        let inner = max(0.02, outer * 0.72)
        return VStack(spacing: 3) {
            ZStack {
                Circle()
                    .stroke(UsagePalette.track, lineWidth: 3.0)
                Circle()
                    .trim(from: 0, to: outer)
                    .stroke(UsagePalette.emerald, style: StrokeStyle(lineWidth: 3.0, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                    .shadow(color: UsagePalette.emerald.opacity(0.5), radius: 2.5)

                Circle()
                    .stroke(UsagePalette.track, lineWidth: 1.8)
                    .padding(7)
                Circle()
                    .trim(from: 0, to: inner)
                    .stroke(UsagePalette.emerald.opacity(0.78), style: StrokeStyle(lineWidth: 1.8, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                    .padding(7)

                Text("\(Int(remaining.rounded()))%")
                    .font(AppFontRegistry.font(size: 9.5, weight: .bold, style: appFontStyle))
                    .monospacedDigit()
                    .foregroundStyle(UsagePalette.ink)
            }
            .frame(width: 46, height: 46)

            Text(caption)
                .font(AppFontRegistry.font(size: 7, weight: .semibold, style: appFontStyle))
                .foregroundStyle(UsagePalette.muted)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
        }
        .frame(maxWidth: .infinity)
    }

    private func concentricGauge(
        _ s: AppStrings,
        windows: [QuotaWindowMetric]
    ) -> some View {
        let primary = windows.first(where: \.isPrimaryWindow) ?? windows[0]
        let secondary = windows.first(where: { $0.id != primary.id })
        let outerPercent = primary.remainingPercent ?? 0
        let innerPercent = secondary?.remainingPercent ?? outerPercent
        let centerPercent = secondary?.remainingPercent ?? outerPercent
        let outerColor = quotaColor(percent: outerPercent)
        let innerColor = quotaColor(percent: innerPercent)

        return VStack(spacing: 3) {
            ZStack {
                Circle()
                    .stroke(UsagePalette.track, lineWidth: 3.4)
                Circle()
                    .trim(from: 0, to: max(0.02, outerPercent / 100))
                    .stroke(outerColor, style: StrokeStyle(lineWidth: 3.4, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                    .shadow(color: outerColor.opacity(0.45), radius: 2.5)

                if secondary != nil {
                    Circle()
                        .stroke(UsagePalette.track, lineWidth: 2.6)
                        .padding(9)
                    Circle()
                        .trim(from: 0, to: max(0.02, innerPercent / 100))
                        .stroke(innerColor, style: StrokeStyle(lineWidth: 2.6, lineCap: .round))
                        .rotationEffect(.degrees(-90))
                        .padding(9)
                }

                Text("\(Int(centerPercent.rounded()))%")
                    .font(AppFontRegistry.font(size: 11, weight: .bold, style: appFontStyle))
                    .monospacedDigit()
                    .foregroundStyle(UsagePalette.ink)
            }
            .frame(width: 56, height: 56)

            HStack(spacing: 5) {
                legendDot(color: outerColor, label: s.windowLabel(primary.label))
                if let secondary {
                    legendDot(color: innerColor, label: s.windowLabel(secondary.label))
                }
            }
        }
    }

    private func legendDot(color: Color, label: String) -> some View {
        HStack(spacing: 3) {
            Circle()
                .fill(color)
                .frame(width: 4, height: 4)
            Text(label)
                .foregroundStyle(UsagePalette.muted)
        }
        .font(.system(size: 7, weight: .semibold))
        .lineLimit(1)
    }

    private func singleRing(
        _ s: AppStrings,
        provider: ProviderUsageSummary,
        window: QuotaWindowMetric?,
        maxMonthTokens: Int64
    ) -> some View {
        let remaining = window?.remainingPercent
        let progress = remaining.map { max(0.02, $0 / 100) }
            ?? (provider.hasLiveQuota ? 0.35 : localArc(provider: provider, maxMonthTokens: maxMonthTokens))
        let tint = provider.hasLiveQuota
            ? quotaColor(percent: remaining ?? 0)
            : UsageProviderPalette.color(for: provider.provider)
        let text: String
        if let remaining {
            text = "\(Int(remaining.rounded()))%"
        } else {
            text = UsageFormatter.compactTokens(provider.monthTokens)
        }

        return VStack(spacing: 3) {
            ZStack {
                Circle()
                    .stroke(UsagePalette.track, lineWidth: 4)
                Circle()
                    .trim(from: 0, to: progress)
                    .stroke(tint, style: StrokeStyle(lineWidth: 4, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                    .shadow(color: tint.opacity(0.5), radius: 3)
                Text(text)
                    .font(AppFontRegistry.font(size: 13, weight: .bold, style: appFontStyle))
                    .monospacedDigit()
                    .foregroundStyle(UsagePalette.ink)
                    .minimumScaleFactor(0.6)
                    .lineLimit(1)
            }
            .frame(width: 56, height: 56)

            Text(windowLabel(s, provider: provider, window: window))
                .font(AppFontRegistry.font(size: 7.5, weight: .semibold, style: appFontStyle))
                .foregroundStyle(UsagePalette.muted)
                .lineLimit(1)
        }
    }

    private func windowLabel(
        _ s: AppStrings,
        provider: ProviderUsageSummary,
        window: QuotaWindowMetric?
    ) -> String {
        if let window {
            return s.windowLabel(window.label)
        }
        return provider.hasLiveQuota ? s.quotaLabel : s.localLabel
    }

    private func tokenOverview(_ s: AppStrings, snapshot: UsageDashboardSnapshot) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(s.tokenOverview)
                .font(AppFontRegistry.font(size: 10.5, weight: .bold, style: appFontStyle))
                .foregroundStyle(UsagePalette.ink.opacity(0.9))

            HStack(spacing: 6) {
                tokenMetric(label: s.dayMetric, tokens: snapshot.totals.day)
                tokenMetric(label: s.weekMetric, tokens: snapshot.totals.week)
                tokenMetric(label: s.monthMetric, tokens: snapshot.totals.month)
                tokenMetric(label: s.yearMetric, tokens: snapshot.totals.year)
            }
            .padding(.vertical, 4)
            .padding(.horizontal, 2)
        }
    }

    private func tokenMetric(label: String, tokens: Int64) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(label)
                .font(AppFontRegistry.font(size: 8, weight: .medium, style: appFontStyle))
                .foregroundStyle(UsagePalette.muted)
                .shadow(color: .black.opacity(0.45), radius: 1.5, x: 0, y: 0.5)
            Text(UsageFormatter.compactTokens(tokens))
                .font(AppFontRegistry.font(size: 16, weight: .bold, style: appFontStyle))
                .monospacedDigit()
                .foregroundStyle(UsagePalette.ink)
                .lineLimit(1)
                .minimumScaleFactor(0.6)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func shareSection(_ s: AppStrings, snapshot: UsageDashboardSnapshot) -> some View {
        let shares = snapshot.sourceShares(for: shareRange)
        let total = snapshot.totalTokens(for: shareRange)
        return VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 6) {
                Text(s.shareTitle)
                    .font(AppFontRegistry.font(size: 10.5, weight: .bold, style: appFontStyle))
                    .foregroundStyle(UsagePalette.ink.opacity(0.9))

                Spacer(minLength: 0)

                ForEach(UsageTimeRange.allCases) { range in
                    Button {
                        shareRange = range
                    } label: {
                        Text(range.rawValue)
                            .font(GlancePalette.monoFont(size: 8, weight: .bold, style: appFontStyle))
                            .foregroundStyle(shareRange == range ? Color.white : Color.white.opacity(0.80))
                            .padding(.horizontal, 5)
                            .padding(.vertical, 2)
                            .background(segmentedPillBackground(isSelected: shareRange == range))
                    }
                    .buttonStyle(.plain)
                }
            }

            GeometryReader { geo in
                let spacing: CGFloat = 4
                HStack(spacing: spacing) {
                    ForEach(shares) { slice in
                        shareSegment(s, slice: slice)
                            .frame(
                                width: max(
                                    2,
                                    (geo.size.width - spacing * CGFloat(max(0, shares.count - 1))) * slice.sharePercent / 100
                                )
                            )
                    }
                }
            }
            .frame(height: 36)

            HStack(spacing: 8) {
                ForEach(shares.prefix(4)) { slice in
                    HStack(spacing: 3) {
                        Circle()
                            .fill(sourceColor(slice.provider))
                            .frame(width: 4.5, height: 4.5)
                        Text(s.sourceShortName(slice.provider))
                            .foregroundStyle(UsagePalette.muted)
                            .shadow(color: .black.opacity(0.45), radius: 1.5, x: 0, y: 0.5)
                        Text("\(Int(slice.sharePercent.rounded()))%")
                            .foregroundStyle(UsagePalette.ink.opacity(0.9))
                            .shadow(color: .black.opacity(0.45), radius: 1.5, x: 0, y: 0.5)
                    }
                    .font(.system(size: 8.5, weight: .semibold, design: .rounded))
                    .lineLimit(1)
                }

                Spacer(minLength: 4)

                Text(s.totalTokens(UsageFormatter.compactTokens(total)))
                    .font(.system(size: 9, weight: .bold, design: .rounded))
                    .monospacedDigit()
                    .foregroundStyle(UsagePalette.ink.opacity(0.8))
                    .lineLimit(1)
                    .shadow(color: .black.opacity(0.45), radius: 1.5, x: 0, y: 0.5)
            }
            .minimumScaleFactor(0.72)
        }
    }

    private func shareSegment(_ s: AppStrings, slice: SourceShareSlice) -> some View {
        let color = sourceColor(slice.provider)
        let pct = Int(slice.sharePercent.rounded())
        return ZStack {
            RoundedRectangle(cornerRadius: 9, style: .continuous)
                .fill(
                    LinearGradient(
                        colors: [
                            color.opacity(0.78),
                            color.opacity(0.56)
                        ],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                )

            RoundedRectangle(cornerRadius: 9, style: .continuous)
                .fill(
                    LinearGradient(
                        colors: [
                            Color.white.opacity(0.18),
                            .clear
                        ],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                )
                .frame(height: 14)
                .frame(maxHeight: .infinity, alignment: .top)
                .clipShape(RoundedRectangle(cornerRadius: 9, style: .continuous))
                .allowsHitTesting(false)

            RoundedRectangle(cornerRadius: 9, style: .continuous)
                .stroke(
                    color.opacity(0.95),
                    lineWidth: 1.0
                )

            if slice.sharePercent >= 22 {
                Text("\(s.sourceShortName(slice.provider)) \(pct)%")
                    .font(.system(size: 7.5, weight: .bold, design: .rounded))
                    .foregroundStyle(Color.white.opacity(0.96))
                    .lineLimit(1)
                    .minimumScaleFactor(0.55)
                    .padding(.horizontal, 3)
            } else if slice.sharePercent >= 9 {
                Text("\(pct)%")
                    .font(.system(size: 7.5, weight: .bold, design: .rounded))
                    .foregroundStyle(Color.white.opacity(0.96))
                    .lineLimit(1)
            }
        }
    }

    private func activitySection(_ s: AppStrings, buckets: [DailyTokenBucket]) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 6) {
                Text(s.activityTitle)
                    .font(AppFontRegistry.font(size: 10.5, weight: .bold, style: appFontStyle))
                    .foregroundStyle(UsagePalette.ink.opacity(0.9))

                Spacer(minLength: 0)

                ForEach(HeatmapDisplayMode.allCases) { mode in
                    Button {
                        heatmapMode = mode
                    } label: {
                        Text(s.heatmapMode(mode))
                            .font(AppFontRegistry.font(size: 8, weight: .bold, style: appFontStyle))
                            .foregroundStyle(heatmapMode == mode ? Color.white : Color.white.opacity(0.80))
                            .padding(.horizontal, 5)
                            .padding(.vertical, 2)
                            .background(segmentedPillBackground(isSelected: heatmapMode == mode))
                    }
                    .buttonStyle(.plain)
                }
            }

            UsageHeatmapCanvas(buckets: buckets, mode: heatmapMode)
                .frame(height: 74)

            monthLabels(s, buckets: buckets)
        }
    }

    private func monthLabels(_ s: AppStrings, buckets: [DailyTokenBucket]) -> some View {
        let calendar = Calendar.current
        var labels: [(Int, String)] = []
        var lastMonth = -1
        if !buckets.isEmpty {
            for column in 0..<36 {
                let index = min(buckets.count - 1, column * 7 + 3)
                let month = calendar.component(.month, from: buckets[index].dayStart)
                if month != lastMonth {
                    labels.append((column, s.monthLabel(month)))
                    lastMonth = month
                }
            }
        }
        return HStack(spacing: 0) {
            ForEach(labels, id: \.0) { label in
                Text(label.1)
                    .font(AppFontRegistry.font(size: 7.5, weight: .medium, style: appFontStyle))
                    .foregroundStyle(UsagePalette.muted)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .shadow(color: .black.opacity(0.45), radius: 1.5, x: 0, y: 0.5)
            }
        }
    }

    private func compactList(_ s: AppStrings, snapshot: UsageDashboardSnapshot) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            ForEach(snapshot.providers) { provider in
                let percentWindows = provider.windows.filter { $0.remainingPercent != nil }
                let isBalanceOnly = provider.provider == .deepseek || percentWindows.isEmpty
                VStack(alignment: .leading, spacing: 6) {
                    HStack(spacing: 6) {
                        AgentIconView(agent: provider.provider.agentKind, size: 15)
                        Text(provider.displayName)
                            .font(AppFontRegistry.font(size: 11.5, weight: .bold, style: appFontStyle))
                            .foregroundStyle(UsagePalette.ink)
                        if let plan = provider.planLabel {
                            Text(plan)
                                .font(.system(size: 8, weight: .semibold))
                                .foregroundStyle(UsagePalette.muted)
                        }
                        Spacer(minLength: 0)
                        if isBalanceOnly, let balance = provider.balanceAmount {
                            Text("\(s.balanceShort) \(UsageFormatter.currency(balance, code: provider.balanceCurrency ?? "USD"))")
                                .font(AppFontRegistry.font(size: 10, weight: .bold, style: appFontStyle))
                                .monospacedDigit()
                                .foregroundStyle(UsagePalette.ink.opacity(0.9))
                        }
                    }

                    if !isBalanceOnly {
                        VStack(spacing: 5) {
                            ForEach(percentWindows) { window in
                                compactWindowRow(s, window: window)
                            }
                        }
                        .padding(8)
                        .background(recessedQuotaCard)
                    }
                }
            }
        }
    }

    private func compactWindowRow(_ s: AppStrings, window: QuotaWindowMetric) -> some View {
        let remaining = window.remainingPercent ?? 0
        let tint = quotaColor(percent: remaining)
        let countdown = UsageFormatter.resetCountdown(from: now, to: window.resetsAt)
        let countdownText = countdown == "soon" ? s.soonLabel : (countdown ?? "—")
        return HStack(spacing: 7) {
            Text(s.windowLabel(window.label))
                .font(AppFontRegistry.font(size: 9.5, weight: .semibold, style: appFontStyle))
                .foregroundStyle(UsagePalette.ink.opacity(0.85))
                .frame(width: 58, alignment: .leading)
                .lineLimit(1)
                .minimumScaleFactor(0.7)

            Text(countdownText)
                .font(GlancePalette.monoFont(size: 8.5, weight: .medium, style: appFontStyle))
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
                .font(AppFontRegistry.font(size: 10, weight: .bold, style: appFontStyle))
                .monospacedDigit()
                .foregroundStyle(UsagePalette.ink)
                .frame(width: 30, alignment: .trailing)
        }
    }

    private func detailView(
        _ s: AppStrings,
        provider: ProviderUsageSummary,
        snapshot: UsageDashboardSnapshot
    ) -> some View {
        let percentWindows = provider.windows.filter { $0.remainingPercent != nil }
        let primary = percentWindows.first(where: \.isPrimaryWindow) ?? percentWindows.first
        let remaining = primary?.remainingPercent
        let countdown = UsageFormatter.resetCountdown(from: now, to: primary?.resetsAt)
        let countdownText = countdown == "soon" ? s.soonLabel : countdown
        let percentText = remaining.map { "\(Int($0.rounded()))%" } ?? UsageFormatter.compactTokens(provider.monthTokens)
        let title = quotaTitle(s, provider: provider, window: primary)
        let maxMonthTokens = snapshot.providers.map(\.monthTokens).max() ?? 0
        let tint = provider.hasLiveQuota
            ? quotaColor(percent: remaining ?? 0)
            : UsageProviderPalette.color(for: provider.provider)
        let barProgress = remaining.map { max(0.02, $0 / 100) }
            ?? (provider.hasLiveQuota ? 0.35 : localArc(provider: provider, maxMonthTokens: maxMonthTokens))
        let usedLabel = usedText(s, provider: provider, window: primary)

        return VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 6) {
                AgentIconView(agent: provider.provider.agentKind, size: 16)
                Text(provider.displayName)
                    .font(AppFontRegistry.font(size: 14, weight: .bold, style: appFontStyle))
                    .foregroundStyle(UsagePalette.ink)
                if !provider.hasLiveQuota {
                    Text(s.localTelemetry)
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
                        if let countdownText {
                            Text(s.resetsIn(countdownText))
                                .font(.system(size: 8, weight: .medium, design: .monospaced))
                                .foregroundStyle(UsagePalette.muted)
                        }
                    }

                    HStack(alignment: .firstTextBaseline, spacing: 4) {
                        Text(percentText)
                            .font(AppFontRegistry.font(size: 26, weight: .bold, style: appFontStyle))
                            .monospacedDigit()
                            .foregroundStyle(UsagePalette.ink)
                            .lineLimit(1)
                            .minimumScaleFactor(0.7)
                        if remaining != nil {
                            Text(s.leftLabel)
                                .font(.system(size: 10.5, weight: .medium))
                                .foregroundStyle(UsagePalette.muted)
                        }
                        Spacer(minLength: 0)
                        Text(usedLabel)
                            .font(.system(size: 9, weight: .semibold))
                            .foregroundStyle(UsagePalette.muted)
                    }

                    GeometryReader { geo in
                        ZStack(alignment: .leading) {
                            Capsule()
                                .fill(Color.white.opacity(0.09))
                            Capsule()
                                .fill(tint)
                                .frame(width: geo.size.width * barProgress)
                                .shadow(color: tint.opacity(0.55), radius: 3)
                        }
                    }
                    .frame(height: 6)

                    HStack(spacing: 6) {
                        detailMetric(label: s.latestTokensLabel, tokens: provider.latestTokens)
                        detailMetric(label: s.monthTokensLabel, tokens: provider.monthTokens)
                        detailMetric(label: s.totalTokensLabel, tokens: provider.totalTokens)
                    }
                    .padding(.top, 2)
                }
                .frame(maxWidth: .infinity)

                VStack(alignment: .leading, spacing: 5) {
                    Text(s.accountLabel)
                        .font(.system(size: 8.5, weight: .semibold))
                        .foregroundStyle(UsagePalette.muted)
                    Text(provider.planLabel ?? s.localLabel)
                        .font(.system(size: 12, weight: .bold, design: .rounded))
                        .foregroundStyle(UsagePalette.ink)
                        .lineLimit(1)

                    Divider().overlay(Color.white.opacity(0.08))

                    HStack {
                        Text(s.creditsLabel)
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
                        Text(s.quotaResetLabel)
                            .font(.system(size: 8.5, weight: .medium))
                            .foregroundStyle(UsagePalette.muted)
                        Spacer(minLength: 0)
                        Text(s.quotaResetCount(provider.quotaResetCountText ?? countdownText ?? s.activeLabel))
                            .font(.system(size: 9, weight: .semibold, design: .rounded))
                            .foregroundStyle(UsagePalette.ink.opacity(0.82))
                            .lineLimit(1)
                    }
                }
                .padding(9)
                .frame(width: 142, alignment: .leading)
                .background(recessedQuotaCard)
            }

            costEstimate(s, provider: provider)
            activitySection(s, buckets: provider.dailyBuckets)
        }
    }

    private func usedText(
        _ s: AppStrings,
        provider: ProviderUsageSummary,
        window: QuotaWindowMetric?
    ) -> String {
        if provider.hasLiveQuota, let used = window?.usedPercent {
            return s.usedPercentText(Int(used.rounded()))
        }
        return window?.usedText ?? "—"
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

    private func costEstimate(_ s: AppStrings, provider: ProviderUsageSummary) -> some View {
        let buckets = Array(provider.dailyBuckets.suffix(18))
        let values = buckets.map(\.costUSD)
        let maxValue = values.max() ?? 0
        return HStack(alignment: .center, spacing: 8) {
            VStack(alignment: .leading, spacing: 2) {
                Text(s.costEstimate)
                    .font(.system(size: 9, weight: .semibold))
                    .foregroundStyle(UsagePalette.muted)
                Text(UsageFormatter.currency(provider.estimatedCost30dUSD))
                    .font(AppFontRegistry.font(size: 20, weight: .bold, style: appFontStyle))
                    .monospacedDigit()
                    .foregroundStyle(UsagePalette.ink)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                Text(s.days30)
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
                Text(s.latestLabel)
                    .font(.system(size: 8, weight: .medium))
                    .foregroundStyle(UsagePalette.muted)
                Text(UsageFormatter.currency(provider.estimatedCostLatestUSD))
                    .font(AppFontRegistry.font(size: 16, weight: .bold, style: appFontStyle))
                    .monospacedDigit()
                    .foregroundStyle(UsagePalette.ink)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                Text(s.estimatedLabel)
                    .font(.system(size: 7.5, weight: .medium))
                    .foregroundStyle(UsagePalette.muted)
            }
        }
        .padding(9)
        .background(recessedQuotaCard)
    }

    private func footerBar(_ s: AppStrings, snapshot: UsageDashboardSnapshot) -> some View {
        HStack(spacing: 6) {
            Text(
                selectedProvider == nil
                    ? s.sourcesCount(snapshot.providers.count)
                    : s.updatedAt(GlancePalette.formattedClock(snapshot.updatedAt))
            )
            .font(AppFontRegistry.font(size: 8.5, weight: .medium, style: appFontStyle))
            .foregroundStyle(UsagePalette.muted)
            .shadow(color: .black.opacity(0.45), radius: 1.5, x: 0, y: 0.5)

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
            .help(s.refreshHelp)

            if let onOpenControls {
                Button {
                    onOpenControls()
                } label: {
                    Image(systemName: "gearshape")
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
                .help(s.openControlsHelp)
            }
        }
    }

    private func scanningState(_ s: AppStrings) -> some View {
        VStack(spacing: 6) {
            Circle()
                .fill(Color.white.opacity(0.14))
                .frame(width: 6, height: 6)
            Text(s.scanning)
                .font(AppFontRegistry.font(size: 10, weight: .medium, style: appFontStyle))
                .foregroundStyle(UsagePalette.muted)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 34)
    }

    private var recessedQuotaCard: some View {
        RoundedRectangle(cornerRadius: 14, style: .continuous)
            .fill(Color.black.opacity(0.36))
            .overlay(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .stroke(Color.white.opacity(0.12), lineWidth: 0.75)
            )
            .overlay(alignment: .top) {
                LinearGradient(
                    colors: [
                        Color.white.opacity(0.06),
                        .clear
                    ],
                    startPoint: .top,
                    endPoint: .bottom
                )
                .frame(height: 12)
                .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                .allowsHitTesting(false)
            }
    }

    private func quotaTitle(
        _ s: AppStrings,
        provider: ProviderUsageSummary,
        window: QuotaWindowMetric?
    ) -> String {
        guard provider.hasLiveQuota else { return s.activity7d }
        guard let label = window?.label else { return s.quotaLabel }
        if label.localizedCaseInsensitiveContains("week") { return s.weeklyQuota }
        if label.localizedCaseInsensitiveContains("month") { return s.monthlyQuota }
        if label.localizedCaseInsensitiveContains("30d") { return s.monthlyQuota }
        return s.quotaWindowTitle(label)
    }

    private func quotaColor(percent: Double) -> Color {
        if percent >= 40 { return UsagePalette.emerald }
        if percent >= 16 { return UsagePalette.amber }
        return UsagePalette.coral
    }

    private func sourceColor(_ provider: UsageProviderID) -> Color {
        UsageProviderPalette.color(for: provider)
    }

    private func segmentedPillBackground(isSelected: Bool) -> some View {
        let fill = isSelected ? Color.white.opacity(0.22) : Color.black.opacity(0.28)
        let stroke = isSelected ? Color.white.opacity(0.32) : Color.white.opacity(0.14)
        return Capsule()
            .fill(fill)
            .overlay(Capsule().stroke(stroke, lineWidth: 0.6))
    }

    private func localArc(provider: ProviderUsageSummary, maxMonthTokens: Int64) -> Double {
        UsageProviderPalette.localArc(tokens: provider.monthTokens, maxTokens: maxMonthTokens)
    }
}

enum UsageProviderPalette {
    static func color(for provider: UsageProviderID) -> Color {
        switch provider {
        case .codex: return Color(hex: 0x2B90FF)
        case .deepseek: return Color(hex: 0x00D2D3)
        case .claudeCode: return Color(hex: 0xFF9F1C)
        case .antigravity: return Color(hex: 0xA855F7)
        case .cursor: return Color(hex: 0x10E57A)
        case .kimiCode: return Color(hex: 0xFB4B7C)
        }
    }

    static func localArc(tokens: Int64, maxTokens: Int64) -> Double {
        guard tokens > 0, maxTokens > 1 else { return 0.20 }
        let ratio = log10(Double(tokens)) / log10(Double(maxTokens))
        return min(0.92, max(0.20, 0.20 + 0.72 * ratio))
    }
}

private enum UsagePalette {
    static let ink = Color(hex: 0xF5F7FA)
    static let muted = Color.white.opacity(0.78)
    static let emerald = Color(hex: 0x00EE4E)
    static let amber = Color(hex: 0xD4D91E)
    static let coral = Color(hex: 0xF04438)
    static let mint = Color(hex: 0xB8FFD2)
    static let greenStroke = Color(hex: 0x22D867)
    static let track = Color.white.opacity(0.11)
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
                context.fill(path, with: .color(Color.black.opacity(0.26)))
                let raw = index < values.count ? values[index] : 0
                let intensity = maxValue > 0 ? raw / maxValue : 0
                let columnFade = 0.45 + 0.55 * min(1, Double(column) / 6.0)
                if intensity >= 0.9 {
                    context.drawLayer { layer in
                        layer.addFilter(.shadow(color: .white.opacity(0.5), radius: cell * 0.5))
                        layer.fill(path, with: .color(Color.white.opacity(columnFade)))
                    }
                } else {
                    let low = 0.08 + 0.12 * intensity
                    let alpha = min(0.85, low + 0.5 * pow(intensity, 0.85))
                    context.fill(path, with: .color(Color.white.opacity(alpha * columnFade)))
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
