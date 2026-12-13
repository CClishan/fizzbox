import FizzBoxCore
import SwiftUI

public struct ClockStandbyView: View {
    @Environment(\.appFontStyle) private var appFontStyle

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

                if isLiveAnimated {
                    TimelineView(.everyMinute) { context in
                        clockContent(date: context.date, scale: s, pad: pad)
                    }
                } else {
                    clockContent(date: now, scale: s, pad: pad)
                }
            }
        }
    }

    @ViewBuilder
    private func clockContent(date: Date, scale s: CGFloat, pad: CGFloat) -> some View {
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
                            .font(GlancePalette.uiFont(size: 11 * s, weight: .semibold, style: appFontStyle))
                            .foregroundStyle(GlancePalette.slateTimePhrase)
                            .padding(.horizontal, isGlassBackdrop ? 6.5 * s : 0)
                            .padding(.vertical, isGlassBackdrop ? 2.5 * s : 0)
                            .background {
                                if isGlassBackdrop {
                                    Capsule()
                                        .fill(Color.white.opacity(0.10))
                                        .overlay(
                                            Capsule()
                                                .stroke(
                                                    LinearGradient(
                                                        colors: [Color.white.opacity(0.34), .clear],
                                                        startPoint: .top,
                                                        endPoint: .bottom
                                                    ),
                                                    lineWidth: 0.5
                                                )
                                        )
                                }
                            }
                            .shadow(
                                color: .black.opacity(isGlassBackdrop ? 0.45 : 0),
                                radius: 2 * s,
                                x: 0,
                                y: 0.5 * s
                            )
                        Spacer()
                    }

                    Spacer(minLength: 4 * s)

                    HStack(alignment: .center, spacing: 4 * s) {
                        VStack(alignment: .leading, spacing: -15 * s) {
                            Text(GlancePalette.formattedClockHours(date))
                                .font(GlancePalette.heroFont(size: 58 * s, style: appFontStyle))
                                .monospacedDigit()
                                .tracking(-2.4 * s)
                                .foregroundStyle(
                                    isGlassBackdrop
                                        ? AnyShapeStyle(
                                            LinearGradient(
                                                colors: [
                                                    Color.white.opacity(0.98),
                                                    Color(hex: 0xFFF7E8).opacity(0.86)
                                                ],
                                                startPoint: .top,
                                                endPoint: .bottom
                                            )
                                        )
                                        : AnyShapeStyle(GlancePalette.creamInk)
                                )
                                .shadow(
                                    color: .black.opacity(isGlassBackdrop ? 0.52 : 0),
                                    radius: 4 * s,
                                    x: 0,
                                    y: 1
                                )
                            Text(GlancePalette.formattedClockMinutes(date))
                                .font(GlancePalette.heroFont(size: 58 * s, style: appFontStyle))
                                .monospacedDigit()
                                .tracking(-2.4 * s)
                                .foregroundStyle(
                                    isGlassBackdrop
                                        ? AnyShapeStyle(
                                            LinearGradient(
                                                colors: [
                                                    Color(hex: 0xFFF7E8).opacity(0.94),
                                                    Color(hex: 0xF3EEE2).opacity(0.62)
                                                ],
                                                startPoint: .top,
                                                endPoint: .bottom
                                            )
                                        )
                                        : AnyShapeStyle(GlancePalette.creamInk.opacity(0.76))
                                )
                                .shadow(
                                    color: .black.opacity(isGlassBackdrop ? 0.48 : 0),
                                    radius: 4 * s,
                                    x: 0,
                                    y: 1
                                )
                        }

                        Spacer(minLength: 4 * s)

                        ZStack {
                            if isGlassBackdrop {
                                Circle()
                                    .fill(
                                        RadialGradient(
                                            colors: [
                                                Color.white.opacity(0.20),
                                                Color(hex: 0xBAE6FD).opacity(0.08),
                                                .clear
                                            ],
                                            center: .center,
                                            startRadius: 1 * s,
                                            endRadius: 46 * s
                                        )
                                    )
                                    .frame(width: 96 * s, height: 96 * s)
                                    .allowsHitTesting(false)
                            }

                            AsteriskSpinner(
                                status: .idle,
                                size: 50 * s,
                                phaseOverride: 0.2,
                                isLiveAnimated: false,
                                colorOverride: isGlassBackdrop ? GlancePalette.creamInk.opacity(0.44) : Color(hex: 0x353D4B)
                            )
                            .opacity(0.88)
                        }
                    }

                    Spacer(minLength: 4 * s)

                    HStack(spacing: 5 * s) {
                        Text(GlancePalette.formattedWeekday(date))
                            .font(GlancePalette.uiFont(size: 12.5 * s, weight: .bold, style: appFontStyle))
                            .foregroundStyle(GlancePalette.allSetLime)
                            .shadow(
                                color: .black.opacity(isGlassBackdrop ? 0.45 : 0),
                                radius: 2 * s,
                                x: 0,
                                y: 0.5 * s
                            )
                        Text(GlancePalette.formattedMonthDay(date))
                            .font(GlancePalette.uiFont(size: 12.5 * s, weight: .medium, style: appFontStyle))
                            .foregroundStyle(GlancePalette.creamInk.opacity(0.9))
                            .shadow(
                                color: .black.opacity(isGlassBackdrop ? 0.45 : 0),
                                radius: 2 * s,
                                x: 0,
                                y: 0.5 * s
                            )
                        Spacer()
                    }
                }
                .padding(pad)
    }
}
