import AppKit
import FizzBoxCore
import SwiftUI

/// Native 3D-lofted Octopus avatar faithful to Avatar Lab's `OctopusAvatar.jsx`,
/// supporting 6 color palettes, cursor gaze tracking, status-driven motion clips &
/// expressions, and interactive poke reactions (`blink`, `nod`, `bounce`, `spin`).
public struct OctopusMascotView: View {
    public let status: AgentStatus
    public var palette: OctopusColorPalette = .cream
    public var size: CGFloat = 46
    public var isAllowSide: Bool = false
    public var gaze: CGPoint? = nil
    public var actionTrigger: OctopusActionTrigger? = nil
    public var phaseOverride: Double? = nil
    public var isLiveAnimated: Bool = true
    public var onPoke: (() -> Void)? = nil

    @State private var rig = OctopusPhysicsRig()
    @State private var localActionTrigger: OctopusActionTrigger?

    public init(
        status: AgentStatus,
        palette: OctopusColorPalette = .cream,
        size: CGFloat = 46,
        isAllowSide: Bool = false,
        gaze: CGPoint? = nil,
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
        self.actionTrigger = actionTrigger
        self.phaseOverride = phaseOverride
        self.isLiveAnimated = isLiveAnimated
        self.onPoke = onPoke
    }

