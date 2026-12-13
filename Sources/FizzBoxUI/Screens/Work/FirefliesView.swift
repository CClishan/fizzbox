import FizzBoxCore
import SwiftUI

public struct FirefliesView: View {
    public let session: AgentSession
    public let allSessions: [AgentSession]
    public let preferences: FizzBoxPreferences
    public let now: Date
    public var isLiveAnimated: Bool

    public init(
        session: AgentSession,
        allSessions: [AgentSession],
        preferences: FizzBoxPreferences,
        now: Date,
        isLiveAnimated: Bool = true
    ) {
        self.session = session
        self.allSessions = allSessions
        self.preferences = preferences
        self.now = now
        self.isLiveAnimated = isLiveAnimated
    }

    public var body: some View {
        GeometryReader { proxy in
            let side = min(proxy.size.width, proxy.size.height)
            let s = GlancePalette.scale(for: side)

            ZStack {
                if preferences.bezelStyle == .nativeGlass {
                    Color(hex: 0x05070D).opacity(0.18)
                } else {
                    LinearGradient(
                        colors: [
                            Color(hex: 0x05070D),
                            Color(hex: 0x070B12),
                            Color(hex: 0x060A09)
                        ],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                }

                if isLiveAnimated {
                    TimelineView(.animation(minimumInterval: 1.0 / 30.0)) { context in
                        meadowBody(
                            scale: s,
                            phase: context.date.timeIntervalSinceReferenceDate,
                            date: context.date
                        )
                    }
                } else {
                    meadowBody(scale: s, phase: now.timeIntervalSinceReferenceDate, date: now)
                }
            }
        }
    }

    @ViewBuilder
    private func meadowBody(scale s: CGFloat, phase: Double, date: Date) -> some View {
        let pad = 14 * s
        let sessionsToShow = allSessions.isEmpty ? [session] : Array(allSessions.prefix(6))
        let isGlass = preferences.bezelStyle == .nativeGlass

        ZStack {
            Canvas { context, size in
                drawStarsAndMoon(in: &context, size: size, scale: s, phase: phase)
                drawFireflies(in: &context, size: size, scale: s, phase: phase, sessions: sessionsToShow)
                drawMeadowGrass(in: &context, size: size, scale: s, phase: phase)
                drawPixelAgents(in: &context, size: size, scale: s, phase: phase, sessions: sessionsToShow)
            }

            VStack {
                HStack {
                    Text(GlancePalette.formattedClock(date))
                        .font(GlancePalette.monoFont(size: 11.5 * s, weight: .semibold))
                        .monospacedDigit()
                        .foregroundStyle(GlancePalette.creamInk.opacity(0.9))
                        .padding(.horizontal, isGlass ? 6 * s : 0)
                        .padding(.vertical, isGlass ? 2 * s : 0)
                        .background {
                            if isGlass {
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
                            color: .black.opacity(isGlass ? 0.55 : 0),
                            radius: 2 * s,
                            x: 0,
                            y: 0.5 * s
                        )

                    Spacer()

                    HStack(spacing: 4 * s) {
                        Circle()
                            .fill(GlancePalette.allSetLime)
                            .frame(width: 5 * s, height: 5 * s)
                            .shadow(color: GlancePalette.allSetLime.opacity(0.8), radius: 3 * s)
                        Text("\(sessionsToShow.count) aglow")
                            .font(GlancePalette.uiFont(size: 11 * s, weight: .semibold))
                            .foregroundStyle(GlancePalette.creamInk.opacity(0.88))
                            .padding(.horizontal, isGlass ? 6 * s : 0)
                            .padding(.vertical, isGlass ? 2 * s : 0)
                            .background {
                                if isGlass {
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
                                color: .black.opacity(isGlass ? 0.55 : 0),
                                radius: 2 * s,
                                x: 0,
                                y: 0.5 * s
                            )
                    }
                }
                Spacer()
            }
            .padding(pad)
        }
    }

    private func drawStarsAndMoon(in context: inout GraphicsContext, size: CGSize, scale s: CGFloat, phase: Double) {
        let px = max(2.0, 2.6 * s)
        let starCoords: [(CGFloat, CGFloat, Double)] = [
            (0.18, 0.25, 0.4), (0.34, 0.19, 1.3), (0.55, 0.28, 2.2),
            (0.71, 0.34, 0.9), (0.24, 0.44, 3.1), (0.62, 0.16, 1.8)
        ]
        for (nx, ny, seed) in starCoords {
            let twinkle = 0.22 + 0.38 * (0.5 + 0.5 * sin(phase * 1.9 + seed))
            let rect = CGRect(x: size.width * nx, y: size.height * ny, width: px, height: px)
            context.fill(Path(rect), with: .color(GlancePalette.creamInk.opacity(twinkle)))
        }

        let moonOrigin = CGPoint(x: size.width * 0.81, y: size.height * 0.27)
        let moonPixels: [(Int, Int)] = [
            (1, 0), (2, 0),
            (0, 1), (1, 1),
            (0, 2),
            (0, 3), (1, 3),
            (1, 4), (2, 4)
        ]
        for (mx, my) in moonPixels {
            let rect = CGRect(
                x: moonOrigin.x + CGFloat(mx) * px,
                y: moonOrigin.y + CGFloat(my) * px,
                width: px * 0.94,
                height: px * 0.94
            )
            context.fill(Path(rect), with: .color(GlancePalette.creamInk.opacity(0.88)))
        }
    }

    private func drawFireflies(
        in context: inout GraphicsContext,
        size: CGSize,
        scale s: CGFloat,
        phase: Double,
        sessions: [AgentSession]
    ) {
        let count = max(sessions.count * 2, 5)
        for i in 0..<count {
            let owner = sessions[i % sessions.count]
            let color = owner.status.accentColor
            let seed = Double(i) * 1.73 + 0.5
            let cx = size.width * (0.16 + 0.68 * (0.5 + 0.45 * sin(phase * (0.45 + 0.08 * Double(i % 3)) + seed)))
            let cy = size.height * (0.34 + 0.34 * (0.5 + 0.45 * cos(phase * (0.62 + 0.07 * Double(i % 4)) + seed * 1.4)))
            let pulse = 0.55 + 0.45 * sin(phase * 2.8 + seed * 2.1)
            let haloRadius = (12.0 + 6.0 * pulse) * s

            let haloRect = CGRect(
                x: cx - haloRadius,
                y: cy - haloRadius,
                width: haloRadius * 2,
                height: haloRadius * 2
            )
            context.fill(
                Path(ellipseIn: haloRect),
                with: .radialGradient(
                    Gradient(colors: [
                        color.opacity(0.55 * pulse),
                        color.opacity(0.18 * pulse),
                        .clear
                    ]),
                    center: CGPoint(x: cx, y: cy),
                    startRadius: 0,
                    endRadius: haloRadius
                )
            )

            let dotSize = (3.4 + 1.0 * pulse) * s
            let coreRect = CGRect(
                x: cx - dotSize * 0.5,
                y: cy - dotSize * 0.5,
                width: dotSize,
                height: dotSize
            )
            context.fill(Path(roundedRect: coreRect, cornerRadius: dotSize * 0.28), with: .color(color))
            let hotRect = coreRect.insetBy(dx: dotSize * 0.26, dy: dotSize * 0.26)
            context.fill(Path(ellipseIn: hotRect), with: .color(.white.opacity(0.75 * pulse)))
        }
    }

    private func drawMeadowGrass(in context: inout GraphicsContext, size: CGSize, scale s: CGFloat, phase: Double) {
        let px = max(2.2, 3.0 * s)
        let cols = Int(ceil(size.width / px))
        let baseY = size.height - px
        var darkPath = Path()
        var midPath = Path()
        var tipPath = Path()

        for c in 0..<cols {
            let hUnits = 3 + ((c * 7 + 3) % 4)
            let swaySin = sin(phase * 1.8 + Double(c) * 0.45)
            let sway = swaySin > 0.35 ? 1 : (swaySin < -0.35 ? -1 : 0)
            for h in 0..<hUnits {
                let xShift = (h == hUnits - 1) ? CGFloat(sway) * px * 0.55 : 0
                let rect = CGRect(
                    x: CGFloat(c) * px + xShift,
                    y: baseY - CGFloat(h) * px,
                    width: px * 0.94,
                    height: px * 0.94
                )
                if h == hUnits - 1 {
                    tipPath.addRect(rect)
                } else if h >= 1 {
                    midPath.addRect(rect)
                } else {
                    darkPath.addRect(rect)
                }
            }
        }
        context.fill(darkPath, with: .color(Color(hex: 0x123322)))
        context.fill(midPath, with: .color(Color(hex: 0x1E5436)))
        context.fill(tipPath, with: .color(Color(hex: 0x398B56)))
    }

    private func drawPixelAgents(
        in context: inout GraphicsContext,
        size: CGSize,
        scale s: CGFloat,
        phase: Double,
        sessions: [AgentSession]
    ) {
        let px = max(2.2, 2.8 * s)
        let shown = Array(sessions.prefix(4))
        let spacing = size.width / CGFloat(shown.count + 1)
        let groundY = size.height - px * 4.2

        for (idx, sess) in shown.enumerated() {
            let bob = sess.status == .onIt ? CGFloat(sin(phase * 4.5 + Double(idx))) * px * 0.45 : 0
            let ox = spacing * CGFloat(idx + 1) - px * 2.0
            let oy = groundY - px * 4.0 + bob
            let bodyColor = sess.status.accentColor

            let sprite: [(Int, Int)] = [
                (1, 0), (2, 0),
                (0, 1), (1, 1), (2, 1), (3, 1),
                (0, 2), (1, 2), (2, 2), (3, 2),
                (1, 3), (2, 3)
            ]
            for (sx, sy) in sprite {
                let r = CGRect(
                    x: ox + CGFloat(sx) * px,
                    y: oy + CGFloat(sy) * px,
                    width: px * 0.92,
                    height: px * 0.92
                )
                context.fill(Path(r), with: .color(bodyColor))
            }
            for ex in [1, 2] {
                let eye = CGRect(
                    x: ox + CGFloat(ex) * px + px * 0.2,
                    y: oy + 1 * px + px * 0.2,
                    width: px * 0.45,
                    height: px * 0.45
                )
                context.fill(Path(eye), with: .color(GlancePalette.oledBlack))
            }
        }
    }
}
