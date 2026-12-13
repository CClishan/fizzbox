import AppKit
import FizzBoxCore
import SwiftUI

public struct CloudIndicator: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    public let status: AgentStatus
    public var size: CGFloat = 34
    public var palette: CloudColorPalette = .statusSync
    public var phaseOverride: Double? = nil
    public var isLiveAnimated: Bool = true
    public var actionTrigger: OctopusActionTrigger? = nil
    public var onPoke: (() -> Void)? = nil

    @State private var activeAction: OctopusPokeAction?
    @State private var actionStartedAt: TimeInterval = 0

    public init(
        status: AgentStatus,
        size: CGFloat = 34,
        palette: CloudColorPalette = .statusSync,
        phaseOverride: Double? = nil,
        isLiveAnimated: Bool = true,
        actionTrigger: OctopusActionTrigger? = nil,
        onPoke: (() -> Void)? = nil
    ) {
        self.status = status
        self.size = size
        self.palette = palette
        self.phaseOverride = phaseOverride
        self.isLiveAnimated = isLiveAnimated
        self.actionTrigger = actionTrigger
        self.onPoke = onPoke
    }

    public var body: some View {
        Group {
            if let phaseOverride {
                render(phase: phaseOverride)
            } else if isLiveAnimated && !reduceMotion {
                TimelineView(.animation(minimumInterval: frameInterval)) { context in
                    render(phase: context.date.timeIntervalSinceReferenceDate)
                }
            } else {
                render(phase: 0.35)
            }
        }
        .frame(width: size, height: size)
        .contentShape(Rectangle())
        .modifier(CloudPokeGestureModifier(onPoke: onPoke))
        .task(id: actionTrigger?.id) {
            guard let actionTrigger else { return }
            activeAction = actionTrigger.action
            actionStartedAt = Date.timeIntervalSinceReferenceDate
            let duration = CloudActionPose.duration(for: actionTrigger.action)
            try? await Task.sleep(for: .seconds(duration))
            guard !Task.isCancelled, activeAction == actionTrigger.action else { return }
            activeAction = nil
        }
    }

    private var frameInterval: Double {
        activeAction == nil ? 1.0 / 30.0 : 1.0 / 60.0
    }

    @ViewBuilder
    private func render(phase: Double) -> some View {
        let colors = CloudPaletteColors.resolve(palette: palette, status: status)
        let actionPose = CloudActionPose.pose(
            action: activeAction,
            progress: actionProgress(at: phase),
            size: size
        )
        let drift = CGFloat(sin(phase * 0.75)) * size * 0.045
        let lift = CGFloat(sin(phase * 1.15)) * size * 0.018
        let pulse: Double = {
            switch status {
            case .allSet, .yourTurn, .overToYou:
                return 0.5 + 0.5 * sin(phase * 2.4)
            case .onIt, .teamWork:
                return 0.65 + 0.35 * sin(phase * 3.1)
            default:
                return 0.45
            }
        }()
        let showBloom = palette != .statusSync || status != .idle

        ZStack {
            if showBloom {
                Ellipse()
                    .fill(
                        RadialGradient(
                            colors: [
                                colors.glow.opacity(0.14 + 0.08 * pulse),
                                colors.body.opacity(0.05 + 0.03 * pulse),
                                .clear
                            ],
                            center: .center,
                            startRadius: size * 0.06,
                            endRadius: size * 0.62
                        )
                    )
                    .frame(width: size * 1.35, height: size * 0.86)
                    .allowsHitTesting(false)
            }

            Canvas { context, canvasSize in
                let transform = CloudGlyphGeometry.fitTransform(
                    in: CGRect(origin: .zero, size: canvasSize)
                )
                context.fill(
                    CloudGlyphGeometry.body.applying(transform),
                    with: .color(colors.body)
                )
                for (index, eye) in CloudGlyphGeometry.eyes.enumerated() {
                    let eyeBounds = CloudGlyphGeometry.eyeBounds[index]
                    let eyeTransform = CGAffineTransform(
                        translationX: eyeBounds.midX,
                        y: eyeBounds.midY
                    )
                    .scaledBy(x: 1, y: actionPose.eyeScaleY)
                    .translatedBy(x: -eyeBounds.midX, y: -eyeBounds.midY)
                    context.fill(
                        eye.applying(eyeTransform).applying(transform),
                        with: .color(colors.eye)
                    )
                }
            }
            .frame(width: size, height: size)
            .offset(x: drift + actionPose.offsetX, y: lift + actionPose.offsetY)
            .scaleEffect(
                (1.0 + ((status == .allSet || status == .yourTurn || status == .overToYou)
                    ? 0.03 * pulse
                    : 0)) * actionPose.scale
            )
            .rotationEffect(.degrees(actionPose.rotation))
        }
    }

    private func actionProgress(at phase: Double) -> Double {
        guard let activeAction else { return 1 }
        let duration = CloudActionPose.duration(for: activeAction)
        let elapsed = phase - actionStartedAt
        return min(max(elapsed / duration, 0), 1)
    }
}

