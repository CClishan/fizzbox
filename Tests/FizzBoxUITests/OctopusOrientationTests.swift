import CoreGraphics
import Foundation
import Testing
@testable import FizzBoxUI

@Suite("Octopus orientation")
@MainActor
struct OctopusOrientationTests {
    @Test func fullTurnEasterEggEndsFacingFront() {
        let pose = runEasterEggs(count: 3)
        #expect(frontNormalZ(for: pose) > 0.5)
    }

    @Test func backflipEasterEggEndsUpright() {
        let pose = runEasterEggs(count: 16)
        #expect(frontNormalZ(for: pose) > 0.5)
    }

    @Test func outlineRadiiAreSmoothAndPositiveAcrossAllAngles() {
        let radii = OctopusMotionLibrary.shared.outlineRadii
        #expect(radii.count == 360)
        for radius in radii {
            #expect(radius > 20.0)
            #expect(radius < 55.0)
        }
        var maxStep = 0.0
        for index in radii.indices {
            let next = (index + 1) % radii.count
            maxStep = max(maxStep, abs(radii[next] - radii[index]))
        }
        #expect(maxStep < 4.0)
    }

    @Test func calmOvalEyeSurfaceZIsSymmetricAndSmooth() {
        let library = OctopusMotionLibrary.shared
        let calm = library.expressionPreset(named: "calm")
        let presets = [calm.left, calm.right]
        for idx in 0..<2 {
            let anchor = library.eyeAnchors[idx]
            let preset = presets[idx]
            guard let oval = preset.oval else {
                Issue.record("calm preset is missing an oval")
                continue
            }
            let side = (idx == 0) ? -1.0 : 1.0
            let cx = anchor.x + side * preset.offX * OctopusMotionLibrary.eyeScale
            let cy = anchor.y - preset.offY * OctopusMotionLibrary.eyeScale
            let rx = oval.rx * OctopusMotionLibrary.eyeScale
            let ry = oval.ry * OctopusMotionLibrary.eyeScale
            for seg in 0..<24 {
                let angle = (Double(seg) / 24.0) * Double.pi * 2.0
                let px = cx + cos(angle) * rx
                let py = cy - sin(angle) * ry
                let z = library.frontSurfaceZ(
                    x: px - library.loftCenter.x,
                    y: py - library.loftCenter.y
                )
                #expect(z > 0.85)
            }
        }
    }

    @Test func surfacePathSubpathsHaveUniformCCWWindingAcrossAll3DAngles() {
        let library = OctopusMotionLibrary.shared
        let meshes = [library.fullLOD, library.mediumLOD, library.compactLOD]
        let expression = library.expressionPreset(named: "calm")
        let canvasSize = CGSize(width: 120, height: 128)
        for yaw in stride(from: -180.0, through: 180.0, by: 15.0) {
            for pitch in stride(from: -90.0, through: 90.0, by: 15.0) {
                for roll in [-30.0, 0.0, 30.0] {
                    let pose = makePose(yaw: yaw, pitch: pitch, roll: roll)
                    for mesh in meshes {
                        let buffer = OctopusProjectionBuffer()
                        let path = buffer.surfacePath(
                            library: library,
                            mesh: mesh,
                            pose: pose,
                            expression: expression,
                            canvasSize: canvasSize
                        )
                        let areas = subpathAreas(path)
                        for area in areas {
                            #expect(area <= 1e-6)
                        }
                    }
                }
            }
        }
    }

