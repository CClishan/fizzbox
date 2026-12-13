import FizzBoxCore
import SwiftUI

public struct AquariumStandbyView: View {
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

    private var fishCount: Int {
        max(4, min(10, stats.activeSessionsToday + 3))
    }

    public var body: some View {
        GeometryReader { proxy in
            let side = min(proxy.size.width, proxy.size.height)
            let s = GlancePalette.scale(for: side)

            ZStack {
                if isGlassBackdrop {
                    Color(hex: 0x050B16).opacity(0.18)
                } else {
                    LinearGradient(
                        colors: [
                            Color(hex: 0x050B16),
                            Color(hex: 0x061224),
                            Color(hex: 0x081A2C)
                        ],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                }

                if isLiveAnimated {
                    TimelineView(.animation(minimumInterval: 1.0 / 30.0)) { context in
                        aquariumBody(
                            scale: s,
                            phase: context.date.timeIntervalSinceReferenceDate,
                            date: context.date
                        )
                    }
                } else {
                    aquariumBody(scale: s, phase: now.timeIntervalSinceReferenceDate, date: now)
                }
            }
        }
    }

    @ViewBuilder
    private func aquariumBody(scale s: CGFloat, phase: Double, date: Date) -> some View {
        let pad = 14 * s
        let isGlass = isGlassBackdrop

        ZStack {
            Canvas { context, size in
                drawSandFloor(in: &context, size: size, scale: s)
                drawKelp(in: &context, size: size, scale: s, phase: phase)
                drawBubbles(in: &context, size: size, scale: s, phase: phase)
                drawFishSchool(in: &context, size: size, scale: s, phase: phase)
            }

            VStack {
                HStack {
                    Text(GlancePalette.formattedClock(date))
                        .font(GlancePalette.monoFont(size: 11.5 * s, weight: .semibold))
                        .monospacedDigit()
                        .foregroundStyle(GlancePalette.creamInk.opacity(0.92))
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

                    Text("\(fishCount) fish")
                        .font(GlancePalette.uiFont(size: 11 * s, weight: .semibold))
                        .foregroundStyle(Color(hex: 0x67E8F9))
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
                Spacer()
            }
            .padding(pad)
        }
    }

    private func drawSandFloor(in context: inout GraphicsContext, size: CGSize, scale s: CGFloat) {
        let px = max(2.2, 2.8 * s)
        let cols = Int(ceil(size.width / px))
        var lightPath = Path()
        var darkPath = Path()
        for c in 0..<cols {
            let depth = 2 + ((c * 5 + 1) % 2)
            for row in 0..<depth {
                let rect = CGRect(
                    x: CGFloat(c) * px,
                    y: size.height - CGFloat(row + 1) * px,
                    width: px * 0.9,
                    height: px * 0.9
                )
                if (c + row) % 3 == 0 {
                    lightPath.addRect(rect)
                } else {
                    darkPath.addRect(rect)
                }
            }
        }
        context.fill(lightPath, with: .color(Color(hex: 0xD8B478).opacity(0.85)))
        context.fill(darkPath, with: .color(Color(hex: 0x9C7C4E).opacity(0.95)))
    }

    private func drawKelp(in context: inout GraphicsContext, size: CGSize, scale s: CGFloat, phase: Double) {
        let px = max(2.2, 2.8 * s)
        let stalks: [(CGFloat, Int)] = [(0.14, 9), (0.20, 6), (0.76, 8), (0.85, 11)]
        let baseY = size.height - px * 3.0
        var stemPath = Path()
        var tipPath = Path()

        for (nx, heightUnits) in stalks {
            let baseX = size.width * nx
            for h in 0..<heightUnits {
                let sway = sin(phase * 1.9 + Double(h) * 0.65 + Double(nx * 10))
                let shift = CGFloat(sway > 0.3 ? 1 : (sway < -0.3 ? -1 : 0)) * px * 0.5
                let rect = CGRect(
                    x: baseX + shift,
                    y: baseY - CGFloat(h) * px,
                    width: px * 0.92,
                    height: px * 0.92
                )
                if h >= heightUnits - 2 {
                    tipPath.addRect(rect)
                } else {
                    stemPath.addRect(rect)
                }
            }
        }
        context.fill(stemPath, with: .color(Color(hex: 0x168049).opacity(0.88)))
        context.fill(tipPath, with: .color(Color(hex: 0x4ADE80).opacity(0.88)))
    }

    private func drawBubbles(in context: inout GraphicsContext, size: CGSize, scale s: CGFloat, phase: Double) {
        let px = max(2.0, 2.4 * s)
        var bubblePath = Path()
        for i in 0..<8 {
            let baseX = size.width * (0.14 + 0.72 * Double((i * 37) % 11) / 10.0)
            let speed = 18.0 + Double(i % 4) * 6.0
            let progress = ((phase * speed + Double(i) * 29.0).truncatingRemainder(dividingBy: Double(size.height * 0.78))) / Double(size.height * 0.78)
            let y = size.height * 0.85 - CGFloat(progress) * size.height * 0.70
            let wobble = CGFloat(sin(phase * 3.0 + Double(i))) * 2.5 * s
            let rect = CGRect(x: baseX + wobble, y: y, width: px, height: px)
            bubblePath.addRoundedRect(in: rect, cornerSize: CGSize(width: px * 0.4, height: px * 0.4))
        }
        context.fill(bubblePath, with: .color(Color(hex: 0xA5F3FC).opacity(0.65)))
    }

    private func drawFishSchool(in context: inout GraphicsContext, size: CGSize, scale s: CGFloat, phase: Double) {
        let px = max(2.0, 2.5 * s)
        var fishPaths: [Color: Path] = [:]
        var eyePath = Path()

        for i in 0..<fishCount {
            let goingRight = i.isMultiple(of: 2)
            let speed = 18.0 + Double(i % 3) * 8.0
            let span = Double(size.width + 44 * s)
            let rawX = (phase * speed + Double(i) * 43.0).truncatingRemainder(dividingBy: span)
            let x = goingRight ? (CGFloat(rawX) - 22 * s) : (size.width + 22 * s - CGFloat(rawX))
            let yLane = 0.24 + 0.50 * (Double(i) / Double(max(1, fishCount - 1)))
            let bob = CGFloat(sin(phase * 2.5 + Double(i) * 1.3)) * 4 * s
            let y = size.height * yLane + bob

            if i % 3 == 0 {
                drawPixelAngelfish(
                    origin: CGPoint(x: x, y: y),
                    px: px,
                    facingRight: goingRight,
                    index: i,
                    fishPaths: &fishPaths
                )
            } else {
                drawPixelClownfish(
                    origin: CGPoint(x: x, y: y),
                    px: px,
                    facingRight: goingRight,
                    fishPaths: &fishPaths,
                    eyePath: &eyePath
                )
            }
        }

        for (color, path) in fishPaths {
            context.fill(path, with: .color(color))
        }
        context.fill(eyePath, with: .color(GlancePalette.oledBlack))
    }

    private func drawPixelClownfish(
        origin: CGPoint,
        px: CGFloat,
        facingRight: Bool,
        fishPaths: inout [Color: Path],
        eyePath: inout Path
    ) {
        let orange = Color(hex: 0xFF7A2F)
        let stripe = GlancePalette.creamInk
        let body: [(Int, Int, Color)] = [
            (2, 0, orange), (3, 0, stripe), (4, 0, orange),
            (0, 1, orange), (1, 1, orange), (2, 1, orange), (3, 1, stripe), (4, 1, orange), (5, 1, orange),
            (2, 2, orange), (3, 2, stripe), (4, 2, orange)
        ]
        for (bx, by, color) in body {
            let gx = facingRight ? bx : (5 - bx)
            let rect = CGRect(x: origin.x + CGFloat(gx) * px, y: origin.y + CGFloat(by) * px, width: px * 0.94, height: px * 0.94)
            fishPaths[color, default: Path()].addRect(rect)
        }
        let eyeX = facingRight ? 4 : 1
        eyePath.addRect(CGRect(
            x: origin.x + CGFloat(eyeX) * px + px * 0.2,
            y: origin.y + px + px * 0.2,
            width: px * 0.45,
            height: px * 0.45
        ))
    }

    private func drawPixelAngelfish(
        origin: CGPoint,
        px: CGFloat,
        facingRight: Bool,
        index: Int,
        fishPaths: inout [Color: Path]
    ) {
        let primary = index % 2 == 0 ? Color(hex: 0xFACC15) : Color(hex: 0x67E8F9)
        let stripe = Color(hex: 0xA88BFF)
        let body: [(Int, Int, Color)] = [
            (2, 0, primary), (3, 0, stripe),
            (1, 1, primary), (2, 1, primary), (3, 1, stripe), (4, 1, primary),
            (0, 2, stripe), (1, 2, primary), (2, 2, primary), (3, 2, stripe), (4, 2, primary),
            (1, 3, primary), (2, 3, primary), (3, 3, stripe), (4, 3, primary),
            (2, 4, primary), (3, 4, stripe)
        ]
        for (bx, by, color) in body {
            let gx = facingRight ? bx : (4 - bx)
            let rect = CGRect(x: origin.x + CGFloat(gx) * px, y: origin.y + CGFloat(by) * px, width: px * 0.94, height: px * 0.94)
            fishPaths[color, default: Path()].addRect(rect)
        }
    }
}
