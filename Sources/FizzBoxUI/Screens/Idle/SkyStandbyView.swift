import FizzBoxCore
import SwiftUI

public struct SkyStandbyView: View {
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
                    TimelineView(.animation(minimumInterval: 1.0 / 20.0)) { context in
                        skyBody(
                            scale: s,
                            phase: context.date.timeIntervalSinceReferenceDate,
                            date: context.date
                        )
                    }
                } else {
                    skyBody(scale: s, phase: now.timeIntervalSinceReferenceDate, date: now)
                }
            }
        }
    }

    @ViewBuilder
    private func skyBody(scale s: CGFloat, phase: Double, date: Date) -> some View {
        let cal = Calendar.current
        let comps = cal.dateComponents([.hour, .minute], from: date)
        let hourFloat = Double(comps.hour ?? 14) + Double(comps.minute ?? 0) / 60.0
        let isDaytime = hourFloat >= 6.0 && hourFloat < 19.0
        let isGoldenHour = (hourFloat >= 5.5 && hourFloat < 8.0) || (hourFloat >= 16.5 && hourFloat < 19.5)
        let nightHour = hourFloat >= 19.0 ? (hourFloat - 19.0) : (hourFloat + 5.0)
        let arcProgress = isDaytime ? (hourFloat - 6.0) / 13.0 : nightHour / 11.0
        let bodyX = 2.0 + 15.0 * min(1.0, max(0.0, arcProgress))
        let bodyY = 11.5 - 7.5 * sin(.pi * min(1.0, max(0.0, arcProgress)))

        ZStack {
            DotMatrixCanvas(
                columns: 20,
                rows: 20,
                dotShape: .circle,
                dotFillRatio: 0.64,
                isGlassBackdrop: isGlassBackdrop
            ) { col, row in
                sampleSkyDot(
                    col: col,
                    row: row,
                    phase: phase,
                    isDaytime: isDaytime,
                    isGoldenHour: isGoldenHour,
                    bodyX: bodyX,
                    bodyY: bodyY
                )
            }
            .padding(7 * s)

            VStack {
                HStack {
                    Text(skyLabel(for: hourFloat))
                        .font(GlancePalette.uiFont(size: 10.5 * s, weight: .semibold))
                        .foregroundStyle(GlancePalette.creamInk.opacity(0.85))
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
                            color: GlancePalette.oledBlack.opacity(isGlassBackdrop ? 0.55 : 0.9),
                            radius: 3 * s
                        )
                    Spacer()
                }
                Spacer()
                HStack {
                    Text(GlancePalette.formattedClock(date))
                        .font(GlancePalette.monoFont(size: 22 * s, weight: .bold))
                        .monospacedDigit()
                        .foregroundStyle(GlancePalette.creamInk)
                        .shadow(
                            color: GlancePalette.oledBlack.opacity(isGlassBackdrop ? 0.62 : 0.95),
                            radius: 5 * s,
                            x: 0,
                            y: 1
                        )
                    Spacer()
                    Circle()
                        .fill(isDaytime ? Color(hex: 0xFCD34D) : Color(hex: 0xBAE6FD))
                        .frame(width: 7 * s, height: 7 * s)
                        .shadow(color: (isDaytime ? Color(hex: 0xF59E0B) : Color(hex: 0x60A5FA)).opacity(0.8), radius: 4 * s)
                        .padding(.bottom, 4 * s)
                }
            }
            .padding(14 * s)
        }
    }

    private func skyLabel(for hour: Double) -> String {
        switch hour {
        case 5..<8: return "dawn"
        case 8..<17: return "daylight"
        case 17..<20: return "dusk"
        default: return "night"
        }
    }

    private func sampleSkyDot(
        col: Int,
        row: Int,
        phase: Double,
        isDaytime: Bool,
        isGoldenHour: Bool,
        bodyX: Double,
        bodyY: Double
    ) -> DotMatrixSample? {
        let dx = Double(col) - bodyX
        let dy = Double(row) - bodyY
        let dist = sqrt(dx * dx + dy * dy)

        if dist <= 1.85 {
            let bodyColor = isDaytime ? Color(hex: 0xFFF3B0) : Color(hex: 0xE0F2FE)
            return DotMatrixSample(color: bodyColor, intensity: 1.0, glow: 1.0)
        } else if dist <= 3.2 {
            let haloColor = isDaytime ? Color(hex: 0xFFA94D) : Color(hex: 0x7DD3FC)
            let fade = max(0.25, 1.0 - (dist - 1.85) / 1.5)
            return DotMatrixSample(color: haloColor, intensity: fade * 0.72, glow: 0.85)
        }

        let rowNorm = Double(row) / 19.0
        let clockFade: Double = (row >= 15 && col <= 9) ? 0.32 : 1.0

        if !isDaytime {
            let hash = (col * 31 + row * 17) % 29
            if hash == 3 && row < 14 {
                let twinkle = 0.45 + 0.55 * (0.5 + 0.5 * sin(phase * 2.2 + Double(col + row)))
                return DotMatrixSample(color: Color(hex: 0xE2E8F0), intensity: twinkle * 0.85, glow: 0.6)
            }
            let nightColor = row > 13 ? Color(hex: 0x1E2952) : Color(hex: 0x0F1736)
            return DotMatrixSample(color: nightColor, intensity: (0.28 + 0.25 * rowNorm) * clockFade, glow: 0.15)
        } else if isGoldenHour {
            let skyColor: Color = row > 12 ? Color(hex: 0xFF7B54) : (row > 7 ? Color(hex: 0xB565A7) : Color(hex: 0x3B4CCA))
            return DotMatrixSample(color: skyColor, intensity: (0.42 + 0.35 * rowNorm) * clockFade, glow: 0.35)
        } else {
            let skyColor: Color = row > 13 ? Color(hex: 0x7DD3FC) : Color(hex: 0x2563EB)
            return DotMatrixSample(color: skyColor, intensity: (0.32 + 0.34 * rowNorm) * clockFade, glow: 0.28)
        }
    }
}