struct CloudPaletteColors: Sendable {
    let body: Color
    let eye: Color
    let glow: Color

    private static let ink = CloudPaletteColors(
        body: Color(hex: 0x3B3547),
        eye: Color(hex: 0xFFFDF7),
        glow: Color(hex: 0xA89BC4)
    )
    private static let cream = CloudPaletteColors(
        body: Color(hex: 0xF1EADD),
        eye: Color(hex: 0x161513),
        glow: Color(hex: 0xFFFAF0)
    )
    private static let violet = CloudPaletteColors(
        body: Color(hex: 0x6438FF),
        eye: Color(hex: 0xFFF8FF),
        glow: Color(hex: 0x8B6BFF)
    )
    private static let coral = CloudPaletteColors(
        body: Color(hex: 0xFF5C48),
        eye: Color(hex: 0xFFF9F5),
        glow: Color(hex: 0xFF8367)
    )
    private static let mint = CloudPaletteColors(
        body: Color(hex: 0x0F9F7A),
        eye: Color(hex: 0xF5FFF9),
        glow: Color(hex: 0x4BD3AE)
    )
    private static let amber = CloudPaletteColors(
        body: Color(hex: 0xFFBE3D),
        eye: Color(hex: 0x2B1B00),
        glow: Color(hex: 0xFFD37A)
    )

    private static let statusTable: [AgentStatus: CloudPaletteColors] = {
        var table: [AgentStatus: CloudPaletteColors] = [:]
        for status in AgentStatus.allCases {
            let body = status.accentColor
            table[status] = CloudPaletteColors(
                body: body,
                eye: CloudGlyphGeometry.eyeColor(for: body),
                glow: status.glowColor
            )
        }
        return table
    }()

    static func resolve(palette: CloudColorPalette, status: AgentStatus) -> CloudPaletteColors {
        switch palette {
        case .statusSync:
            return statusTable[status] ?? ink
        case .ink:
            return ink
        case .cream:
            return cream
        case .violet:
            return violet
        case .coral:
            return coral
        case .mint:
            return mint
        case .amber:
            return amber
        }
    }
}

struct CloudActionPose {
    var offsetX: CGFloat = 0
    var offsetY: CGFloat = 0
    var rotation: Double = 0
    var scale: CGFloat = 1
    var eyeScaleY: CGFloat = 1

    static func duration(for action: OctopusPokeAction) -> Double {
        switch action {
        case .blink: return 0.42
        case .nod: return 0.6
        case .bounce: return 0.8
        case .spin: return 0.9
        case .easterEgg: return 1.3
        }
    }

    static func pose(action: OctopusPokeAction?, progress: Double, size: CGFloat) -> CloudActionPose {
        guard let action else { return CloudActionPose() }
        let t = min(max(progress, 0), 1)

        switch action {
        case .blink:
            return CloudActionPose(eyeScaleY: 1 - 0.95 * sin(.pi * t))
        case .nod:
            return CloudActionPose(
                offsetY: -sin(.pi * t) * size * 0.06,
                rotation: sin(t * 2 * .pi) * 8
            )
        case .bounce:
            let lift = sin(.pi * t)
            return CloudActionPose(
                offsetY: -lift * size * 0.28,
                scale: 1 + 0.08 * lift
            )
        case .spin:
            return CloudActionPose(
                rotation: 360 * smoothstep(t),
                scale: 1 - 0.06 * sin(.pi * t)
            )
        case .easterEgg:
            let spinProgress = smoothstep(min(t / 0.75, 1))
            let lift = sin(.pi * min(t / 0.6, 1))
            let blinkProgress = min(max((t - 0.55) / 0.22, 0), 1)
            return CloudActionPose(
                offsetY: -lift * size * 0.24,
                rotation: 360 * spinProgress,
                scale: 1 + 0.08 * lift,
                eyeScaleY: 1 - 0.85 * sin(.pi * blinkProgress)
            )
        }
    }

    private static func smoothstep(_ value: Double) -> Double {
        value * value * (3 - 2 * value)
    }
}

private struct CloudPokeGestureModifier: ViewModifier {
    let onPoke: (() -> Void)?

