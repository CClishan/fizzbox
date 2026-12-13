import FizzBoxCore
import SwiftUI

public struct TokenActivityCubeView: View {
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
            VStack(alignment: .leading, spacing: 0) {
                header(scale: s, strings: strings)

                if let usage, !usage.providers.isEmpty {
                    Spacer(minLength: 3 * s)
                    shareBar(snapshot: usage, scale: s, strings: strings)
                    Spacer(minLength: 6 * s)
                    heatmap(snapshot: usage, scale: s)
                } else {
                    Spacer()
                    Text(strings.scanning)
                        .font(AppFontRegistry.font(size: max(7, 8.5 * s), weight: .medium, style: appFontStyle))
                        .foregroundStyle(Color.white.opacity(0.58))
                    Spacer()
                }
            }
            .padding(.horizontal, 10 * s)
            .padding(.vertical, 9 * s)
        }
    }

    private func header(scale s: CGFloat, strings: AppStrings) -> some View {
        VStack(alignment: .leading, spacing: 2 * s) {
            HStack(spacing: 5 * s) {
                Text(strings.tokensHeader)
                    .font(GlancePalette.monoFont(size: max(6.5, 7.5 * s), weight: .bold, style: appFontStyle))
                    .tracking(0.8)
                    .foregroundStyle(Color.white.opacity(0.55))

                Spacer(minLength: 0)

                HStack(spacing: 3 * s) {
                    Text("1D")
                        .font(GlancePalette.monoFont(size: max(6, 7 * s), weight: .bold, style: appFontStyle))
                        .foregroundStyle(Color.white.opacity(0.5))
                    Text(UsageFormatter.compactTokens(usage?.totals.day ?? 0))
                        .font(AppFontRegistry.font(size: max(6.5, 7.5 * s), weight: .bold, style: appFontStyle))
                        .monospacedDigit()
                        .foregroundStyle(Color.white.opacity(0.86))
                }
                .padding(.horizontal, 5 * s)
                .padding(.vertical, 2 * s)
                .background(
                    Capsule()
                        .fill(Color.white.opacity(0.08))
                        .overlay(Capsule().stroke(Color.white.opacity(0.14), lineWidth: 0.5))
                )
            }

            Text(UsageFormatter.compactTokens(usage?.totals.month ?? 0))
                .font(AppFontRegistry.font(size: max(14, 22 * s), weight: .bold, style: appFontStyle))
                .monospacedDigit()
                .foregroundStyle(Color.white)
                .lineLimit(1)
                .minimumScaleFactor(0.6)
        }
    }

    private func shareBar(
        snapshot: UsageDashboardSnapshot,
        scale s: CGFloat,
        strings: AppStrings
    ) -> some View {
        let shares = snapshot.sourceShares(for: .month)
        let spacing = 2 * s
        return VStack(alignment: .leading, spacing: 4 * s) {
            GeometryReader { geo in
                HStack(spacing: spacing) {
                    ForEach(shares) { slice in
                        let color = sourceColor(slice.provider)
                        RoundedRectangle(cornerRadius: 2 * s, style: .continuous)
                            .fill(
                                LinearGradient(
                                    colors: [
                                        color.opacity(0.96),
                                        color.opacity(0.62)
                                    ],
                                    startPoint: .top,
                                    endPoint: .bottom
                                )
                            )
                            .overlay(
                                RoundedRectangle(cornerRadius: 2 * s, style: .continuous)
                                    .stroke(
                                        LinearGradient(
                                            colors: [
                                                Color.white.opacity(0.45),
                                                color.opacity(0.90)
                                            ],
                                            startPoint: .top,
                                            endPoint: .bottom
                                        ),
                                        lineWidth: 0.75
                                    )
                            )
                            .frame(width: max(1, (geo.size.width - spacing * CGFloat(max(0, shares.count - 1))) * slice.sharePercent / 100))
                    }
                }
                .frame(height: 14 * s)
            }
            .frame(height: 14 * s)

            Text(legend(shares: shares, strings: strings))
                .font(AppFontRegistry.font(size: max(6.5, 7.5 * s), weight: .medium, style: appFontStyle))
                .foregroundStyle(Color.white.opacity(0.56))
                .lineLimit(1)
                .minimumScaleFactor(0.6)
        }
    }

    private func legend(shares: [SourceShareSlice], strings: AppStrings) -> String {
        shares.prefix(3)
            .map { "\(strings.sourceShortName($0.provider)) \(Int($0.sharePercent.rounded()))%" }
            .joined(separator: " · ")
    }

    private func heatmap(snapshot: UsageDashboardSnapshot, scale s: CGFloat) -> some View {
        let buckets = Array(snapshot.dailyHeatmap.suffix(126))
        let maxTokens = buckets.map(\.tokens).max() ?? 0
        return Canvas { context, size in
            let columns = 18
            let rows = 7
            let gap = max(1, 1.6 * s)
            let cell = min(
                (size.width - gap * CGFloat(columns - 1)) / CGFloat(columns),
                (size.height - gap * CGFloat(rows - 1)) / CGFloat(rows)
            )
            guard cell > 0 else { return }
            let radius = cell * 0.22
            for index in 0..<(columns * rows) {
                let column = index / rows
                let row = index % rows
                let origin = CGPoint(
                    x: CGFloat(column) * (cell + gap),
                    y: CGFloat(row) * (cell + gap)
                )
                let bucketIndex = column * rows + row
                let tokens = bucketIndex < buckets.count ? buckets[bucketIndex].tokens : 0
                let intensity = maxTokens > 0 ? Double(tokens) / Double(maxTokens) : 0
                let rect = CGRect(origin: origin, size: CGSize(width: cell, height: cell))
                let path = Path(roundedRect: rect, cornerRadius: radius)
                let base = isGlassBackdrop ? 0.06 : 0.08
                if intensity >= 0.88 {
                    context.drawLayer { layer in
                        layer.addFilter(.shadow(color: .white.opacity(0.55), radius: cell * 0.55))
                        layer.fill(path, with: .color(.white))
                    }
                } else {
                    context.fill(
                        path,
                        with: .color(Color.white.opacity(base + (1 - base) * pow(intensity, 0.8)))
                    )
                }
            }
        }
    }

    private func sourceColor(_ provider: UsageProviderID) -> Color {
        UsageProviderPalette.color(for: provider)
    }
}
