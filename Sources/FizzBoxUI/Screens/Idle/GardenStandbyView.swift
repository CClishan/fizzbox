import FizzBoxCore
import SwiftUI

/// Garden standby: `HH:mm` + date, hero `N grown` from `stats.completedCount`,
/// colorful swaying pixel wildflowers, and `M asked you` in warm orange if > 0.
public struct GardenStandbyView: View {
    public let stats: DailyStats
    public let now: Date
    public var isLiveAnimated: Bool
    public var isGlassBackdrop: Bool

    public init(stats: DailyStats, now: Date, isLiveAnimated: Bool = true, isGlassBackdrop: Bool = false) {
        self.stats = stats
        self.now = now
        self.isLiveAnimated = isLiveAnimated
        self.isGlassBackdrop = isGlassBackdrop
    }

    public var body: some View {
        GeometryReader { proxy in
            let side = min(proxy.size.width, proxy.size.height)
            let s = GlancePalette.scale(for: side)

            ZStack {
                if isGlassBackdrop {
                    Color(hex: 0x050908).opacity(0.16)
                } else {
                    LinearGradient(
                        colors: [
                            GlancePalette.oledBlack,
                            Color(hex: 0x070B08)
                        ],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                }

                if isLiveAnimated {
                    TimelineView(.animation(minimumInterval: 1.0 / 30.0)) { context in
                        gardenBody(scale: s, phase: context.date.timeIntervalSinceReferenceDate)
                    }
                } else {
                    gardenBody(scale: s, phase: now.timeIntervalSinceReferenceDate)
                }
            }
        }
    }

    @ViewBuilder
    private func gardenBody(scale s: CGFloat, phase: Double) -> some View {
        let pad = 14 * s
        let flowerCount = max(3, min(7, stats.completedCount))

        ZStack {
            Canvas { context, size in
                drawWildflowers(in: &context, size: size, scale: s, phase: phase, count: flowerCount)
            }

            VStack(alignment: .leading, spacing: 0) {
                HStack {
                    Text(GlancePalette.formattedClock(now))
                        .font(GlancePalette.monoFont(size: 11.5 * s, weight: .semibold))
                        .monospacedDigit()
                        .foregroundStyle(GlancePalette.creamInk.opacity(0.92))

                    Spacer()

                    Text(GlancePalette.formattedMonthDay(now))
                        .font(GlancePalette.uiFont(size: 11 * s, weight: .medium))
                        .foregroundStyle(GlancePalette.slateTimePhrase)
                }

                Spacer().frame(height: 10 * s)

                HStack(alignment: .firstTextBaseline, spacing: 5 * s) {
                    Text("\(stats.completedCount)")
                        .font(GlancePalette.heroFont(size: 32 * s))
                        .monospacedDigit()
                        .foregroundStyle(GlancePalette.allSetLime)
                    Text("grown")
                        .font(GlancePalette.heroFont(size: 24 * s))
                        .tracking(-0.6 * s)
                        .foregroundStyle(GlancePalette.creamInk)
                }

                if stats.askedYouCount > 0 {
                    Text("\(stats.askedYouCount) asked you")
                        .font(GlancePalette.uiFont(size: 11 * s, weight: .bold))
                        .foregroundStyle(GlancePalette.yourTurnCoral)
                        .padding(.top, 3 * s)
                }

                Spacer()
            }
            .padding(pad)
        }
    }

    private func drawWildflowers(
        in context: inout GraphicsContext,
        size: CGSize,
        scale s: CGFloat,
        phase: Double,
        count: Int
    ) {
        let px = max(2.4, 3.0 * s)
        // Rich soil bed along bottom
        let cols = Int(ceil(size.width / px))
        for c in 0..<cols {
            let grassRect = CGRect(x: CGFloat(c) * px, y: size.height - px * 2, width: px * 0.94, height: px * 0.94)
            context.fill(Path(grassRect), with: .color(Color(hex: 0x1B4D30)))
            let soilRect = CGRect(x: CGFloat(c) * px, y: size.height - px, width: px * 0.94, height: px * 0.94)
            context.fill(Path(soilRect), with: .color(Color(hex: 0x10291B)))
        }

        let bloomColors: [Color] = [
            Color(hex: 0xFF7A59),
            Color(hex: 0xFACC15),
            Color(hex: 0xE39BFF),
            Color(hex: 0x67E8F9),
            Color(hex: 0x9D9BFF),
            Color(hex: 0x7FE65A),
            Color(hex: 0xFB7185)
        ]

        let spacing = size.width / CGFloat(count + 1)
        let groundY = size.height - px * 2
        let heightPattern = [9, 17, 12, 20, 10, 16, 14]

        for i in 0..<count {
            let xCenter = spacing * CGFloat(i + 1)
            let stemHeight = heightPattern[i % heightPattern.count]
            let sway = CGFloat(sin(phase * 1.65 + Double(i) * 1.15)) * px * (0.45 + Double(stemHeight) * 0.025)

            // Stem
            for h in 0..<stemHeight {
                let frac = CGFloat(h) / CGFloat(stemHeight)
                let sx = xCenter + sway * frac
                let sy = groundY - CGFloat(h + 1) * px
                let stemColor = h < 3 ? Color(hex: 0x227942) : Color(hex: 0x34AC62)
                let stemRect = CGRect(x: sx - px * 0.5, y: sy, width: px * 0.92, height: px * 0.92)
                context.fill(Path(stemRect), with: .color(stemColor))

                // Alternating leaves
                if h == stemHeight / 3 || (stemHeight > 13 && h == (stemHeight * 2) / 3) {
                    let leafDir: CGFloat = (i + h).isMultiple(of: 2) ? 1 : -1
                    let leafRect = CGRect(x: sx - px * 0.5 + leafDir * px, y: sy, width: px * 0.92, height: px * 0.92)
                    context.fill(Path(leafRect), with: .color(Color(hex: 0x4ADE80)))
                    if stemHeight > 15 {
                        let tipRect = CGRect(x: sx - px * 0.5 + leafDir * px * 2, y: sy - px * 0.3, width: px * 0.78, height: px * 0.78)
                        context.fill(Path(tipRect), with: .color(Color(hex: 0x22C55E)))
                    }
                }
            }

            // Fuller layered blossom crown
            let headX = xCenter + sway - px * 0.5
            let headY = groundY - CGFloat(stemHeight + 1) * px
            let petalColor = bloomColors[i % bloomColors.count]
            let isLushCrown = i.isMultiple(of: 2) && stemHeight >= 12
            let petals: [(Int, Int)] = isLushCrown
                ? [(-1, -1), (0, -1), (1, -1), (-1, 0), (1, 0), (-1, 1), (0, 1), (1, 1), (0, -2), (-2, 0), (2, 0)]
                : [(0, -1), (-1, 0), (1, 0), (0, 1), (-1, -1), (1, -1)]
            for (dx, dy) in petals {
                let pRect = CGRect(
                    x: headX + CGFloat(dx) * px,
                    y: headY + CGFloat(dy) * px,
                    width: px * 0.94,
                    height: px * 0.94
                )
                let shade = (abs(dx) + abs(dy) > 1) ? petalColor.opacity(0.84) : petalColor
                context.fill(Path(pRect), with: .color(shade))
            }
            let centerRect = CGRect(x: headX, y: headY, width: px * 0.94, height: px * 0.94)
            context.fill(Path(centerRect), with: .color(Color(hex: 0xFEF08A)))
        }
    }
}
