import FizzBoxCore
import SwiftUI

/// Signature 8-petal rounded asterisk flower (`✳️` style from Glance Box 1)
/// with layered physical OLED pixel-lamp bloom, rotation on `.onIt`, and breathing pulse.
public struct AsteriskSpinner: View {
    public let status: AgentStatus
    public var size: CGFloat = 34
    public var phaseOverride: Double? = nil
    public var isLiveAnimated: Bool = true
    public var colorOverride: Color? = nil

    public init(
        status: AgentStatus,
        size: CGFloat = 34,
        phaseOverride: Double? = nil,
        isLiveAnimated: Bool = true,
        colorOverride: Color? = nil
    ) {
        self.status = status
        self.size = size
        self.phaseOverride = phaseOverride
        self.isLiveAnimated = isLiveAnimated
        self.colorOverride = colorOverride
    }

    public var body: some View {
        Group {
            if let phaseOverride {
                renderFlower(phase: phaseOverride)
            } else if isLiveAnimated && shouldAnimate {
                TimelineView(.animation(minimumInterval: 1.0 / 60.0)) { context in
                    let t = context.date.timeIntervalSinceReferenceDate
                    renderFlower(phase: t)
                }
            } else {
                renderFlower(phase: 0.35)
            }
        }
        .frame(width: size, height: size)
    }

    private var shouldAnimate: Bool {
        switch status {
        case .onIt, .teamWork, .allSet, .yourTurn, .overToYou:
            return true
        case .checkIn, .stillThere, .idle:
            return false
        }
    }

    @ViewBuilder
    private func renderFlower(phase: Double) -> some View {
        let baseColor = colorOverride ?? status.accentColor
        let bloomColor = colorOverride ?? status.glowColor
        let rotationRadians = (status == .onIt || status == .teamWork) ? phase * 1.45 : 0.0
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

        let showBloom = colorOverride == nil && status != .idle

        ZStack {
            if showBloom {
                // Outer atmospheric OLED phosphor halo
                Circle()
                    .fill(
                        RadialGradient(
                            colors: [
                                bloomColor.opacity(0.32 + 0.16 * pulse),
                                baseColor.opacity(0.12 + 0.06 * pulse),
                                .clear
                            ],
                            center: .center,
                            startRadius: size * 0.06,
                            endRadius: size * 0.88
                        )
                    )
                    .frame(width: size * 1.65, height: size * 1.65)
                    .allowsHitTesting(false)

                // Tighter warm lamp core bloom
                Circle()
                    .fill(
                        RadialGradient(
                            colors: [
                                Color.white.opacity(0.16 + 0.08 * pulse),
                                baseColor.opacity(0.28 + 0.14 * pulse),
                                .clear
                            ],
                            center: .center,
                            startRadius: 0,
                            endRadius: size * 0.55
                        )
                    )
                    .frame(width: size * 1.05, height: size * 1.05)
                    .allowsHitTesting(false)
            }

            Canvas { context, canvasSize in
                let center = CGPoint(x: canvasSize.width * 0.5, y: canvasSize.height * 0.5)
                let radius = min(canvasSize.width, canvasSize.height) * 0.44
                let strokeWidth = max(2.2, radius * 0.36)

                var flower = Path()
                for idx in 0..<8 {
                    let angle = rotationRadians + Double(idx) * (.pi / 4.0)
                    let innerStart = CGPoint(
                        x: center.x + CGFloat(cos(angle)) * (radius * 0.22),
                        y: center.y + CGFloat(sin(angle)) * (radius * 0.22)
                    )
                    let outerEnd = CGPoint(
                        x: center.x + CGFloat(cos(angle)) * radius,
                        y: center.y + CGFloat(sin(angle)) * radius
                    )
                    flower.move(to: innerStart)
                    flower.addLine(to: outerEnd)
                }

                // Soft underglow stroke
                if showBloom {
                    context.drawLayer { layer in
                        layer.addFilter(.blur(radius: max(1.5, size * 0.07)))
                        layer.stroke(
                            flower,
                            with: .color(bloomColor.opacity(0.55 + 0.25 * pulse)),
                            style: StrokeStyle(lineWidth: strokeWidth * 1.15, lineCap: .round)
                        )
                    }
                }

                // Crisp physical petals
                context.stroke(
                    flower,
                    with: .color(baseColor),
                    style: StrokeStyle(lineWidth: strokeWidth, lineCap: .round)
                )

                // Subtle specular center hub
                let hubRadius = strokeWidth * 0.55
                let hubRect = CGRect(
                    x: center.x - hubRadius,
                    y: center.y - hubRadius,
                    width: hubRadius * 2,
                    height: hubRadius * 2
                )
                context.fill(
                    Path(ellipseIn: hubRect),
                    with: .color(colorOverride ?? baseColor.opacity(0.95))
                )
            }
            .scaleEffect(1.0 + (status == .allSet || status == .yourTurn || status == .overToYou ? 0.035 * pulse : 0))
        }
    }
}
