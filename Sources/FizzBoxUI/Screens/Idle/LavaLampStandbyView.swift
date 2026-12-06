import FizzBoxCore
import SwiftUI

/// 20x16 DotMatrixCanvas glowing amber/orange/gold metaballs smoothly floating and merging,
/// with top `HH:mm` + `cpu XX%` telemetry.
public struct LavaLampStandbyView: View {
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
                    Color.clear
                } else {
                    GlancePalette.oledBlack
                }

                if isLiveAnimated {
                    TimelineView(.animation(minimumInterval: 1.0 / 30.0)) { context in
                        lavaBody(scale: s, phase: context.date.timeIntervalSinceReferenceDate)
                    }
                } else {
                    lavaBody(scale: s, phase: now.timeIntervalSinceReferenceDate)
                }
            }
        }
    }

    @ViewBuilder
    private func lavaBody(scale s: CGFloat, phase: Double) -> some View {
        let pad = 13 * s
        let speedScale = 0.65 + Double(min(100, max(0, stats.cpuUsagePercent))) / 90.0

        ZStack {
            DotMatrixCanvas(columns: 20, rows: 16, dotShape: .circle, dotFillRatio: 0.68) { col, row in
                sampleLavaDot(col: col, row: row, phase: phase * speedScale)
            }
            .padding(.horizontal, 8 * s)
            .padding(.top, 26 * s)
            .padding(.bottom, 8 * s)

            VStack {
                HStack {
                    Text(GlancePalette.formattedClock(now))
                        .font(GlancePalette.monoFont(size: 11.5 * s, weight: .semibold))
                        .monospacedDigit()
                        .foregroundStyle(GlancePalette.creamInk.opacity(0.92))

                    Spacer()

                    Text("cpu \(stats.cpuUsagePercent)%")
                        .font(GlancePalette.monoFont(size: 10.5 * s, weight: .semibold))
                        .monospacedDigit()
                        .foregroundStyle(Color(hex: 0xFFB347))
                }
                Spacer()
            }
            .padding(pad)
        }
    }

    private func sampleLavaDot(col: Int, row: Int, phase: Double) -> DotMatrixSample? {
        let x = Double(col) + 0.5
        let y = Double(row) + 0.5

        // 4 organic drifting metaballs distributed across the vessel
        let blobs: [(Double, Double, Double)] = [
            (6.0 + 4.8 * sin(phase * 0.62 + 0.4), 4.6 + 2.8 * cos(phase * 0.43 + 1.2), 2.7),
            (13.8 - 4.4 * cos(phase * 0.51 + 2.1), 8.2 + 3.4 * sin(phase * 0.57 + 0.7), 2.9),
            (8.2 + 4.2 * sin(phase * 0.49 + 3.6), 11.4 - 2.9 * cos(phase * 0.66 + 1.9), 2.6),
            (12.2 + 3.0 * cos(phase * 0.77 + 0.9), 3.6 + 2.2 * sin(phase * 0.61 + 2.7), 2.3)
        ]

        var field = 0.0
        for (bx, by, radius) in blobs {
            let dx = x - bx
            let dy = (y - by) * 1.15
            let distSq = dx * dx + dy * dy + 0.35
            field += (radius * radius) / distSq
        }

        // Bottom thermal pool warmth
        field += max(0.0, (Double(row) - 13.0) * 0.18)

        guard field > 0.84 else { return nil }
        let intensity = min(1.0, (field - 0.84) / 1.05)

        let color: Color
        if field > 1.75 {
            color = Color(hex: 0xFFE082) // molten gold core
        } else if field > 1.25 {
            color = Color(hex: 0xFF8C2B) // luminous amber-orange
        } else {
            color = Color(hex: 0xD9381E) // deep magma crimson
        }

        return DotMatrixSample(color: color, intensity: intensity, glow: 0.88)
    }
}