    func body(content: Content) -> some View {
        if let onPoke {
            content.highPriorityGesture(
                TapGesture().onEnded {
                    onPoke()
                }
            )
        } else {
            content
        }
    }
}

private enum CloudGlyphGeometry {
    static let body = SVGPathParser.parse(
        "M13.09 87.25L12.95 82.84L13.40 78.93L15.49 72.33L17.69 68.40L20.51 64.84L23.93 61.72L28.85 58.68L30.00 48.27L31.37 44.08L34.37 38.42L38.85 33.11L43.97 29.18L50.24 26.22L58.43 24.59L65.21 24.91L71.19 26.46L75.03 28.17L81.75 32.47L85.86 31.22L90.16 30.63L94.53 30.74L98.86 31.55L104.79 33.94L108.50 36.39L113.06 40.91L116.64 46.84L118.53 52.98L119.31 61.68L123.94 65.72L127.72 70.99L130.11 76.89L131.07 83.12L130.48 89.83L129.24 93.97L127.61 97.45L123.62 102.87L118.81 106.91L114.95 109.01L108.84 110.92L101.81 111.31L95.76 110.32L93.85 110.93L89.12 114.70L83.65 117.42L77.25 119.11L72.98 119.47L66.83 118.95L60.92 117.24L57.10 115.42L51.79 111.64L50.12 110.96L43.98 112.26L37.36 112.14L32.95 111.17L27.04 108.60L21.55 104.46L17.50 99.56L14.66 93.89Z"
    )

    static let eyes = [
        SVGPathParser.parse(
            "M60.05 62.65L61.81 63.54L63.20 64.93L64.09 66.69L64.40 68.63L64.40 83.64L64.09 85.58L63.20 87.34L61.81 88.73L60.05 89.62L58.11 89.93L56.16 89.62L54.41 88.73L53.02 87.34L52.12 85.58L51.81 83.64L51.81 68.63L52.12 66.69L53.02 64.93L54.41 63.54L56.16 62.65L58.11 62.34Z"
        ),
        SVGPathParser.parse(
            "M87.84 62.65L89.59 63.54L90.98 64.93L91.88 66.69L92.19 68.63L92.19 83.64L91.88 85.58L90.98 87.34L89.59 88.73L87.84 89.62L85.89 89.93L83.95 89.62L82.19 88.73L80.80 87.34L79.91 85.58L79.60 83.64L79.60 68.63L79.91 66.69L80.80 64.93L82.19 63.54L83.95 62.65L85.89 62.34Z"
        )
    ]

    static let eyeBounds = eyes.map(\.boundingRect)

    static func fitTransform(in rect: CGRect) -> CGAffineTransform {
        let bounds = body.boundingRect
        guard bounds.width > 0, bounds.height > 0 else { return .identity }
        let inset = min(rect.width, rect.height) * 0.02
        let target = rect.insetBy(dx: inset, dy: inset)
        let scale = min(target.width / bounds.width, target.height / bounds.height)
        let dx = target.midX - bounds.midX * scale
        let dy = target.midY - bounds.midY * scale
        return CGAffineTransform(translationX: dx, y: dy).scaledBy(x: scale, y: scale)
    }

    static func eyeColor(for bodyColor: Color) -> Color {
        let ns = NSColor(bodyColor).usingColorSpace(.sRGB) ?? NSColor.white
        let luminance = 0.2126 * ns.redComponent
            + 0.7152 * ns.greenComponent
            + 0.0722 * ns.blueComponent
        return luminance > 0.42 ? Color(hex: 0x161513) : Color(hex: 0xFFFDF7)
    }
}

private enum SVGPathParser {
    static func parse(_ data: String) -> Path {
        var path = Path()
        let normalized = data
            .replacingOccurrences(of: "M", with: " M ")
            .replacingOccurrences(of: "L", with: " L ")
            .replacingOccurrences(of: "Z", with: " Z ")
        let tokens = normalized.split { $0 == " " || $0 == "," || $0 == "\n" || $0 == "\t" }
        var index = 0

        func number() -> CGFloat {
            defer { index += 1 }
            guard index < tokens.count, let value = Double(tokens[index]) else { return 0 }
            return CGFloat(value)
        }

        while index < tokens.count {
            let command = tokens[index]
            index += 1
            switch command {
            case "M":
                path.move(to: CGPoint(x: number(), y: number()))
            case "L":
                path.addLine(to: CGPoint(x: number(), y: number()))
            case "Z", "z":
                path.closeSubpath()
            default:
                break
            }
        }
        return path
    }
}
