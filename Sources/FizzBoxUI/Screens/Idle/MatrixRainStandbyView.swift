import FizzBoxCore
import SwiftUI

/// 20x16 DotMatrixCanvas emerald-green digital rain streams with bright phosphor heads.
public struct MatrixRainStandbyView: View {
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
                        matrixBody(scale: s, phase: context.date.timeIntervalSinceReferenceDate)
                    }
                } else {
                    matrixBody(scale: s, phase: now.timeIntervalSinceReferenceDate)
                }
            }
        }
    }

    @ViewBuilder
    private func matrixBody(scale s: CGFloat, phase: Double) -> some View {
        let pad = 13 * s

        ZStack {
            DotMatrixCanvas(columns: 20, rows: 16, dotShape: .roundedSquare, dotFillRatio: 0.66) { col, row in
                sampleMatrixDot(col: col, row: row, phase: phase)
            }
            .padding(.horizontal, 8 * s)
            .padding(.top, 26 * s)
            .padding(.bottom, 8 * s)

            VStack {
                HStack(spacing: 5 * s) {
                    AsteriskSpinner(
                        status: .allSet,
                        size: 12 * s,
                        phaseOverride: isLiveAnimated ? nil : 0.4,
                        isLiveAnimated: isLiveAnimated,
                        colorOverride: GlancePalette.allSetLime
                    )
                    Text("quiet")
                        .font(GlancePalette.uiFont(size: 11 * s, weight: .semibold))
                        .foregroundStyle(GlancePalette.allSetLime)

                    Spacer()

                    Text(GlancePalette.formattedClock(now))
                        .font(GlancePalette.monoFont(size: 11.5 * s, weight: .semibold))
                        .monospacedDigit()
                        .foregroundStyle(GlancePalette.creamInk.opacity(0.9))
                }
                Spacer()
            }
            .padding(pad)
        }
    }

    private func sampleMatrixDot(col: Int, row: Int, phase: Double) -> DotMatrixSample? {
        let speed = 3.8 + Double((col * 7 + 3) % 5) * 1.15
        let seedOffset = Double((col * 19 + 7) % 23) * 0.9
        let cycle = 22.0
        let head = (phase * speed + seedOffset).truncatingRemainder(dividingBy: cycle) - 2.0
        let tailLen = 5.0 + Double((col * 5) % 4) * 1.3

        let dist = head - Double(row)
        guard dist >= 0 && dist <= tailLen else {
            return nil
        }

        let norm = 1.0 - (dist / tailLen)
        if dist < 0.85 {
            // Bright phosphor head
            return DotMatrixSample(color: Color(hex: 0xD8FFE0), intensity: 1.0, glow: 1.0)
        } else if norm > 0.55 {
            return DotMatrixSample(color: Color(hex: 0x45E668), intensity: norm, glow: 0.72)
        } else {
            return DotMatrixSample(color: Color(hex: 0x16803C), intensity: max(0.18, norm * 0.85), glow: 0.35)
        }
    }
}