    @Test func renderedBodyHasNoHollowInteriorAtAnyAngle() {
        let library = OctopusMotionLibrary.shared
        let expression = library.expressionPreset(named: "calm")
        let canvasSize = CGSize(width: 120, height: 128)
        let fixedPoses: [(Double, Double, Double)] = [
            (-16, -7, 0),
            (-36.6, 13.2, 22.5),
            (85, 0, 0),
            (-85, 0, 0),
            (88, 0, 0),
            (-88, 0, 0),
            (90, 0, 0),
            (-90, 0, 0),
            (110, 15, 0),
            (135, -10, 0),
            (155, 20, -15),
            (180, 0, 0),
            (-135, -15, 10),
            (0, 60, 0),
            (0, 90, 0),
            (0, 135, 0),
            (0, 180, 0)
        ]
        for angles in fixedPoses {
            let pose = makePose(yaw: angles.0, pitch: angles.1, roll: angles.2)
            for mesh in [library.fullLOD, library.compactLOD] {
                assertSolidRaster(
                    library: library,
                    mesh: mesh,
                    pose: pose,
                    expression: expression,
                    canvasSize: canvasSize,
                    label: "\(angles)"
                )
            }
        }
        let clipNames = [
            "Done_A",
            "Working_A",
            "Working_B",
            "Working_D",
            "Working_F",
            "Rotation_A",
            "Rotation_B",
            "Logo_A",
            "Bodymoves_A",
            "Streaming_C"
        ]
        for name in clipNames {
            guard let duration = library.duration(named: name), duration > 0 else {
                Issue.record("missing clip \(name)")
                continue
            }
            for fraction in [0.0, 0.25, 0.5, 0.75] {
                let sample = library.sampleClipNamed(name, time: duration * fraction)
                let pose = OctopusPose(
                    yaw: OctopusPose.base.yaw + sample.rotation.y,
                    pitch: OctopusPose.base.pitch + sample.rotation.x,
                    roll: sample.rotation.z,
                    offsetX: sample.position.x,
                    lift: sample.position.y,
                    squashX: sample.squash.x,
                    squashY: sample.squash.y,
                    eyeX: 0,
                    eyeY: 0,
                    eyeOpen: 1 - sample.lids,
                    zoom: 1
                )
                let expressionName = library.expressionNames.contains(sample.expression)
                    ? sample.expression
                    : "calm"
                let expression = library.expressionPreset(named: expressionName)
                for mesh in [library.fullLOD, library.compactLOD] {
                    assertSolidRaster(
                        library: library,
                        mesh: mesh,
                        pose: pose,
                        expression: expression,
                        canvasSize: canvasSize,
                        label: "\(name)@\(fraction)"
                    )
                }
            }
        }
    }

    @Test func eyesHaveNoSpikesOrBackfaceInversionAcrossAllAngles() {
        let library = OctopusMotionLibrary.shared
        let calm = library.expressionPreset(named: "calm")
        guard let calmOval = calm.left.oval else {
            Issue.record("calm preset is missing an oval")
            return
        }
        var presetNames = Array(library.expressions.keys).sorted()
        if !presetNames.contains("calm") {
            presetNames.append("calm")
        }
        let canvasSize = CGSize(width: 120, height: 128)
        for name in presetNames {
            let preset = library.expressionPreset(named: name)
            for yaw in stride(from: -85.0, through: 85.0, by: 10.0) {
                for pitch in stride(from: -60.0, through: 60.0, by: 15.0) {
                    for roll in [-25.0, 0.0, 25.0] {
                        let pose = makePose(yaw: yaw, pitch: pitch, roll: roll)
                        let eyeTransform = OctopusTransform3x3(
                            pose: pose,
                            squashX: pose.squashX,
                            squashY: pose.squashY
                        )
                        let rotationTransform = OctopusTransform3x3(pose: pose)
                        let eyes = [preset.left, preset.right]
                        for idx in 0..<2 {
                            let anchor = library.eyeAnchors[idx]
                            let eyePreset = eyes[idx]
                            let side = (idx == 0) ? -1.0 : 1.0
                            let cx = anchor.x + side * eyePreset.offX * OctopusMotionLibrary.eyeScale
                            let cy = anchor.y - eyePreset.offY * OctopusMotionLibrary.eyeScale
                            let normal = library.frontSurfaceNormal(
                                x: cx - library.loftCenter.x,
                                y: cy - library.loftCenter.y,
                                squashX: pose.squashX,
                                squashY: pose.squashY
                            )
                            guard rotationTransform.apply(normal).z > 0.02 else { continue }
                            let rx = calmOval.rx * OctopusMotionLibrary.eyeScale
                            let ry = calmOval.ry * OctopusMotionLibrary.eyeScale
                            var contour: [CGPoint] = []
                            contour.reserveCapacity(24)
                            for seg in 0..<24 {
                                let angle = (Double(seg) / 24.0) * Double.pi * 2.0
                                let px = cx + cos(angle) * rx
                                let py = cy - sin(angle) * ry
                                let z = library.frontSurfaceZ(
                                    x: px - library.loftCenter.x,
                                    y: py - library.loftCenter.y
                                ) * library.depthUnit + library.depthUnit * 0.008 + 0.04
                                let projected = eyeTransform.apply(x: px, y: py, z: z)
                                contour.append(
                                    canvasPoint(
                                        library: library,
                                        pose: pose,
                                        rotatedX: projected.x,
                                        rotatedY: projected.y,
                                        canvasSize: canvasSize
                                    )
                                )
                            }
                            let area = polygonArea(contour)
                            #expect(area < 0)
                            let edges = edgeLengths(contour)
                            var sorted = edges
                            sorted.sort()
                            let median = sorted[sorted.count / 2]
                            let ratio = edges.max()! / max(median, 1e-9)
                            #expect(ratio < 2.5)
                        }
                    }
                }
            }
        }
    }

