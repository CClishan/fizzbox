import FizzBoxCore
import SwiftUI

public struct AgentIconView: View {
    public let agent: AgentKind
    public var orchestratedByT3: Bool = false
    public var size: CGFloat = 18
    public var monochromeInk: Color? = nil
    public var isGlassBackdrop: Bool = false

    public init(
        agent: AgentKind,
        orchestratedByT3: Bool = false,
        size: CGFloat = 18,
        monochromeInk: Color? = nil,
        isGlassBackdrop: Bool = false
    ) {
        self.agent = agent
        self.orchestratedByT3 = orchestratedByT3
        self.size = size
        self.monochromeInk = monochromeInk
        self.isGlassBackdrop = isGlassBackdrop
    }

    public var body: some View {
        HStack(spacing: max(3, size * 0.22)) {
            Group {
                if let nsImage = AgentBrandIcons.image(for: agent) {
                    if let ink = monochromeInk {
                        Image(nsImage: nsImage)
                            .renderingMode(.template)
                            .resizable()
                            .interpolation(.high)
                            .aspectRatio(contentMode: .fit)
                            .foregroundStyle(ink)
                    } else if AgentBrandIcons.usesTemplateRendering(for: agent) {
                        Image(nsImage: nsImage)
                            .renderingMode(.template)
                            .resizable()
                            .interpolation(.high)
                            .aspectRatio(contentMode: .fit)
                            .foregroundStyle(defaultTemplateColor)
                    } else {
                        Image(nsImage: nsImage)
                            .renderingMode(.original)
                            .resizable()
                            .interpolation(.high)
                            .aspectRatio(contentMode: .fit)
                    }
                } else {
                    Canvas { context, canvasSize in
                        drawAgent(in: &context, size: canvasSize)
                    }
                }
            }
            .frame(width: size, height: size)

            if orchestratedByT3 && agent != .t3 {
                T3MicroPill(size: size, monochromeInk: monochromeInk, isGlassBackdrop: isGlassBackdrop)
            }
        }
        .accessibilityLabel(agent.displayName)
    }

    private var defaultTemplateColor: Color {
        switch agent {
        case .codex:
            return Color(hex: 0xB4C8FF)
        case .cursor:
            return GlancePalette.creamInk
        default:
            return GlancePalette.creamInk
        }
    }

    private func drawAgent(in context: inout GraphicsContext, size: CGSize) {
        switch agent {
        case .claude:
            drawClaudePixelCrab(in: &context, size: size)
        case .codex:
            drawCodexPromptPill(in: &context, size: size)
        case .antigravity:
            drawAntigravityPrism(in: &context, size: size)
        case .cursor:
            drawCursorIsoCube(in: &context, size: size)
        case .t3:
            drawT3MicroGrid(in: &context, size: size)
        case .generic:
            drawGenericSpark(in: &context, size: size)
        }
    }

    private func drawClaudePixelCrab(in context: inout GraphicsContext, size: CGSize) {
        let primary = monochromeInk ?? Color(hex: 0xF17A4A)
        let eyeColor = monochromeInk == nil ? Color(hex: 0x161210) : GlancePalette.fullOrangeBackground
        let pixels: [(Int, Int)] = [
            (1, 0), (7, 0),
            (2, 1), (3, 1), (4, 1), (5, 1), (6, 1),
            (0, 2), (1, 2), (2, 2), (3, 2), (4, 2), (5, 2), (6, 2), (7, 2), (8, 2),
            (0, 3), (1, 3), (3, 3), (4, 3), (5, 3), (7, 3), (8, 3),
            (1, 4), (2, 4), (3, 4), (4, 4), (5, 4), (6, 4), (7, 4),
            (2, 5), (3, 5), (5, 5), (6, 5),
            (1, 6), (2, 6), (6, 6), (7, 6)
        ]

        let cols: CGFloat = 9
        let rows: CGFloat = 7
        let unit = min(size.width / cols, size.height / rows)
        let originX = (size.width - unit * cols) * 0.5
        let originY = (size.height - unit * rows) * 0.5

        for (col, row) in pixels {
            let rect = CGRect(
                x: originX + CGFloat(col) * unit,
                y: originY + CGFloat(row) * unit,
                width: unit * 0.96,
                height: unit * 0.96
            )
            context.fill(Path(roundedRect: rect, cornerRadius: unit * 0.14), with: .color(primary))
        }

        for eyeCol in [2, 6] {
            let rect = CGRect(
                x: originX + CGFloat(eyeCol) * unit,
                y: originY + 3 * unit,
                width: unit * 0.96,
                height: unit * 0.96
            )
            context.fill(Path(roundedRect: rect, cornerRadius: unit * 0.12), with: .color(eyeColor))
        }
    }

