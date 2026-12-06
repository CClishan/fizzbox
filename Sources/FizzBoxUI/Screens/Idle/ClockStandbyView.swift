import FizzBoxCore
import SwiftUI

/// Signature idle clock: top `✳️ no sessions`, giant stacked `HH`/`mm` left + large muted sculptural asterisk right,
/// and bottom `Fri Nov 6` (lime weekday + cream date).
public struct ClockStandbyView: View {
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
            let pad = 15 * s

            ZStack {
                if isGlassBackdrop {
                    Color.clear
                } else {
                    GlancePalette.oledBlack
                }

                RadialGradient(
                    colors: [
                        GlancePalette.slateTimePhrase.opacity(0.08),
                        .clear
                    ],
                    center: UnitPoint(x: 0.78, y: 0.52),
                    startRadius: 4 * s,
                    endRadius: 95 * s
                )

                VStack(alignment: .leading, spacing: 0) {
                    HStack(spacing: 6 * s) {
                        AsteriskSpinner(
                            status: .idle,
                            size: 13 * s,
                            phaseOverride: 0.35,
                            isLiveAnimated: false,
                            colorOverride: GlancePalette.slateTimePhrase.opacity(0.82)
                        )
                        Text("no sessions")
                            .font(GlancePalette.uiFont(size: 11 * s, weight: .semibold))
                            .foregroundStyle(GlancePalette.slateTimePhrase)
                        Spacer()
                    }

                    Spacer(minLength: 4 * s)

                    HStack(alignment: .center, spacing: 4 * s) {
                        VStack(alignment: .leading, spacing: -15 * s) {
                            Text(GlancePalette.formattedClockHours(now))
                                .font(GlancePalette.heroFont(size: 58 * s))
                                .monospacedDigit()
                                .tracking(-2.4 * s)
                                .foregroundStyle(GlancePalette.creamInk)
                            Text(GlancePalette.formattedClockMinutes(now))
                                .font(GlancePalette.heroFont(size: 58 * s))
                                .monospacedDigit()
                                .tracking(-2.4 * s)
                                .foregroundStyle(GlancePalette.creamInk.opacity(0.76))
                        }

                        Spacer(minLength: 4 * s)

                        AsteriskSpinner(
                            status: .idle,
                            size: 50 * s,
                            phaseOverride: 0.2,
                            isLiveAnimated: false,
                            colorOverride: isGlassBackdrop ? GlancePalette.creamInk.opacity(0.32) : Color(hex: 0x353D4B)
                        )
                        .opacity(0.88)
                    }

                    Spacer(minLength: 4 * s)

                    HStack(spacing: 5 * s) {
                        Text(GlancePalette.formattedWeekday(now))
                            .font(GlancePalette.uiFont(size: 12.5 * s, weight: .bold))
                            .foregroundStyle(GlancePalette.allSetLime)
                        Text(GlancePalette.formattedMonthDay(now))
                            .font(GlancePalette.uiFont(size: 12.5 * s, weight: .medium))
                            .foregroundStyle(GlancePalette.creamInk.opacity(0.9))
                        Spacer()
                    }
                }
                .padding(pad)
            }
        }
    }
}