    private func makePose(yaw: Double, pitch: Double, roll: Double) -> OctopusPose {
        OctopusPose(
            yaw: yaw,
            pitch: pitch,
            roll: roll,
            offsetX: 0,
            lift: 0,
            squashX: 1,
            squashY: 1,
            eyeX: 0,
            eyeY: 0,
            eyeOpen: 1,
            zoom: 1
        )
    }

    private func canvasPoint(
        library: OctopusMotionLibrary,
        pose: OctopusPose,
        rotatedX: Double,
        rotatedY: Double,
        canvasSize: CGSize
    ) -> CGPoint {
        let vbMinX = -5.0
        let vbMinY = -8.0
        let vbWidth = library.viewWidth + 10.0
        let vbHeight = library.viewHeight + 18.0
        let uniformScale = min(canvasSize.width / vbWidth, canvasSize.height / vbHeight)
        let originOffsetX = (canvasSize.width - vbWidth * uniformScale) * 0.5 - vbMinX * uniformScale
        let originOffsetY = (canvasSize.height - vbHeight * uniformScale) * 0.5 - vbMinY * uniformScale
        return CGPoint(
            x: originOffsetX + (library.viewCenterX + rotatedX * pose.zoom + pose.offsetX) * uniformScale,
            y: originOffsetY + (library.viewCenterY + rotatedY * pose.zoom + pose.lift) * uniformScale
        )
    }

    private func polygonArea(_ points: [CGPoint]) -> Double {
        var area = 0.0
        for index in points.indices {
            let next = (index + 1) % points.count
            area += Double(points[index].x * points[next].y - points[next].x * points[index].y)
        }
        return area
    }

    private func edgeLengths(_ points: [CGPoint]) -> [Double] {
        var lengths: [Double] = []
        for index in points.indices {
            let next = (index + 1) % points.count
            lengths.append(hypot(points[next].x - points[index].x, points[next].y - points[index].y))
        }
        return lengths
    }

    private func subpathAreas(_ path: CGPath) -> [Double] {
        var areas: [Double] = []
        var current: [CGPoint] = []
        path.applyWithBlock { elementPointer in
            let element = elementPointer.pointee
            switch element.type {
            case .moveToPoint:
                current = [element.points[0]]
            case .addLineToPoint:
                current.append(element.points[0])
            case .addQuadCurveToPoint:
                current.append(element.points[1])
            case .addCurveToPoint:
                current.append(element.points[2])
            case .closeSubpath:
                if current.count >= 3 {
                    areas.append(polygonArea(current))
                }
                current = []
            @unknown default:
                current = []
            }
        }
        return areas
    }

