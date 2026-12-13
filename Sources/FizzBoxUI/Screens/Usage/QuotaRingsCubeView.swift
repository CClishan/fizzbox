import FizzBoxCore
import SwiftUI

public struct QuotaRingsCubeView: View {
    @Environment(\.appFontStyle) private var appFontStyle

    public var usage: UsageDashboardSnapshot?
    public var now: Date
    public var isGlassBackdrop: Bool
    public var language: AppLanguage

    public init(
        usage: UsageDashboardSnapshot?,
        now: Date,
        isGlassBackdrop: Bool = true,
        language: AppLanguage = .zhHans
    ) {
        self.usage = usage
        self.now = now
        self.isGlassBackdrop = isGlassBackdrop
        self.language = language
    }

    public var body: some View {
        let strings = AppStrings(language)
        return GeometryReader { geo in
            let s = GlancePalette.scale(for: geo.size.height + 5)
            VStack(spacing: 0) {
                header(scale: s, strings: strings)

                if let usage, !usage.providers.isEmpty {
                    Spacer(minLength: 2 * s)
                    grid(snapshot: usage, scale: s, width: geo.size.width)
                    Spacer(minLength: 2 * s)
                    footer(snapshot: usage, scale: s, strings: strings)
                } else {
                    Spacer()
                    emptyState(scale: s, strings: strings)
                    Spacer()
                }
            }
            .padding(.horizontal, 10 * s)
            .padding(.vertical, 9 * s)
        }
    }

    private func header(scale s: CGFloat, strings: AppStrings) -> some View {
        HStack(spacing: 4 * s) {
            Text(strings.quotaHeader)
                .font(GlancePalette.monoFont(size: max(6.5, 7.5 * s), weight: .bold, style: appFontStyle))
                .tracking(0.8)
                .foregroundStyle(Color.white.opacity(0.55))

            Circle()
                .fill(usage == nil ? Color.white.opacity(0.28) : Color(hex: 0x22D867))
                .frame(width: max(4, 4.5 * s), height: max(4, 4.5 * s))
                .shadow(color: Color(hex: 0x22D867).opacity(usage == nil ? 0 : 0.6), radius: 2 * s)

            Spacer(minLength: 0)

            Image(systemName: "arrow.up.left.and.arrow.down.right")
                .font(AppFontRegistry.font(size: max(7, 8 * s), weight: .semibold, style: appFontStyle))
                .foregroundStyle(Color.white.opacity(0.45))
        }
    }

    private func grid(
        snapshot: UsageDashboardSnapshot,
        scale s: CGFloat,
        width: CGFloat
    ) -> some View {
        let providers = Array(snapshot.providers.prefix(4))
        let maxMonthTokens = snapshot.providers.map(\.monthTokens).max() ?? 0
        let spacing = 6 * s
        let cellWidth = max(28, (width - 20 * s - spacing) / 2)
        let diameter = max(30, min(50 * s, cellWidth * 0.72))

        return LazyVGrid(
            columns: [
                GridItem(.flexible(), spacing: spacing),
                GridItem(.flexible(), spacing: spacing)
            ],
            spacing: 5 * s
        ) {
            ForEach(providers) { provider in
                providerCell(
                    provider: provider,
                    diameter: diameter,
                    scale: s,
                    maxMonthTokens: maxMonthTokens
                )
            }
        }
    }

