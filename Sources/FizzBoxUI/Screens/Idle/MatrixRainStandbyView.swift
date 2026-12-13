import FizzBoxCore
import SwiftUI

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
                        matrixBody(
                            scale: s,
                            phase: context.date.timeIntervalSinceReferenceDate,
                            date: context.date
                        )
                    }
                } else {
                    matrixBody(scale: s, phase: now.timeIntervalSinceReferenceDate, date: now)
                }
            }
        }
    }

    @ViewBuilder
    private func matrixBody(scale s: CGFloat, phase: Double, date: Date) -> some View {
        let pad = 13 * s
        let columns: [(head: Double, tail: Double)] = (0..<20).map { col in
            let speed = 3.8 + Double((col * 7 + 3) % 5) * 1.15
            let seedOffset = Double((col * 19 + 7) % 23) * 0.9
            let head = (phase * speed + seedOffset).truncatingRemainder(dividingBy: 22.0) - 2.0
            let tail = 5.0 + Double((col * 5) % 4) * 1.3
            return (head, tail)
        }

        ZStack {
            DotMatrixCanvas(
                columns: 20,
                rows: 16,
                dotShape: .roundedSquare,
                dotFillRatio: 0.66,
                isGlassBackdrop: isGlassBackdrop
            ) { col, row in
                sampleMatrixDot(row: row, column: columns[col])
            }
            .padding(.horizontal, 8 * s)
            .padding(.top, 26 * s)
            .padding(.bottom, 8 * s)

            VStack {
                HStack(spacing: 5 * s) {
                    AsteriskSpinner(
                        status: .allSet,
                        size: 12 * s,
                        phaseOverride: isLiveAnimated ? phase : 0.4,
                        isLiveAnimated: false,
                        colorOverride: GlancePalette.allSetLime
                    )
                    Text("quiet")
                        .font(GlancePalette.uiFont(size: 11 * s, weight: .semibold))
                        .foregroundStyle(GlancePalette.allSetLime)
                        .padding(.horizontal, isGlassBackdrop ? 6 * s : 0)
                        .padding(.vertical, isGlassBackdrop ? 2 * s : 0)
                        .background {
                            if isGlassBackdrop {
                                Capsule()
                                    .fill(Color.white.opacity(0.10))
                                    .overlay(
                                        Capsule()
                                            .stroke(
                                                LinearGradient(
                                                    colors: [Color.white.opacity(0.30), .clear],
                                                    startPoint: .top,
                                                    endPoint: .bottom
                                                ),
                                                lineWidth: 0.5
                                            )
                                    )
                            }
                        }
                        .shadow(
                            color: .black.opacity(isGlassBackdrop ? 0.55 : 0),
                            radius: 2 * s,
                            x: 0,
                            y: 0.5 * s
                        )

                    Spacer()

                    Text(GlancePalette.formattedClock(date))
                        .font(GlancePalette.monoFont(size: 11.5 * s, weight: .semibold))
                        .monospacedDigit()
                        .foregroundStyle(GlancePalette.creamInk.opacity(0.9))
                        .shadow(
                            color: .black.opacity(isGlassBackdrop ? 0.55 : 0),
                            radius: 2 * s,
                            x: 0,
                            y: 0.5 * s
                        )
                }
                Spacer()
            }
            .padding(pad)
        }
    }

    private func sampleMatrixDot(row: Int, column: (head: Double, tail: Double)) -> DotMatrixSample? {
        let dist = column.head - Double(row)
        guard dist >= 0 && dist <= column.tail else {
            return nil
        }

        let norm = 1.0 - (dist / column.tail)
        if dist < 0.85 {
            return DotMatrixSample(color: Color(hex: 0xD8FFE0), intensity: 1.0, glow: 1.0)
        } else if norm > 0.55 {
            return DotMatrixSample(color: Color(hex: 0x45E668), intensity: norm, glow: 0.72)
        } else {
            return DotMatrixSample(color: Color(hex: 0x16803C), intensity: max(0.18, norm * 0.85), glow: 0.35)
        }
    }
}