    private func assertSolidRaster(
        library: OctopusMotionLibrary,
        mesh: OctopusLODMesh,
        pose: OctopusPose,
        expression: OctopusExpressionPreset,
        canvasSize: CGSize,
        label: String
    ) {
        let width = Int(canvasSize.width)
        let height = Int(canvasSize.height)
        var bitmap = [UInt8](repeating: 0, count: width * height)
        let path = OctopusProjectionBuffer().surfacePath(
            library: library,
            mesh: mesh,
            pose: pose,
            expression: expression,
            canvasSize: canvasSize
        )
        bitmap.withUnsafeMutableBytes { raw in
            guard let context = CGContext(
                data: raw.baseAddress,
                width: width,
                height: height,
                bitsPerComponent: 8,
                bytesPerRow: width,
                space: CGColorSpaceCreateDeviceGray(),
                bitmapInfo: CGImageAlphaInfo.none.rawValue
            ) else {
                Issue.record("failed to create raster context for \(label)")
                return
            }
            context.setFillColor(CGColor(gray: 0, alpha: 1))
            context.fill(CGRect(x: 0, y: 0, width: canvasSize.width, height: canvasSize.height))
            context.translateBy(x: 0, y: canvasSize.height)
            context.scaleBy(x: 1, y: -1)
            context.setFillColor(CGColor(gray: 1, alpha: 1))
            context.addPath(path)
            context.fillPath()
        }

        var filled = 0
        for value in bitmap where value >= 128 {
            filled += 1
        }
        #expect(filled > 1200, "\(label) filled \(filled)")

        let rotated = OctopusTransform3x3(
            pose: pose,
            squashX: pose.squashX,
            squashY: pose.squashY,
            depthUnit: library.depthUnit
        ).apply(OctopusPoint3D(x: library.loftCenter.x, y: library.loftCenter.y, z: 0))
        let center = canvasPoint(
            library: library,
            pose: pose,
            rotatedX: rotated.x,
            rotatedY: rotated.y,
            canvasSize: canvasSize
        )
        let centerX = Int(center.x.rounded())
        let centerY = Int(center.y.rounded())
        if centerX >= 0, centerX < width, centerY >= 0, centerY < height {
            #expect(bitmap[centerY * width + centerX] == 255, "\(label) center not opaque")
        } else {
            Issue.record("\(label) center out of bounds")
        }

        #expect(enclosedHoles(in: bitmap, width: width, height: height) == 0, "\(label) has enclosed holes")
    }

    private func enclosedHoles(in bitmap: [UInt8], width: Int, height: Int) -> Int {
        var visited = [Bool](repeating: false, count: width * height)
        var stack: [Int] = []
        func push(_ index: Int) {
            if bitmap[index] < 128 && !visited[index] {
                visited[index] = true
                stack.append(index)
            }
        }
        for x in 0..<width {
            push(x)
            push((height - 1) * width + x)
        }
        for y in 0..<height {
            push(y * width)
            push(y * width + width - 1)
        }
        while let index = stack.popLast() {
            let x = index % width
            let y = index / width
            if x > 0 { push(index - 1) }
            if x < width - 1 { push(index + 1) }
            if y > 0 { push(index - width) }
            if y < height - 1 { push(index + width) }
        }
        var holes = 0
        for index in 0..<bitmap.count where bitmap[index] < 128 && !visited[index] {
            holes += 1
        }
        return holes
    }

    private func frontNormalZ(for pose: OctopusPose) -> Double {
        OctopusMotionLibrary.shared
            .rotatePoint(OctopusPoint3D(x: 0, y: 0, z: 1), pose: pose)
            .z
    }

    private func runEasterEggs(count: Int) -> OctopusPose {
        let rig = OctopusPhysicsRig()
        var now = 1_000.0
        _ = rig.step(stateId: "working", gaze: nil, compact: false, now: now)
        for _ in 0..<count {
            rig.performAction(.easterEgg, now: now)
        }
        for _ in 0..<720 {
            now += 1.0 / 60.0
            _ = rig.step(stateId: "working", gaze: nil, compact: false, now: now)
        }
        return rig.step(stateId: "working", gaze: nil, compact: false, now: now).pose
    }
}