    private func drawCodexPromptPill(in context: inout GraphicsContext, size: CGSize) {
        let w = size.width
        let h = size.height
        let badgeColor = monochromeInk ?? Color(hex: 0x9BB5FF)
        let inkColor = monochromeInk == nil ? Color(hex: 0x0A0C12) : GlancePalette.fullOrangeBackground

        let pillRect = CGRect(x: w * 0.08, y: h * 0.18, width: w * 0.84, height: h * 0.64)
        let pillPath = Path(roundedRect: pillRect, cornerRadius: h * 0.24)
        context.fill(pillPath, with: .color(badgeColor))

        let puff = Path(ellipseIn: CGRect(x: w * 0.22, y: h * 0.10, width: w * 0.36, height: h * 0.28))
        context.fill(puff, with: .color(badgeColor))

        var chevron = Path()
        chevron.move(to: CGPoint(x: w * 0.27, y: h * 0.40))
        chevron.addLine(to: CGPoint(x: w * 0.44, y: h * 0.51))
        chevron.addLine(to: CGPoint(x: w * 0.27, y: h * 0.62))
        context.stroke(
            chevron,
            with: .color(inkColor),
            style: StrokeStyle(lineWidth: max(1.3, w * 0.10), lineCap: .round, lineJoin: .round)
        )

        var underscore = Path()
        underscore.move(to: CGPoint(x: w * 0.52, y: h * 0.61))
        underscore.addLine(to: CGPoint(x: w * 0.72, y: h * 0.61))
        context.stroke(
            underscore,
            with: .color(inkColor),
            style: StrokeStyle(lineWidth: max(1.3, w * 0.10), lineCap: .round)
        )
    }

    private func drawAntigravityPrism(in context: inout GraphicsContext, size: CGSize) {
        let w = size.width
        let h = size.height
        let primary = monochromeInk ?? Color(hex: 0x67E8F9)
        let accent = monochromeInk ?? Color(hex: 0xA88BFF)

        var prism = Path()
        prism.move(to: CGPoint(x: w * 0.16, y: h * 0.84))
        prism.addQuadCurve(
            to: CGPoint(x: w * 0.50, y: h * 0.12),
            control: CGPoint(x: w * 0.34, y: h * 0.34)
        )
        prism.addQuadCurve(
            to: CGPoint(x: w * 0.84, y: h * 0.84),
            control: CGPoint(x: w * 0.66, y: h * 0.34)
        )
        context.stroke(
            prism,
            with: .linearGradient(
                Gradient(colors: [primary, accent]),
                startPoint: CGPoint(x: w * 0.16, y: h * 0.84),
                endPoint: CGPoint(x: w * 0.84, y: h * 0.18)
            ),
            style: StrokeStyle(lineWidth: max(1.6, w * 0.13), lineCap: .round, lineJoin: .round)
        )

        var bar = Path()
        bar.move(to: CGPoint(x: w * 0.33, y: h * 0.60))
        bar.addQuadCurve(
            to: CGPoint(x: w * 0.67, y: h * 0.60),
            control: CGPoint(x: w * 0.50, y: h * 0.50)
        )
        context.stroke(
            bar,
            with: .color(primary),
            style: StrokeStyle(lineWidth: max(1.3, w * 0.10), lineCap: .round)
        )
    }