    private func providerCell(
        provider: ProviderUsageSummary,
        diameter: CGFloat,
        scale s: CGFloat,
        maxMonthTokens: Int64
    ) -> some View {
        let primary = provider.windows.first(where: \.isPrimaryWindow) ?? provider.windows.first
        let remaining = primary?.remainingPercent
        let isBalance = provider.provider == .deepseek && provider.balanceAmount != nil
        let usesLocalActivity = !provider.hasLiveQuota
        let progress = max(0, min(1, (remaining ?? 0) / 100))
        let tint: Color = usesLocalActivity
            ? UsageProviderPalette.color(for: provider.provider)
            : ringColor(percent: remaining ?? 0)
        let arc = usesLocalActivity
            ? UsageProviderPalette.localArc(tokens: provider.monthTokens, maxTokens: maxMonthTokens)
            : max(0.02, progress)

        return VStack(spacing: 2 * s) {
            ZStack {
                Circle()
                    .stroke(Color.white.opacity(0.10), lineWidth: max(2, 4.2 * s))

                Circle()
                    .trim(from: 0, to: arc)
                    .stroke(
                        tint,
                        style: StrokeStyle(lineWidth: max(2, 4.2 * s), lineCap: .round)
                    )
                    .rotationEffect(.degrees(-90))
                    .shadow(color: tint.opacity(0.5), radius: 2.5 * s)

                Text(ringText(provider: provider, primary: primary, isBalance: isBalance))
                    .font(AppFontRegistry.font(size: max(8, 12 * s), weight: .bold, style: appFontStyle))
                    .monospacedDigit()
                    .foregroundStyle(Color(hex: 0xF5F7FA))
                    .lineLimit(1)
                    .minimumScaleFactor(0.55)
                    .padding(.horizontal, 3 * s)
            }
            .frame(width: diameter, height: diameter)

            HStack(spacing: 3 * s) {
                Text(provider.provider.shortName)
                    .font(AppFontRegistry.font(size: max(6.5, 8 * s), weight: .semibold, style: appFontStyle))
                    .foregroundStyle(Color.white.opacity(0.66))
                    .lineLimit(1)

                if provider.windows.filter({ $0.remainingPercent != nil }).count > 1 {
                    HStack(spacing: 1.5 * s) {
                        ForEach(provider.windows.filter { $0.remainingPercent != nil }) { window in
                            Circle()
                                .fill(ringColor(percent: window.remainingPercent ?? 0))
                                .frame(width: 2.6 * s, height: 2.6 * s)
                        }
                    }
                }
            }
        }
        .frame(maxWidth: .infinity)
    }

    private func footer(
        snapshot: UsageDashboardSnapshot,
        scale s: CGFloat,
        strings: AppStrings
    ) -> some View {
        let cost = snapshot.providers.first(where: \.isPrimary)?.estimatedCost30dUSD ?? 0
        return HStack(spacing: 4 * s) {
            Text(strings.activityToday(UsageFormatter.compactTokens(snapshot.totals.day)))
                .font(AppFontRegistry.font(size: max(6.5, 8 * s), weight: .semibold, style: appFontStyle))
                .foregroundStyle(Color.white.opacity(0.52))

            Spacer(minLength: 0)

            Text(cost > 0 ? UsageFormatter.currency(cost) : strings.activity30d(UsageFormatter.compactTokens(snapshot.totals.month)))
                .font(AppFontRegistry.font(size: max(6.5, 8 * s), weight: .bold, style: appFontStyle))
                .monospacedDigit()
                .foregroundStyle(Color.white.opacity(0.82))
        }
    }

    private func emptyState(scale s: CGFloat, strings: AppStrings) -> some View {
        VStack(spacing: 5 * s) {
            Circle()
                .fill(Color.white.opacity(0.12))
                .frame(width: max(5, 6 * s), height: max(5, 6 * s))
            Text(strings.scanning)
                .font(AppFontRegistry.font(size: max(7, 8.5 * s), weight: .medium, style: appFontStyle))
                .foregroundStyle(Color.white.opacity(0.58))
        }
    }

    private func ringText(
        provider: ProviderUsageSummary,
        primary: QuotaWindowMetric?,
        isBalance: Bool
    ) -> String {
        if isBalance, let balance = provider.balanceAmount {
            return UsageFormatter.currency(balance, code: provider.balanceCurrency ?? "USD")
                .replacingOccurrences(of: ".00", with: "")
        }
        if !provider.hasLiveQuota {
            return UsageFormatter.compactTokens(provider.monthTokens)
        }
        if let remaining = primary?.remainingPercent {
            return "\(Int(remaining.rounded()))%"
        }
        return UsageFormatter.compactTokens(provider.monthTokens)
    }

    private func ringColor(percent: Double) -> Color {
        if percent >= 40 { return Color(hex: 0x22D867) }
        if percent >= 16 { return Color(hex: 0xF5A623) }
        return Color(hex: 0xFF5247)
    }
}
