import AppKit
import FizzBoxCore
import SwiftUI

public struct OctopusMascotView: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    public let status: AgentStatus
    public var palette: OctopusColorPalette = .cream
    public var size: CGFloat = 46
    public var isAllowSide: Bool = false
    public var gaze: CGPoint? = nil
    public var gazeSource: HoverGazeController? = nil
    public var actionTrigger: OctopusActionTrigger? = nil
    public var phaseOverride: Double? = nil
    public var isLiveAnimated: Bool = true
    public var onPoke: (() -> Void)? = nil

    @State private var rig = OctopusPhysicsRig()
    @State private var projection = OctopusProjectionBuffer()
    @State private var actionPulse = false
    @State private var statusBurst = false

    public init(
        status: AgentStatus,
        palette: OctopusColorPalette = .cream,
        size: CGFloat = 46,
        isAllowSide: Bool = false,
        gaze: CGPoint? = nil,
        gazeSource: HoverGazeController? = nil,
        actionTrigger: OctopusActionTrigger? = nil,
        phaseOverride: Double? = nil,
        isLiveAnimated: Bool = true,
        onPoke: (() -> Void)? = nil
    ) {
        self.status = status
        self.palette = palette
        self.size = size
        self.isAllowSide = isAllowSide
        self.gaze = gaze
        self.gazeSource = gazeSource
        self.actionTrigger = actionTrigger
        self.phaseOverride = phaseOverride
        self.isLiveAnimated = isLiveAnimated
        self.onPoke = onPoke
    }

    public var body: some View {
        let resolvedColors = OctopusPaletteColors.resolve(palette: palette, status: status)
        let library = OctopusMotionLibrary.shared
        let mesh = library.mesh(for: size)
        let width = size
        let height = size * 1.06
        let isActiveFrame = actionPulse || statusBurst
        let frameInterval = isActiveFrame ? 1.0 / 60.0 : 1.0 / 30.0

        Group {
            if let phaseOverride {
                let frame = OctopusPhysicsRig.staticFrame(
                    for: status,
                    isAllowSide: isAllowSide,
                    phase: phaseOverride,
                    gaze: gaze
                )
                renderMascot(
                    pose: frame.pose,
                    expression: frame.expression,
                    colors: resolvedColors,
                    mesh: mesh,
                    canvasBuffer: nil,
                    isSettled: false
                )
            } else if isLiveAnimated && !reduceMotion {
                TimelineView(.animation(minimumInterval: frameInterval)) { context in
                    let t = max(0, context.date.timeIntervalSinceReferenceDate)
                    let liveGaze = gaze ?? gazeSource?.gaze
                    let requestedState = OctopusMotionLibrary.stateID(
                        for: status,
                        isAllowSide: isAllowSide
                    )
                    let _ = rig.handleActionTrigger(actionTrigger, now: t)
                    let frame = rig.step(
                        stateId: requestedState,
                        gaze: liveGaze,
                        compact: size < 36,
                        now: t
                    )
                    let settled = rig.isSettled(at: t, gaze: liveGaze)
                    renderMascot(
                        pose: frame.pose,
                        expression: frame.expression,
                        colors: resolvedColors,
                        mesh: mesh,
                        canvasBuffer: projection,
                        isSettled: settled
                    )
                }
            } else {
                let frame = OctopusPhysicsRig.staticFrame(
                    for: status,
                    isAllowSide: isAllowSide,
                    phase: 0.25,
                    gaze: gaze
                )
                renderMascot(
                    pose: frame.pose,
                    expression: frame.expression,
                    colors: resolvedColors,
                    mesh: mesh,
                    canvasBuffer: nil,
                    isSettled: false
                )
            }
        }
        .frame(width: width, height: height)
        .contentShape(Rectangle())
        .task(id: actionTrigger?.id) {
            guard let triggerID = actionTrigger?.id else { return }
            actionPulse = true
            try? await Task.sleep(for: .seconds(0.9))
            guard actionTrigger?.id == triggerID else { return }
            actionPulse = false
        }
        .task(id: status) {
            statusBurst = true
            let burst: Double
            if status == .allSet {
                burst = 3.8
            } else if status == .checkIn {
                burst = 3.1
            } else if status == .idle {
                burst = 0.9
            } else {
                burst = 2.2
            }
            try? await Task.sleep(for: .seconds(burst))
            guard !Task.isCancelled else { return }
            statusBurst = false
        }
        .modifier(PokeGestureModifier(onPoke: onPoke))
    }

    @ViewBuilder
    private func renderMascot(
        pose: OctopusPose,
        expression: OctopusExpressionPreset,
        colors: OctopusPaletteColors,
        mesh: OctopusLODMesh,
        canvasBuffer: OctopusProjectionBuffer?,
        isSettled: Bool
    ) -> some View {
        let library = OctopusMotionLibrary.shared
        let compact = size < 34

        ZStack {
            if !compact && status != .idle {
                Circle()
                    .fill(
                        RadialGradient(
                            colors: [
                                status.glowColor.opacity(0.24),
                                status.accentColor.opacity(0.08),
                                .clear
                            ],
                            center: .center,
                            startRadius: size * 0.08,
                            endRadius: size * 0.78
                        )
                    )
                    .frame(width: size * 1.48, height: size * 1.48)
                    .allowsHitTesting(false)
            }

            Canvas { context, canvasSize in
                drawOctopus(
                    context: &context,
                    canvasSize: canvasSize,
                    library: library,
                    mesh: mesh,
                    buffer: canvasBuffer,
                    isSettled: isSettled,
                    pose: pose,
                    expression: expression,
                    colors: colors,
                    compact: compact
                )
            }
        }
    }

    private func drawOctopus(
        context: inout GraphicsContext,
        canvasSize: CGSize,
        library: OctopusMotionLibrary,
        mesh: OctopusLODMesh,
        buffer: OctopusProjectionBuffer?,
        isSettled: Bool,
        pose: OctopusPose,
        expression: OctopusExpressionPreset,
        colors: OctopusPaletteColors,
        compact: Bool
    ) {
        let vbMinX = -5.0
        let vbMinY = -8.0
        let vbWidth = library.viewWidth + 10.0
        let vbHeight = library.viewHeight + 18.0

        let uniformScale = min(canvasSize.width / vbWidth, canvasSize.height / vbHeight)
        let originOffsetX = (canvasSize.width - vbWidth * uniformScale) * 0.5 - vbMinX * uniformScale
        let originOffsetY = (canvasSize.height - vbHeight * uniformScale) * 0.5 - vbMinY * uniformScale

        func toCanvas(_ x: Double, _ y: Double) -> CGPoint {
            CGPoint(
                x: originOffsetX + x * uniformScale,
                y: originOffsetY + y * uniformScale
            )
        }

        if !compact {
            let shadowScale = OctopusMotionLibrary.clamp(
                1.0 - pose.lift * 0.012 - (pose.squashY - 1.0) * 0.4,
                0.84,
                1.08
            )
            let shadowAlpha = OctopusMotionLibrary.clamp(
                0.42 + abs(pose.lift) * 0.018,
                0.34,
                0.55
            )
            let shadowRect = CGRect(
                x: canvasSize.width * (0.5 - 0.31 * shadowScale),
                y: canvasSize.height * 0.89,
                width: canvasSize.width * 0.62 * shadowScale,
                height: canvasSize.height * 0.08 * shadowScale
            )
            context.fill(
                Path(ellipseIn: shadowRect),
                with: .radialGradient(
                    Gradient(colors: [
                        colors.shadow.opacity(shadowAlpha),
                        colors.shadow.opacity(shadowAlpha * 0.35),
                        .clear
                    ]),
                    center: CGPoint(x: shadowRect.midX, y: shadowRect.midY),
                    startRadius: 0,
                    endRadius: shadowRect.width * 0.52
                )
            )
        }

        let bodyPath = buffer?.surfacePath(
            library: library,
            mesh: mesh,
            pose: pose,
            expression: expression,
            canvasSize: canvasSize,
            reuseIgnoringPose: isSettled
        ) ?? OctopusProjectionBuffer().surfacePath(
            library: library,
            mesh: mesh,
            pose: pose,
            expression: expression,
            canvasSize: canvasSize,
            reuseIgnoringPose: false
        )
        let surfacePath = Path(bodyPath)

        let shading = GraphicsContext.Shading.radialGradient(
            Gradient(stops: [
                .init(color: colors.bodyHi, location: 0.0),
                .init(color: colors.bodyMid, location: 0.52),
                .init(color: colors.bodyLo, location: 1.0)
            ]),
            center: toCanvas(
                library.viewWidth * 0.34 + pose.offsetX * 0.55,
                library.viewHeight * 0.14 + pose.lift * 0.55
            ),
            startRadius: 0,
            endRadius: max(library.viewWidth, library.viewHeight) * 0.95 * uniformScale
        )
        context.fill(surfacePath, with: shading)

        let rotationTransform = OctopusTransform3x3(pose: pose)
        let frontNormal = rotationTransform.apply(x: 0, y: 0, z: 1)
        guard frontNormal.z > 0.015, library.eyeAnchors.count >= 2 else { return }
        let eyeAlpha = OctopusMotionLibrary.clamp(frontNormal.z * 8.0, 0, 1)
        let eyeTransform = OctopusTransform3x3(
            pose: pose,
            squashX: pose.squashX,
            squashY: pose.squashY
        )
        let bodyDepth = library.depthUnit

        context.drawLayer { eyeLayer in
            eyeLayer.clip(to: surfacePath)
            eyeLayer.opacity = eyeAlpha

            let presets = [expression.left, expression.right]
            let eyeScale = OctopusMotionLibrary.eyeScale
            for idx in 0..<2 {
                let anchor = library.eyeAnchors[idx]
                let preset = presets[idx]
                let side = (idx == 0) ? -1.0 : 1.0
                let cx = anchor.x + side * preset.offX * eyeScale + pose.eyeX
                let cy = anchor.y - preset.offY * eyeScale + pose.eyeY
                let clampedEyeOpen = max(0.02, pose.eyeOpen)
                let surfaceNormal = library.frontSurfaceNormal(
                    x: cx - library.loftCenter.x,
                    y: cy - library.loftCenter.y,
                    squashX: pose.squashX,
                    squashY: pose.squashY
                )
                let rotatedNormal = rotationTransform.apply(surfaceNormal)
                guard rotatedNormal.z > 0.02 else { continue }
                let localAlpha = OctopusMotionLibrary.clamp((rotatedNormal.z - 0.02) * 6.0, 0, 1)

                let eyePoints2D: [(x: Double, y: Double)]
                if let oval = preset.oval {
                    let rx = oval.rx * eyeScale
                    let ry = oval.ry * eyeScale * clampedEyeOpen
                    eyePoints2D = (0..<24).map { seg in
                        let angle = (Double(seg) / 24.0) * Double.pi * 2.0
                        return (cx + cos(angle) * rx, cy - sin(angle) * ry)
                    }
                } else {
                    eyePoints2D = preset.points.map { pt in
                        (
                            cx + side * pt.x * eyeScale,
                            cy - pt.y * eyeScale * clampedEyeOpen
                        )
                    }
                }

                let projectedEye = eyePoints2D.map { pt -> CGPoint in
                    let z = library.frontSurfaceZ(
                        x: pt.x - library.loftCenter.x,
                        y: pt.y - library.loftCenter.y
                    ) * bodyDepth + bodyDepth * 0.008 + 0.04
                    let projected = eyeTransform.apply(x: pt.x, y: pt.y, z: z)
                    return toCanvas(
                        library.viewCenterX + projected.x * pose.zoom + pose.offsetX,
                        library.viewCenterY + projected.y * pose.zoom + pose.lift
                    )
                }

                if preset.oval != nil {
                    var eyeArea = 0.0
                    for pointIdx in 0..<projectedEye.count {
                        let nextIdx = (pointIdx + 1) % projectedEye.count
                        let p1 = projectedEye[pointIdx]
                        let p2 = projectedEye[nextIdx]
                        eyeArea += Double(p1.x * p2.y - p2.x * p1.y)
                    }
                    guard eyeArea < 0 else { continue }
                }

                guard let first = projectedEye.first else { continue }
                var eyePath = Path()
                eyePath.move(to: first)
                for pt in projectedEye.dropFirst() {
                    eyePath.addLine(to: pt)
                }

                if preset.oval != nil {
                    eyePath.closeSubpath()
                    eyeLayer.fill(eyePath, with: .color(colors.eye.opacity(localAlpha)))
                } else {
                    let strokeWidth = max(
                        1.4,
                        preset.width * 2.0 * eyeScale * pose.zoom * uniformScale
                    )
                    eyeLayer.stroke(
                        eyePath,
                        with: .color(colors.eye.opacity(localAlpha)),
                        style: StrokeStyle(lineWidth: strokeWidth, lineCap: .round, lineJoin: .round)
                    )
                }
            }
        }
    }
}