    private func drawCursorIsoCube(in context: inout GraphicsContext, size: CGSize) {
        let w = size.width
        let h = size.height
        let cx = w * 0.5
        let cy = h * 0.5
        let r = min(w, h) * 0.43

        let top = CGPoint(x: cx, y: cy - r)
        let topRight = CGPoint(x: cx + r * 0.866, y: cy - r * 0.5)
        let bottomRight = CGPoint(x: cx + r * 0.866, y: cy + r * 0.5)
        let bottom = CGPoint(x: cx, y: cy + r)
        let bottomLeft = CGPoint(x: cx - r * 0.866, y: cy + r * 0.5)
        let topLeft = CGPoint(x: cx - r * 0.866, y: cy - r * 0.5)
        let center = CGPoint(x: cx, y: cy)

        let topColor = monochromeInk?.opacity(0.95) ?? Color(hex: 0xF3EEE2)
        let leftColor = monochromeInk?.opacity(0.65) ?? Color(hex: 0x97A2B6)
        let rightColor = monochromeInk?.opacity(0.42) ?? Color(hex: 0x5B6475)

        var topFace = Path()
        topFace.addLines([top, topRight, center, topLeft])
        topFace.closeSubpath()
        context.fill(topFace, with: .color(topColor))

        var leftFace = Path()
        leftFace.addLines([topLeft, center, bottom, bottomLeft])
        leftFace.closeSubpath()
        context.fill(leftFace, with: .color(leftColor))

        var rightFace = Path()
        rightFace.addLines([center, topRight, bottomRight, bottom])
        rightFace.closeSubpath()
        context.fill(rightFace, with: .color(rightColor))
    }

    private func drawT3MicroGrid(in context: inout GraphicsContext, size: CGSize) {
        let color = monochromeInk ?? GlancePalette.creamInk
        let pixels: [(Int, Int)] = [
            (0, 0), (1, 0), (2, 0),
            (1, 1), (1, 2), (1, 3), (1, 4),
            (4, 0), (5, 0), (6, 0),
            (6, 1),
            (4, 2), (5, 2), (6, 2),
            (6, 3),
            (4, 4), (5, 4), (6, 4)
        ]
        let cols: CGFloat = 7
        let rows: CGFloat = 5
        let unit = min(size.width / cols, size.height / rows)
        let ox = (size.width - unit * cols) * 0.5
        let oy = (size.height - unit * rows) * 0.5

        for (c, r) in pixels {
            let rect = CGRect(
                x: ox + CGFloat(c) * unit,
                y: oy + CGFloat(r) * unit,
                width: unit * 0.88,
                height: unit * 0.88
            )
            context.fill(Path(roundedRect: rect, cornerRadius: unit * 0.16), with: .color(color))
        }
    }

    private func drawGenericSpark(in context: inout GraphicsContext, size: CGSize) {
        let w = size.width
        let h = size.height
        let color = monochromeInk ?? GlancePalette.creamInk
        var star = Path()
        let cx = w * 0.5
        let cy = h * 0.5
        let outer = min(w, h) * 0.42
        let inner = outer * 0.36
        for i in 0..<8 {
            let angle = CGFloat(i) * .pi / 4.0 - .pi / 2.0
            let rad = i.isMultiple(of: 2) ? outer : inner
            let pt = CGPoint(x: cx + cos(angle) * rad, y: cy + sin(angle) * rad)
            if i == 0 {
                star.move(to: pt)
            } else {
                star.addLine(to: pt)
            }
        }
        star.closeSubpath()
        context.fill(star, with: .color(color))
    }
}

private struct T3MicroPill: View {
    let size: CGFloat
    let monochromeInk: Color?
    let isGlassBackdrop: Bool

    var body: some View {
        let fontSize = max(7.5, size * 0.48)
        let hPad = max(3.5, size * 0.24)
        let vPad = max(1.0, size * 0.08)
        let fg: Color = monochromeInk == nil ? GlancePalette.creamInk.opacity(0.92) : GlancePalette.creamInk
        let bg: Color = {
            if isGlassBackdrop {
                return Color.white.opacity(0.18)
            }
            return monochromeInk == nil ? Color.white.opacity(0.14) : Color.black.opacity(0.28)
        }()
        let strokeColor: Color = Color.white.opacity(monochromeInk == nil ? 0.16 : 0.0)

        Text("T3")
            .font(.system(size: fontSize, weight: .heavy, design: .rounded))
            .tracking(0.1)
            .fixedSize()
            .foregroundStyle(fg)
            .padding(.horizontal, hPad)
            .padding(.vertical, vPad)
            .background(
                Capsule()
                    .fill(bg)
                    .overlay(
                        Capsule().stroke(
                            isGlassBackdrop ? Color.white.opacity(0.34) : strokeColor,
                            lineWidth: 0.5
                        )
                    )
                    .overlay(
                        Capsule()
                            .fill(
                                LinearGradient(
                                    colors: [Color.white.opacity(0.18), .clear],
                                    startPoint: .top,
                                    endPoint: .bottom
                                )
                            )
                            .blendMode(.plusLighter)
                            .opacity(isGlassBackdrop ? 1 : 0)
                    )
            )
    }
}