    public var body: some View {
        let resolvedColors = OctopusPaletteColors.resolve(palette: palette, status: status)
        let width = size
        let height = size * 1.06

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
                    colors: resolvedColors
                )
            } else if isLiveAnimated {
                TimelineView(.animation(minimumInterval: 1.0 / 60.0)) { context in
                    let t = context.date.timeIntervalSinceReferenceDate
                    let requestedState = OctopusMotionLibrary.stateID(
                        for: status,
                        isAllowSide: isAllowSide
                    )
                    let activeTrigger = actionTrigger ?? localActionTrigger
                    let _ = rig.handleActionTrigger(activeTrigger, now: t)
                    let frame = rig.step(
                        stateId: requestedState,
                        gaze: gaze,
                        compact: size < 36,
                        now: t
                    )
                    renderMascot(
                        pose: frame.pose,
                        expression: frame.expression,
                        colors: resolvedColors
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
                    colors: resolvedColors
                )
            }
        }
        .frame(width: width, height: height)
        .contentShape(Rectangle())
        .modifier(PokeGestureModifier(onPoke: onPoke))
    }

    @ViewBuilder
    private func renderMascot(
        pose: OctopusPose,
        expression: OctopusExpressionPreset,
        colors: OctopusPaletteColors
    ) -> some View {
        let library = OctopusMotionLibrary.shared
        let compact = size < 34

        ZStack {
            if !compact && status != .idle {
                // Soft OLED atmospheric status halo behind the octopus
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
        pose: OctopusPose,
        expression: OctopusExpressionPreset,
        colors: OctopusPaletteColors,
        compact: Bool
    ) {
        let vbMinX = -5.0
        let vbMinY = -8.0
        let vbWidth = library.viewWidth + 10.0
        let vbHeight = library.viewHeight + 18.0

        let scaleX = canvasSize.width / vbWidth
        let scaleY = canvasSize.height / vbHeight
        let uniformScale = min(scaleX, scaleY)
        let originOffsetX = (canvasSize.width - vbWidth * uniformScale) * 0.5 - vbMinX * uniformScale
        let originOffsetY = (canvasSize.height - vbHeight * uniformScale) * 0.5 - vbMinY * uniformScale

        func toCanvas(_ x: Double, _ y: Double) -> CGPoint {
            CGPoint(
                x: originOffsetX + x * uniformScale,
                y: originOffsetY + y * uniformScale
            )
        }

        // Ground shadow ellipse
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

        let pointStride = size < 96 ? 2 : 1
        let ringStride = size < 38 ? 2 : 1
        var selectedRings: [[OctopusPoint3D]] = []
        var equatorIndexInSelected = -1
        for ringIdx in stride(from: 0, to: library.rings.count, by: ringStride) {
            if ringIdx == library.equatorIndex {
                equatorIndexInSelected = selectedRings.count
            }
            selectedRings.append(library.rings[ringIdx])
        }
        if selectedRings.last?.count != library.rings.last?.count || ringStride > 1 {
            if (library.rings.count - 1) % ringStride != 0 {
                selectedRings.append(library.rings[library.rings.count - 1])
            }
        }
        if equatorIndexInSelected < 0 {
            equatorIndexInSelected = selectedRings.count / 2
        }

        let bodyDepth = library.depthUnit
        var rotatedRings: [[OctopusPoint3D]] = []
        var projectedRings: [[CGPoint]] = []
        rotatedRings.reserveCapacity(selectedRings.count)
        projectedRings.reserveCapacity(selectedRings.count)

        for ring in selectedRings {
            var rotated: [OctopusPoint3D] = []
            var projected: [CGPoint] = []
            let approxCount = (ring.count + pointStride - 1) / pointStride
            rotated.reserveCapacity(approxCount)
            projected.reserveCapacity(approxCount)

            for idx in stride(from: 0, to: ring.count, by: pointStride) {
                let pt = ring[idx]
                let rot = library.rotatePoint(
                    OctopusPoint3D(
                        x: pt.x * pose.squashX,
                        y: pt.y * pose.squashY,
                        z: pt.z * bodyDepth
                    ),
                    pose: pose
                )
                rotated.append(rot)
                projected.append(
                    toCanvas(
                        library.viewCenterX + rot.x * pose.zoom + pose.offsetX,
                        library.viewCenterY + rot.y * pose.zoom + pose.lift
                    )
                )
            }
            rotatedRings.append(rotated)
            projectedRings.append(projected)
        }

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

        // Draw equator base silhouette
        if equatorIndexInSelected >= 0, equatorIndexInSelected < projectedRings.count {
            let eqPts = projectedRings[equatorIndexInSelected]
            if let first = eqPts.first {
                var basePath = Path()
                basePath.move(to: first)
                for pt in eqPts.dropFirst() {
                    basePath.addLine(to: pt)
                }
                basePath.closeSubpath()
                context.fill(basePath, with: shading)
            }
        }

        // Collect front-facing quads sorted back-to-front
        struct QuadItem {
            let depth: Double
            let p0: CGPoint
            let p1: CGPoint
            let p2: CGPoint
            let p3: CGPoint
        }
        var quads: [QuadItem] = []
        for rIdx in 0..<max(0, rotatedRings.count - 1) {
            let backRot = rotatedRings[rIdx]
            let frontRot = rotatedRings[rIdx + 1]
            let backProj = projectedRings[rIdx]
            let frontProj = projectedRings[rIdx + 1]
            let count = backRot.count
            for idx in 0..<count {
                let next = (idx + 1) % count
                let tx = backRot[next].x - backRot[idx].x
                let ty = backRot[next].y - backRot[idx].y

                let rx = frontRot[idx].x - backRot[idx].x
                let ry = frontRot[idx].y - backRot[idx].y

                let nz = rx * ty - ry * tx
                if nz <= 0 { continue }

                let avgDepth = (backRot[idx].z + backRot[next].z + frontRot[idx].z + frontRot[next].z) * 0.25
                quads.append(
                    QuadItem(
                        depth: avgDepth,
                        p0: backProj[idx],
                        p1: backProj[next],
                        p2: frontProj[next],
                        p3: frontProj[idx]
                    )
                )
            }
        }
        quads.sort { $0.depth < $1.depth }

        var surfacePath = Path()
        for q in quads {
            surfacePath.move(to: q.p0)
            surfacePath.addLine(to: q.p1)
            surfacePath.addLine(to: q.p2)
            surfacePath.addLine(to: q.p3)
            surfacePath.closeSubpath()
        }
        context.fill(surfacePath, with: shading)

        // Draw 3D-projected eyes clipped to surface
        let frontNormal = library.rotatePoint(OctopusPoint3D(x: 0, y: 0, z: 1), pose: pose)
        guard frontNormal.z > 0.015, library.eyeAnchors.count >= 2 else { return }
        let eyeAlpha = OctopusMotionLibrary.clamp(frontNormal.z * 8.0, 0, 1)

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

                let eyePoints2D: [(x: Double, y: Double)]
                if let oval = preset.oval {
                    let rx = oval.rx * eyeScale
                    let ry = oval.ry * eyeScale * pose.eyeOpen
                    eyePoints2D = (0..<24).map { seg in
                        let angle = (Double(seg) / 24.0) * Double.pi * 2.0
                        return (cx + cos(angle) * rx, cy - sin(angle) * ry)
                    }
                } else {
                    eyePoints2D = preset.points.map { pt in
                        (
                            cx + side * pt.x * eyeScale,
                            cy - pt.y * eyeScale * pose.eyeOpen
                        )
                    }
                }

                let projectedEye = eyePoints2D.map { pt -> CGPoint in
                    let z = library.frontSurfaceZ(
                        x: pt.x - library.loftCenter.x,
                        y: pt.y - library.loftCenter.y
                    ) * bodyDepth + bodyDepth * 0.008 + 0.04
                    let p = library.projectPoint(OctopusPoint3D(x: pt.x, y: pt.y, z: z), pose: pose)
                    return toCanvas(p.x, p.y)
                }

                guard let first = projectedEye.first else { continue }
                var eyePath = Path()
                eyePath.move(to: first)
                for pt in projectedEye.dropFirst() {
                    eyePath.addLine(to: pt)
                }

                if preset.oval != nil {
                    eyePath.closeSubpath()
                    eyeLayer.fill(eyePath, with: .color(colors.eye))
                } else {
                    let strokeWidth = max(
                        1.4,
                        preset.width * 2.0 * eyeScale * pose.zoom * uniformScale
                    )
                    eyeLayer.stroke(
                        eyePath,
                        with: .color(colors.eye),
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

// MARK: - Palette Resolution

struct OctopusPaletteColors {
    let bodyHi: Color
    let bodyMid: Color
    let bodyLo: Color
    let eye: Color
    let shadow: Color

    static func resolve(palette: OctopusColorPalette, status: AgentStatus) -> OctopusPaletteColors {
        switch palette {
        case .cream:
            return OctopusPaletteColors(
                bodyHi: Color(hex: 0xFFFAF0),
                bodyMid: Color(hex: 0xF1EADD),
                bodyLo: Color(hex: 0xCFC5B5),
                eye: Color(hex: 0x161513),
                shadow: Color.black
            )
        case .statusSync:
            return buildShadedPalette(base: status.accentColor)
        case .violet:
            return buildShadedPalette(base: Color(hex: 0x6438FF), explicitEye: Color(hex: 0xFFF8FF))
        case .coral:
            return buildShadedPalette(base: Color(hex: 0xFF5C48), explicitEye: Color(hex: 0xFFF9F5))
        case .mint:
            return buildShadedPalette(base: Color(hex: 0x0F9F7A), explicitEye: Color(hex: 0xF5FFF9))
        case .amber:
            return buildShadedPalette(base: Color(hex: 0xFFBE3D), explicitEye: Color(hex: 0x2B1B00))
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