private struct PokeGestureModifier: ViewModifier {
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

struct OctopusPaletteColors: Sendable {
    let bodyHi: Color
    let bodyMid: Color
    let bodyLo: Color
    let eye: Color
    let shadow: Color

    private static let cream = OctopusPaletteColors(
        bodyHi: Color(hex: 0xFFFAF0),
        bodyMid: Color(hex: 0xF1EADD),
        bodyLo: Color(hex: 0xCFC5B5),
        eye: Color(hex: 0x161513),
        shadow: Color.black
    )

    private static let violet = buildShadedPalette(base: Color(hex: 0x6438FF), explicitEye: Color(hex: 0xFFF8FF))
    private static let coral = buildShadedPalette(base: Color(hex: 0xFF5C48), explicitEye: Color(hex: 0xFFF9F5))
    private static let mint = buildShadedPalette(base: Color(hex: 0x0F9F7A), explicitEye: Color(hex: 0xF5FFF9))
    private static let amber = buildShadedPalette(base: Color(hex: 0xFFBE3D), explicitEye: Color(hex: 0x2B1B00))

    private static let statusTable: [AgentStatus: OctopusPaletteColors] = {
        var table: [AgentStatus: OctopusPaletteColors] = [:]
        for status in AgentStatus.allCases {
            table[status] = buildShadedPalette(base: status.accentColor)
        }
        return table
    }()

    static func resolve(palette: OctopusColorPalette, status: AgentStatus) -> OctopusPaletteColors {
        switch palette {
        case .cream:
            return cream
        case .statusSync:
            return statusTable[status] ?? cream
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

    private static func buildShadedPalette(base: Color, explicitEye: Color? = nil) -> OctopusPaletteColors {
        let ns = NSColor(base).usingColorSpace(.sRGB) ?? NSColor.white
        let r = Double(ns.redComponent)
        let g = Double(ns.greenComponent)
        let b = Double(ns.blueComponent)

        func mix(_ cr: Double, _ cg: Double, _ cb: Double, with tr: Double, _ tg: Double, _ tb: Double, amount: Double) -> Color {
            Color(
                red: cr + (tr - cr) * amount,
                green: cg + (tg - cg) * amount,
                blue: cb + (tb - cb) * amount
            )
        }

        let hi = mix(r, g, b, with: 1, 1, 1, amount: 0.28)
        let mid = mix(r, g, b, with: 0, 0, 0, amount: 0.04)
        let lo = mix(r, g, b, with: 0, 0, 0, amount: 0.48)

        let eye: Color
        if let explicitEye {
            eye = explicitEye
        } else {
            let luminance = 0.2126 * r + 0.7152 * g + 0.0722 * b
            eye = luminance > 0.42 ? Color(hex: 0x161513) : Color(hex: 0xFFFDF7)
        }

        return OctopusPaletteColors(
            bodyHi: hi,
            bodyMid: mid,
            bodyLo: lo,
            eye: eye,
            shadow: lo
        )
    }
}
