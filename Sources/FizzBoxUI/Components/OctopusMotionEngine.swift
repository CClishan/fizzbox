import CoreGraphics
import FizzBoxCore
import Foundation

// MARK: - 3D Geometry Primitives

struct OctopusPoint3D: Sendable {
    var x: Double
    var y: Double
    var z: Double
}

struct OctopusPose: Sendable {
    var yaw: Double
    var pitch: Double
    var roll: Double
    var offsetX: Double
    var lift: Double
    var squashX: Double
    var squashY: Double
    var eyeX: Double
    var eyeY: Double
    var eyeOpen: Double
    var zoom: Double

    static let base = OctopusPose(
        yaw: -16,
        pitch: -7,
        roll: 0,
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

struct OctopusEyePreset: Sendable {
    let offX: Double
    let offY: Double
    let width: Double
    let oval: (rx: Double, ry: Double)?
    let points: [(x: Double, y: Double)]
}

struct OctopusExpressionPreset: Sendable {
    let left: OctopusEyePreset
    let right: OctopusEyePreset
}

struct OctopusMotionSample: Sendable {
    var rotation: (x: Double, y: Double, z: Double)
    var position: (x: Double, y: Double)
    var squash: (x: Double, y: Double)
    var scale: Double?
    var lids: Double
    var expression: String
    var stateId: String
}

// MARK: - Decodable Schema

private struct RawMotionDocument: Decodable {
    let clips: [RawClip]
    let aliases: [String: String]?
    let expressionAliases: [String: String]?
    let expressionNames: [String]
}

private struct RawClip: Decodable {
    let name: String
    let duration: Double
    let restTime: Double?
    let tracks: [String: [RawKeyframe]]
}

private struct RawKeyframe: Decodable {
    let t: Double
    let v: RawKeyframeValue
    let ease: [Double]?
}

private enum RawKeyframeValue: Decodable {
    case numbers([Double])
    case string(String)

    init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()
        if let str = try? container.decode(String.self) {
            self = .string(str)
        } else if let arr = try? container.decode([Double].self) {
            self = .numbers(arr)
        } else if let num = try? container.decode(Double.self) {
            self = .numbers([num])
        } else {
            self = .numbers([])
        }
    }
}

private struct RawEyePreset: Decodable {
    let off: [Double]
    let wid: Double
    let oval: [Double]?
    let pts: [[Double]]
}

// MARK: - Compiled Motion & Expression Library

private struct CompiledKeyframe: Sendable {
    let t: Double
    let v: [Double]
    let ease: (Double, Double, Double, Double)
}

private struct CompiledExpressionEvent: Sendable {
    let t: Double
    let name: String
}

private struct CompiledClip: Sendable {
    let name: String
    let duration: Double
    let tracks: [String: [CompiledKeyframe]]
    let expressions: [CompiledExpressionEvent]
}

private struct StateDefinition: Sendable {
    let id: String
    let clips: [String]
    let expression: String
    let pinExpression: Bool
    let settleAfter: Double?

    init(
        id: String,
        clips: [String],
        expression: String,
        pinExpression: Bool,
        settleAfter: Double? = nil
    ) {
        self.id = id
        self.clips = clips
        self.expression = expression
        self.pinExpression = pinExpression
        self.settleAfter = settleAfter
    }
}

public final class OctopusMotionLibrary: Sendable {
    public static let shared = OctopusMotionLibrary()

    static let defaultEase: (Double, Double, Double, Double) = (0.42, 0, 0.58, 1)
    static let bridgeEase: (Double, Double, Double, Double) = (0.4, 0, 0.2, 1)
    static let faceEase: (Double, Double, Double, Double) = (0.4, 0.06, 0.18, 1)
    static let bridgeSeconds: Double = 0.35
    static let faceMorphSeconds: Double = 0.28
    static let blinkSeconds: Double = 0.26
    static let eyeScale: Double = 28.46
    static let radialResolution: Int = 360

    let viewWidth: Double
    let viewHeight: Double
    let viewCenterX: Double
    let viewCenterY: Double
    let depthUnit: Double
    let loftPower: Double
    let ringSteps: Int

    let outlinePoints: [(x: Double, y: Double)]
    let loftCenter: (x: Double, y: Double)
    let eyeAnchors: [(x: Double, y: Double)]
    let rings: [[OctopusPoint3D]]
    let equatorIndex: Int
    let outlineRadii: [Double]

    private let clips: [String: CompiledClip]
    let expressions: [String: OctopusExpressionPreset]
    let expressionAliases: [String: String]
    let expressionNames: Set<String>
    private let states: [String: StateDefinition]

    public var clipCount: Int { clips.count }
    public var expressionCount: Int { expressions.count }
    public var ringCount: Int { rings.count }

    static let easterEggClipNames = [
        "Bodymoves_A",
        "Done_C",
        "Idle_A",
        "Logo_A",
        "Logo_B",
        "Marketing_A",
        "Marketing_B",
        "Marketing_C",
        "Marketing_D",
        "Rotation_A",
        "Rotation_B",
        "Rotation_C",
        "Streaming_A",
        "Streaming_B",
        "Streaming_C",
        "Working_A",
        "Working_B",
        "Working_E",
        "Working_F"
    ]

    private init() {
        self.viewWidth = OctopusMotionData.viewWidth
        self.viewHeight = OctopusMotionData.viewHeight
        self.viewCenterX = OctopusMotionData.viewCenterX
        self.viewCenterY = OctopusMotionData.viewCenterY
        self.depthUnit = OctopusMotionData.depthUnit
        self.loftPower = OctopusMotionData.loftPower
        self.ringSteps = OctopusMotionData.ringSteps

        let parsedPoints: [(x: Double, y: Double)] = OctopusMotionData.pointData
            .split(separator: " ")
            .compactMap { pair in
                let coords = pair.split(separator: ",")
                guard coords.count == 2,
                      let x = Double(coords[0]),
                      let y = Double(coords[1]) else {
                    return nil
                }
                return (x: x - OctopusMotionData.viewCenterX, y: y - OctopusMotionData.viewCenterY)
            }
        self.outlinePoints = parsedPoints

        let count = max(1, parsedPoints.count)
        let sum = parsedPoints.reduce((x: 0.0, y: 0.0)) { acc, pt in
            (x: acc.x + pt.x, y: acc.y + pt.y)
        }
        let center = (x: sum.x / Double(count), y: sum.y / Double(count))
        self.loftCenter = center

        self.eyeAnchors = [
            (x: 31.94 - OctopusMotionData.viewCenterX, y: 37.28 - OctopusMotionData.viewCenterY),
            (x: 52.53 - OctopusMotionData.viewCenterX, y: 37.28 - OctopusMotionData.viewCenterY)
        ]

        var builtRings: [[OctopusPoint3D]] = []
        builtRings.reserveCapacity(OctopusMotionData.ringSteps + 1)
        for index in 0...OctopusMotionData.ringSteps {
            let angle = -Double.pi / 2.0 + (Double.pi * Double(index)) / Double(OctopusMotionData.ringSteps)
            let scale = pow(max(0.0, cos(angle)), OctopusMotionData.loftPower)
            let z = sin(angle)
            let ringPoints = parsedPoints.map { pt in
                OctopusPoint3D(
                    x: center.x + (pt.x - center.x) * scale,
                    y: center.y + (pt.y - center.y) * scale,
                    z: z
                )
            }
            builtRings.append(ringPoints)
        }
        self.rings = builtRings
        self.equatorIndex = OctopusMotionData.ringSteps / 2

        self.outlineRadii = (0..<Self.radialResolution).map { index in
            let angle = (Double(index) / Double(Self.radialResolution)) * Double.pi * 2.0
            return Self.rawOutlineRadius(angle: angle, points: parsedPoints, loftCenter: center)
        }

        let decoder = JSONDecoder()

        let rawExpressions = (try? decoder.decode(
            [String: [RawEyePreset]].self,
            from: Data(OctopusMotionData.expressionsJSON.utf8)
        )) ?? [:]

        var compiledExpressions: [String: OctopusExpressionPreset] = [:]
        for (name, eyes) in rawExpressions where eyes.count >= 2 {
            compiledExpressions[name] = OctopusExpressionPreset(
                left: Self.convertEyePreset(eyes[0]),
                right: Self.convertEyePreset(eyes[1])
            )
        }
        self.expressions = compiledExpressions

        let rawMotion = try? decoder.decode(
            RawMotionDocument.self,
            from: Data(OctopusMotionData.motionJSON.utf8)
        )
        let trackAliases = rawMotion?.aliases ?? [:]
        let exprAliases = rawMotion?.expressionAliases ?? [:]
        let exprNames = Set(rawMotion?.expressionNames ?? Array(compiledExpressions.keys))
        self.expressionAliases = exprAliases
        self.expressionNames = exprNames

        var compiledClips: [String: CompiledClip] = [:]
        for rawClip in rawMotion?.clips ?? [] {
            compiledClips[rawClip.name] = Self.compileClip(
                rawClip,
                trackAliases: trackAliases,
                expressionAliases: exprAliases,
                expressionNames: exprNames
            )
        }
        self.clips = compiledClips

        self.states = [
            "idle": StateDefinition(id: "idle", clips: ["Idle_B", "Idle_D"], expression: "neutral", pinExpression: false),
            "working": StateDefinition(id: "working", clips: ["Working_D"], expression: "neutral", pinExpression: false),
            "curious": StateDefinition(id: "curious", clips: ["Idle_B"], expression: "inspecting", pinExpression: true),
            "notifying": StateDefinition(id: "notifying", clips: ["Done_B"], expression: "surprised", pinExpression: true, settleAfter: 1.8),
            "confused": StateDefinition(id: "confused", clips: ["Blocked_A"], expression: "confused", pinExpression: true, settleAfter: 2.12),
            "celebrate": StateDefinition(id: "celebrate", clips: ["Done_A"], expression: "happy", pinExpression: true, settleAfter: 3.7),
            "failed": StateDefinition(id: "failed", clips: ["Blocked_B"], expression: "sad", pinExpression: true, settleAfter: 3.0),
            "drowsy": StateDefinition(id: "drowsy", clips: ["Blocked_C"], expression: "sleepy", pinExpression: true, settleAfter: 1.4)
        ]
    }

    public static func stateID(for status: AgentStatus, isAllowSide: Bool = false) -> String {
        switch status {
        case .onIt:
            return "working"
        case .teamWork:
            return "curious"
        case .yourTurn:
            return isAllowSide ? "curious" : "notifying"
        case .overToYou:
            return "confused"
        case .allSet:
            return "celebrate"
        case .checkIn:
            return "failed"
        case .stillThere:
            return "drowsy"
        case .idle:
            return "idle"
        }
    }

    public static func staticSampleTime(for status: AgentStatus, isAllowSide: Bool = false, phase: Double = 0) -> Double {
        let p = max(-1.0, min(2.0, phase))
        switch status {
        case .onIt:
            return 1.9 + p * 0.9
        case .teamWork:
            return 1.05 + p * 0.25
        case .yourTurn:
            return isAllowSide ? (1.05 + p * 0.25) : (0.34 + p * 0.16)
        case .overToYou:
            return 0.72 + p * 0.2
        case .allSet:
            return 0.44 + p * 0.18
        case .checkIn:
            return 1.26 + p * 0.15
        case .stillThere:
            return 0.35 + p * 0.2
        case .idle:
            return 1.62 + p * 0.4
        }
    }

    // MARK: - Surface Projection Helpers

    func frontSurfaceZ(x: Double, y: Double) -> Double {
        let distance = hypot(x, y)
        if distance < 0.001 { return 1.0 }
        let boundary = outlineRadiusAt(x: x, y: y)
        let ringScale = Self.clamp(distance / max(boundary, 0.001), 0.0, 1.0)
        let cosine = pow(ringScale, 1.0 / loftPower)
        return sqrt(max(0.0, 1.0 - cosine * cosine))
    }

    func rotatePoint(_ point: OctopusPoint3D, pose: OctopusPose) -> OctopusPoint3D {
        let yaw = pose.yaw * (Double.pi / 180.0)
        let pitch = pose.pitch * (Double.pi / 180.0)
        let roll = pose.roll * (Double.pi / 180.0)

        let cosYaw = cos(yaw)
        let sinYaw = sin(yaw)
        let cosPitch = cos(pitch)
        let sinPitch = sin(pitch)
        let cosRoll = cos(roll)
        let sinRoll = sin(roll)

        let yAfterPitch = point.y * cosPitch - point.z * sinPitch
        let zAfterPitch = point.y * sinPitch + point.z * cosPitch
        let xAfterYaw = point.x * cosYaw + zAfterPitch * sinYaw
        let zAfterYaw = -point.x * sinYaw + zAfterPitch * cosYaw

        return OctopusPoint3D(
            x: xAfterYaw * cosRoll - yAfterPitch * sinRoll,
            y: xAfterYaw * sinRoll + yAfterPitch * cosRoll,
            z: zAfterYaw
        )
    }

    func projectPoint(_ point: OctopusPoint3D, pose: OctopusPose) -> OctopusPoint3D {
        let rotated = rotatePoint(
            OctopusPoint3D(
                x: point.x * pose.squashX,
                y: point.y * pose.squashY,
                z: point.z
            ),
            pose: pose
        )
        return OctopusPoint3D(
            x: viewCenterX + rotated.x * pose.zoom + pose.offsetX,
            y: viewCenterY + rotated.y * pose.zoom + pose.lift,
            z: rotated.z
        )
    }

    func expressionPreset(named name: String) -> OctopusExpressionPreset {
        expressions[name] ?? expressions["neutral"] ?? OctopusExpressionPreset(
            left: OctopusEyePreset(offX: 0, offY: 0, width: 0.13, oval: nil, points: [(0, -0.155), (0, 0.155)]),
            right: OctopusEyePreset(offX: 0, offY: 0, width: 0.13, oval: nil, points: [(0, -0.155), (0, 0.155)])
        )
    }

    // MARK: - State & Clip Sampling

    func sampleClipNamed(_ name: String, time: Double, fallbackExpression: String = "neutral") -> OctopusMotionSample {
        guard let clip = clips[name] else {
            return sampleState("idle", elapsed: time)
        }
        let dur = max(0.001, clip.duration)
        let localTime = max(0.0, time).truncatingRemainder(dividingBy: dur)
        return Self.sampleClip(clip, time: localTime, fallbackExpression: fallbackExpression, stateId: "clip:\(name)")
    }

    func duration(named name: String) -> Double? {
        clips[name]?.duration
    }

    func sampleState(_ stateId: String, elapsed: Double) -> OctopusMotionSample {
        let state = states[stateId] ?? states["idle"]!
        let elapsed = min(max(0, elapsed), state.settleAfter ?? .infinity)
        let fallback = state.expression
        let sourceClips = state.clips.compactMap { clips[$0] }
        guard !sourceClips.isEmpty else {
            return OctopusMotionSample(
                rotation: (0, 0, 0),
                position: (0, 0),
                squash: (1, 1),
                scale: nil,
                lids: 0,
                expression: fallback,
                stateId: state.id
            )
        }

        let totalDuration = sourceClips.reduce(0.0) { $0 + $1.duration }
        let cycle = totalDuration > 0 ? Int(floor(elapsed / totalDuration)) : 0
        let orderedClips = Self.shuffleClips(sourceClips, stateId: state.id, cycle: cycle)
        let isSettled = state.settleAfter.map { elapsed >= $0 - 1e-9 } ?? false
        let time: Double
        if isSettled {
            time = max(0, totalDuration - 1e-6)
        } else {
            time = totalDuration > 0 ? elapsed.truncatingRemainder(dividingBy: totalDuration) : 0
        }

        var offset = 0.0
        for index in orderedClips.indices {
            let clip = orderedClips[index]
            if time < offset + clip.duration || index == orderedClips.count - 1 {
                var sample = Self.sampleClip(clip, time: time - offset, fallbackExpression: fallback, stateId: state.id)
                if state.pinExpression {
                    sample.expression = fallback
                }
                return sample
            }
            offset += clip.duration
        }

        var fallbackSample = Self.sampleClip(orderedClips[0], time: 0, fallbackExpression: fallback, stateId: state.id)
        if state.pinExpression {
            fallbackSample.expression = fallback
        }
        return fallbackSample
    }

    func bridgeMotion(from: OctopusMotionSample, to: OctopusMotionSample, progress: Double) -> OctopusMotionSample {
        let t = Self.cubicBezierAt(Self.bridgeEase, Self.clamp(progress, 0, 1))
        let fromScale = from.scale ?? 0.6
        let toScale = to.scale ?? 0.6

        func blendAngle(_ start: Double, _ target: Double) -> Double {
            let nearest = target + 360.0 * ((start - target) / 360.0).rounded()
            return start + (nearest - start) * t
        }

        return OctopusMotionSample(
            rotation: (
                blendAngle(from.rotation.x, to.rotation.x),
                blendAngle(from.rotation.y, to.rotation.y),
                blendAngle(from.rotation.z, to.rotation.z)
            ),
            position: (
                Self.lerp(from.position.x, to.position.x, t),
                Self.lerp(from.position.y, to.position.y, t)
            ),
            squash: (
                Self.lerp(from.squash.x, to.squash.x, t),
                Self.lerp(from.squash.y, to.squash.y, t)
            ),
            scale: (from.scale != nil || to.scale != nil) ? Self.lerp(fromScale, toScale, t) : nil,
            lids: Self.lerp(from.lids, to.lids, t),
            expression: to.expression,
            stateId: to.stateId
        )
    }

    func blendExpressionPresets(
        from: OctopusExpressionPreset,
        to: OctopusExpressionPreset,
        progress: Double
    ) -> (preset: OctopusExpressionPreset, dip: Double) {
        let t = Self.cubicBezierAt(Self.faceEase, Self.clamp(progress, 0, 1))
        let hasOval = from.left.oval != nil || from.right.oval != nil || to.left.oval != nil || to.right.oval != nil
        if hasOval {
            let dip = 1.0 - pow(sin(Double.pi * t), 2.0) * 0.96
            return (t < 0.5 ? from : to, dip)
        }

        func blendEye(_ a: OctopusEyePreset, _ b: OctopusEyePreset) -> OctopusEyePreset {
            let maxCount = max(a.points.count, b.points.count)
            let blendedPts: [(x: Double, y: Double)] = (0..<maxCount).map { idx in
                let p1 = a.points[min(idx, a.points.count - 1)]
                let p2 = b.points[min(idx, b.points.count - 1)]
                return (Self.lerp(p1.x, p2.x, t), Self.lerp(p1.y, p2.y, t))
            }
            return OctopusEyePreset(
                offX: Self.lerp(a.offX, b.offX, t),
                offY: Self.lerp(a.offY, b.offY, t),
                width: Self.lerp(a.width, b.width, t),
                oval: nil,
                points: blendedPts
            )
        }

        return (
            OctopusExpressionPreset(
                left: blendEye(from.left, to.left),
                right: blendEye(from.right, to.right)
            ),
            1.0
        )
    }

    // MARK: - Private Compilation & Math Helpers

    private func outlineRadiusAt(x: Double, y: Double) -> Double {
        var angle = atan2(y, x)
        if angle < 0 { angle += Double.pi * 2.0 }
        let position = (angle / (Double.pi * 2.0)) * Double(Self.radialResolution)
        let index = Int(floor(position)) % Self.radialResolution
        let next = (index + 1) % Self.radialResolution
        let blend = position - floor(position)
        return outlineRadii[index] + (outlineRadii[next] - outlineRadii[index]) * blend
    }

    private static func rawOutlineRadius(
        angle: Double,
        points: [(x: Double, y: Double)],
        loftCenter: (x: Double, y: Double)
    ) -> Double {
        let dx = cos(angle)
        let dy = sin(angle)
        var radius = 0.0
        guard !points.isEmpty else { return 1.0 }
        for index in 0..<points.count {
            let start = points[index]
            let end = points[(index + 1) % points.count]
            let sx = start.x - loftCenter.x
            let sy = start.y - loftCenter.y
            let ex = end.x - start.x
            let ey = end.y - start.y
            let denom = dx * ey - dy * ex
            if abs(denom) < 1e-7 { continue }
            let hitRadius = (sx * ey - sy * ex) / denom
            let edgeT = (sx * dy - sy * dx) / denom
            if hitRadius > radius && edgeT >= -1e-6 && edgeT <= 1.0 + 1e-6 {
                radius = hitRadius
            }
        }
        return radius
    }

    private static func convertEyePreset(_ raw: RawEyePreset) -> OctopusEyePreset {
        let ovalPair: (rx: Double, ry: Double)?
        if let oval = raw.oval, oval.count >= 2 {
            ovalPair = (oval[0], oval[1])
        } else {
            ovalPair = nil
        }
        let pts = raw.pts.compactMap { pair -> (x: Double, y: Double)? in
            guard pair.count >= 2 else { return nil }
            return (pair[0], pair[1])
        }
        return OctopusEyePreset(
            offX: raw.off.count > 0 ? raw.off[0] : 0,
            offY: raw.off.count > 1 ? raw.off[1] : 0,
            width: raw.wid,
            oval: ovalPair,
            points: pts
        )
    }

    private static func normalizeEase(_ raw: [Double]?) -> (Double, Double, Double, Double) {
        guard let raw, raw.count == 4 else { return defaultEase }
        return (raw[0], raw[1], raw[2], raw[3])
    }

    private static func normalizeExpression(
        _ raw: String,
        aliases: [String: String],
        validNames: Set<String>
    ) -> String {
        let key = raw.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        let resolved = aliases[key] ?? key
        return validNames.contains(resolved) ? resolved : "neutral"
    }

    private static func compileClip(
        _ clip: RawClip,
        trackAliases: [String: String],
        expressionAliases: [String: String],
        expressionNames: Set<String>
    ) -> CompiledClip {
        var tracks: [String: [CompiledKeyframe]] = [:]
        var expressions: [CompiledExpressionEvent] = []
        var blinkTimes: [Double] = []

        for (sourceKey, keyframes) in clip.tracks {
            let trackName = trackAliases[sourceKey] ?? sourceKey
            if trackName == "expression" {
                for kf in keyframes {
                    if case .string(let value) = kf.v {
                        if value == "blink" {
                            blinkTimes.append(kf.t)
                        } else {
                            expressions.append(
                                CompiledExpressionEvent(
                                    t: kf.t,
                                    name: normalizeExpression(
                                        value,
                                        aliases: expressionAliases,
                                        validNames: expressionNames
                                    )
                                )
                            )
                        }
                    }
                }
                continue
            }

            tracks[trackName] = keyframes.map { kf in
                let values: [Double]
                if case .numbers(let nums) = kf.v {
                    values = nums
                } else {
                    values = []
                }
                return CompiledKeyframe(
                    t: kf.t,
                    v: values,
                    ease: normalizeEase(kf.ease)
                )
            }
        }

        if !blinkTimes.isEmpty {
            var lids = tracks["lids"] ?? []
            for bt in blinkTimes {
                lids.append(CompiledKeyframe(t: bt, v: [0], ease: defaultEase))
                lids.append(CompiledKeyframe(t: bt + blinkSeconds * 0.45, v: [1], ease: defaultEase))
                lids.append(CompiledKeyframe(t: bt + blinkSeconds, v: [0], ease: defaultEase))
            }
            lids.sort { $0.t < $1.t }
            tracks["lids"] = lids
        }

        expressions.sort { $0.t < $1.t }
        return CompiledClip(
            name: clip.name,
            duration: clip.duration,
            tracks: tracks,
            expressions: expressions
        )
    }

    private static func sampleClip(
        _ clip: CompiledClip,
        time: Double,
        fallbackExpression: String,
        stateId: String
    ) -> OctopusMotionSample {
        var expr = fallbackExpression
        for event in clip.expressions {
            if event.t > time + 1e-9 { break }
            expr = event.name
        }
        let rot = sampleTrack(clip.tracks["rotation"], time: time)
        let pos = sampleTrack(clip.tracks["position"], time: time)
        let sq = sampleTrack(clip.tracks["squash"], time: time)
        let zm = sampleTrack(clip.tracks["zoom"], time: time)
        let lids = sampleTrack(clip.tracks["lids"], time: time)?.first ?? 0.0

        return OctopusMotionSample(
            rotation: (
                rot?.indices.contains(0) == true ? rot![0] : 0,
                rot?.indices.contains(1) == true ? rot![1] : 0,
                rot?.indices.contains(2) == true ? rot![2] : 0
            ),
            position: (
                pos?.indices.contains(0) == true ? pos![0] : 0,
                pos?.indices.contains(1) == true ? pos![1] : 0
            ),
            squash: (
                sq?.indices.contains(0) == true ? sq![0] : 1,
                sq?.indices.contains(1) == true ? sq![1] : 1
            ),
            scale: zm?.first,
            lids: clamp(lids, 0, 1),
            expression: expr,
            stateId: stateId
        )
    }

    private static func sampleTrack(_ track: [CompiledKeyframe]?, time: Double) -> [Double]? {
        guard let track, !track.isEmpty else { return nil }
        if time <= track[0].t { return track[0].v }
        if time >= track[track.count - 1].t { return track[track.count - 1].v }

        var index = 0
        while index < track.count - 2 && track[index + 1].t <= time {
            index += 1
        }
        let from = track[index]
        let to = track[index + 1]
        let progress = clamp((time - from.t) / max(to.t - from.t, 1e-9), 0, 1)
        let eased = cubicBezierAt(from.ease, progress)
        return zip(from.v, to.v).map { lerp($0, $1, eased) }
    }

    private static func cubicBezierAt(_ c: (Double, Double, Double, Double), _ time: Double) -> Double {
        if time <= 0 { return 0 }
        if time >= 1 { return 1 }

        func curveX(_ t: Double) -> Double {
            let omt = 1.0 - t
            return 3.0 * omt * omt * t * c.0 + 3.0 * omt * t * t * c.2 + t * t * t
        }
        func curveY(_ t: Double) -> Double {
            let omt = 1.0 - t
            return 3.0 * omt * omt * t * c.1 + 3.0 * omt * t * t * c.3 + t * t * t
        }

        var low = 0.0
        var high = 1.0
        for _ in 0..<18 {
            let mid = (low + high) * 0.5
            if curveX(mid) < time {
                low = mid
            } else {
                high = mid
            }
        }
        return curveY((low + high) * 0.5)
    }

    private static func shuffleClips(_ clips: [CompiledClip], stateId: String, cycle: Int) -> [CompiledClip] {
        guard clips.count > 1 else { return clips }
        var seed: UInt32 = 2166136261
        for scalar in "\(stateId):\(cycle)".unicodeScalars {
            seed ^= UInt32(truncatingIfNeeded: scalar.value)
            seed = seed &* 16777619
        }
        func nextRandom() -> Double {
            seed &+= 0x6D2B79F5
            var value = seed
            value = (value ^ (value >> 15)) &* (value | 1)
            value ^= value &+ ((value ^ (value >> 7)) &* (value | 61))
            let final = value ^ (value >> 14)
            return Double(final) / 4294967296.0
        }
        var result = clips
        for idx in stride(from: result.count - 1, through: 1, by: -1) {
            let swapIdx = Int(floor(nextRandom() * Double(idx + 1)))
            if swapIdx != idx {
                result.swapAt(idx, swapIdx)
            }
        }
        return result
    }

    static func lerp(_ a: Double, _ b: Double, _ t: Double) -> Double {
        a + (b - a) * t
    }

    static func clamp(_ value: Double, _ minVal: Double, _ maxVal: Double) -> Double {
        max(minVal, min(maxVal, value))
    }

    static func easeOutCubic(_ value: Double) -> Double {
        1.0 - pow(1.0 - clamp(value, 0, 1), 3.0)
    }
}

// MARK: - Live Spring Physics Rig

@MainActor
final class OctopusPhysicsRig {
    private let library = OctopusMotionLibrary.shared

    private var pose: OctopusPose = .base
    private var velocity = OctopusPose(
        yaw: 0, pitch: 0, roll: 0,
        offsetX: 0, lift: 0,
        squashX: 0, squashY: 0,
        eyeX: 0, eyeY: 0,
        eyeOpen: 0, zoom: 0
    )

    private var stateId: String = "working"
    private var stateStartTime: TimeInterval = 0
    private var lastTickTime: TimeInterval = 0
    private var lastRotation: (x: Double, y: Double, z: Double)?
    private var lastMotion: OctopusMotionSample?
    private var bridgeFrom: OctopusMotionSample?
    private var bridgeStartTime: TimeInterval = 0

    private var currentExpressionName: String = "neutral"
    private var faceFrom: OctopusExpressionPreset
    private var faceCurrent: OctopusExpressionPreset
    private var faceToName: String = "neutral"
    private var faceStartTime: TimeInterval?

    private var blinkStartTime: TimeInterval = 0
    private var nextAutoBlinkTime: TimeInterval = 0
    private var spinStartTime: TimeInterval = 0
    private var easterEggClipName: String?
    private var easterEggStartTime: TimeInterval = 0
    private var easterEggIndex: Int = 0
    private var lookTarget: (x: Double, y: Double) = (0, 0)
    private var nextSaccadeTime: TimeInterval = 0
    private var resetSaccadeTime: TimeInterval = 0
    private var lastTriggeredActionID: UUID?

    init() {
        let initialPreset = OctopusMotionLibrary.shared.expressionPreset(named: "neutral")
        self.faceFrom = initialPreset
        self.faceCurrent = initialPreset
    }

    func setState(_ newStateId: String, now: TimeInterval) {
        guard newStateId != stateId else { return }
        if let lastMotion {
            bridgeFrom = lastMotion
            bridgeStartTime = now
        }
        stateId = newStateId
        stateStartTime = now
        lastRotation = nil
    }

    func handleActionTrigger(_ trigger: OctopusActionTrigger?, now: TimeInterval) {
        guard let trigger, trigger.id != lastTriggeredActionID else { return }
        lastTriggeredActionID = trigger.id
        performAction(trigger.action, now: now)
    }

    func performAction(_ action: OctopusPokeAction, now: TimeInterval) {
        switch action {
        case .blink:
            blinkStartTime = now
        case .nod:
            velocity.pitch -= 42
            velocity.eyeY += 5
        case .bounce:
            velocity.lift -= 105
            velocity.squashX -= 0.85
            velocity.squashY += 1.4
        case .spin:
            spinStartTime = now
        case .easterEgg:
            let clipNames = OctopusMotionLibrary.easterEggClipNames
            guard !clipNames.isEmpty else { return }
            easterEggClipName = clipNames[easterEggIndex % clipNames.count]
            easterEggIndex = (easterEggIndex + 1) % clipNames.count
            easterEggStartTime = now
        }
    }

    func step(
        stateId requestedState: String,
        gaze: CGPoint?,
        compact: Bool,
        now: TimeInterval
    ) -> (pose: OctopusPose, expression: OctopusExpressionPreset) {
        if lastTickTime == 0 {
            lastTickTime = now
            stateId = requestedState
            stateStartTime = now
            nextAutoBlinkTime = now + 2.8
            nextSaccadeTime = now + 2.1
        }
        setState(requestedState, now: now)

        let dt = OctopusMotionLibrary.clamp(now - lastTickTime, 0.001, 0.05)
        lastTickTime = now

        // Automatic subtle idle/working saccade & blink
        if gaze == nil && (stateId == "idle" || stateId == "working") {
            if now >= nextSaccadeTime {
                let phase = sin(now * 2.17) * cos(now * 1.31)
                let phaseY = cos(now * 1.73) * sin(now * 0.91)
                lookTarget = (phase, phaseY)
                resetSaccadeTime = now + 0.65
                nextSaccadeTime = now + 2.4 + abs(sin(now * 3.7)) * 2.2
            } else if resetSaccadeTime > 0 && now >= resetSaccadeTime {
                lookTarget = (0, 0)
                resetSaccadeTime = 0
            }
        } else {
            lookTarget = (0, 0)
        }

        if now >= nextAutoBlinkTime && blinkStartTime == 0 {
            blinkStartTime = now
            nextAutoBlinkTime = now + 2.7 + abs(cos(now * 2.3)) * 2.8
        }

        // Sample state motion clip & bridge
        var motion = library.sampleState(stateId, elapsed: max(0, now - stateStartTime))
        if let easterEggClipName,
           let duration = library.duration(named: easterEggClipName) {
            let elapsed = max(0, now - easterEggStartTime)
            if elapsed < duration {
                motion = library.sampleClipNamed(
                    easterEggClipName,
                    time: elapsed,
                    fallbackExpression: "neutral"
                )
            } else {
                self.easterEggClipName = nil
            }
        } else {
            easterEggClipName = nil
        }
        if let bridgeStart = bridgeFrom {
            let progress = (now - bridgeStartTime) / OctopusMotionLibrary.bridgeSeconds
            if progress >= 1.0 {
                bridgeFrom = nil
            } else {
                motion = library.bridgeMotion(from: bridgeStart, to: motion, progress: progress)
            }
        }

        let rotation: (x: Double, y: Double, z: Double)
        if let prev = lastRotation {
            rotation = (
                motion.rotation.x + 360.0 * ((prev.x - motion.rotation.x) / 360.0).rounded(),
                motion.rotation.y + 360.0 * ((prev.y - motion.rotation.y) / 360.0).rounded(),
                motion.rotation.z + 360.0 * ((prev.z - motion.rotation.z) / 360.0).rounded()
            )
        } else {
            rotation = motion.rotation
        }
        lastRotation = rotation
        lastMotion = OctopusMotionSample(
            rotation: rotation,
            position: motion.position,
            squash: motion.squash,
            scale: motion.scale,
            lids: motion.lids,
            expression: motion.expression,
            stateId: motion.stateId
        )

        // Blend facial expression
        let targetPreset = library.expressionPreset(named: motion.expression)
        if faceToName != motion.expression {
            faceFrom = faceCurrent
            faceToName = motion.expression
            faceStartTime = now
        }
        var faceDip = 1.0
        if let fStart = faceStartTime {
            let progress = (now - fStart) / OctopusMotionLibrary.faceMorphSeconds
            if progress >= 1.0 {
                faceCurrent = targetPreset
                faceFrom = targetPreset
                faceStartTime = nil
            } else {
                let blend = library.blendExpressionPresets(from: faceFrom, to: targetPreset, progress: progress)
                faceCurrent = blend.preset
                faceDip = blend.dip
            }
        } else {
            faceCurrent = targetPreset
            faceFrom = targetPreset
        }
        currentExpressionName = motion.expression

        // Blink envelope
        var blinkOpen = 1.0
        if blinkStartTime > 0 {
            let elapsedMs = (now - blinkStartTime) * 1000.0
            if elapsedMs < 70 {
                blinkOpen = 1.0 - OctopusMotionLibrary.easeOutCubic(elapsedMs / 70.0) * 0.98
            } else if elapsedMs < 115 {
                blinkOpen = 0.02
            } else if elapsedMs < 235 {
                blinkOpen = 0.02 + OctopusMotionLibrary.easeOutCubic((elapsedMs - 115.0) / 120.0) * 0.98
            } else {
                blinkStartTime = 0
            }
        }

        let gazeScale = compact ? 0.32 : 1.0
        let gazeX = gaze != nil ? OctopusMotionLibrary.clamp(Double(gaze!.x), -1, 1) : lookTarget.x
        let gazeY = gaze != nil ? OctopusMotionLibrary.clamp(Double(gaze!.y), -1, 1) : lookTarget.y

        let breathe = sin(now * 1.35) * 0.4
        let zoom = motion.scale.map { OctopusMotionLibrary.clamp($0 / 0.6, 0.72, 1.28) } ?? 1.0

        let target = OctopusPose(
            yaw: OctopusPose.base.yaw + rotation.y * 0.8 + gazeX * 16.0 * gazeScale,
            pitch: OctopusPose.base.pitch + rotation.x * 0.55 - gazeY * 10.0 * gazeScale,
            roll: rotation.z * 0.55 + gazeX * 0.9 * gazeScale,
            offsetX: motion.position.x * 60.0 + gazeX * 0.8 * gazeScale,
            lift: motion.position.y * 60.0 + breathe * 0.4,
            squashX: motion.squash.x - breathe * 0.0015,
            squashY: motion.squash.y + breathe * 0.003,
            eyeX: gazeX * 0.95 * gazeScale,
            eyeY: gazeY * 0.65 * gazeScale + breathe * 0.04,
            eyeOpen: (1.0 - motion.lids) * blinkOpen * faceDip,
            zoom: zoom
        )

        stepSprings(toward: target, dt: dt)

        var spinAngle = 0.0
        if spinStartTime > 0 {
            let progress = (now - spinStartTime) / 0.76
            if progress >= 1.0 {
                spinStartTime = 0
            } else {
                spinAngle = 360.0 * OctopusMotionLibrary.easeOutCubic(progress)
            }
        }

        var outputPose = pose
        outputPose.yaw += spinAngle
        return (outputPose, faceCurrent)
    }

    static func staticFrame(
        for status: AgentStatus,
        isAllowSide: Bool,
        phase: Double,
        gaze: CGPoint? = nil
    ) -> (pose: OctopusPose, expression: OctopusExpressionPreset) {
        let lib = OctopusMotionLibrary.shared
        let motion: OctopusMotionSample
        if status == .onIt {
            motion = lib.sampleClipNamed("Working_E", time: 1.45 + phase * 0.45, fallbackExpression: "neutral")
        } else if status == .allSet {
            var celebrateSample = lib.sampleClipNamed("Done_B", time: 0.42 + phase * 0.16, fallbackExpression: "happy")
            celebrateSample.expression = "happy"
            motion = celebrateSample
        } else {
            let stateId = OctopusMotionLibrary.stateID(for: status, isAllowSide: isAllowSide)
            let sampleTime = OctopusMotionLibrary.staticSampleTime(for: status, isAllowSide: isAllowSide, phase: phase)
            motion = lib.sampleState(stateId, elapsed: sampleTime)
        }
        let zoom = motion.scale.map { OctopusMotionLibrary.clamp($0 / 0.6, 0.72, 1.28) } ?? 1.0

        let pose = OctopusPose(
            yaw: OctopusPose.base.yaw + motion.rotation.y * 0.8 + Double(gaze?.x ?? 0) * 16,
            pitch: OctopusPose.base.pitch + motion.rotation.x * 0.55 - Double(gaze?.y ?? 0) * 10,
            roll: motion.rotation.z * 0.55,
            offsetX: motion.position.x * 60.0,
            lift: motion.position.y * 60.0,
            squashX: motion.squash.x,
            squashY: motion.squash.y,
            eyeX: Double(gaze?.x ?? 0) * 0.95,
            eyeY: Double(gaze?.y ?? 0) * 0.65,
            eyeOpen: 1.0 - motion.lids,
            zoom: zoom
        )
        return (pose, lib.expressionPreset(named: motion.expression))
    }

    private func stepSprings(toward target: OctopusPose, dt: Double) {
        let subSteps = max(1, Int(ceil(dt * 120.0)))
        let h = dt / Double(subSteps)

        func advance(_ val: inout Double, _ vel: inout Double, _ dst: Double, omega: Double, zeta: Double) {
            for _ in 0..<subSteps {
                let acc = omega * omega * (dst - val) - 2.0 * zeta * omega * vel
                vel += acc * h
                val += vel * h
            }
        }

        advance(&pose.yaw, &velocity.yaw, target.yaw, omega: 9.5, zeta: 0.6)
        advance(&pose.pitch, &velocity.pitch, target.pitch, omega: 10.0, zeta: 0.62)
        advance(&pose.roll, &velocity.roll, target.roll, omega: 11.0, zeta: 0.58)
        advance(&pose.offsetX, &velocity.offsetX, target.offsetX, omega: 13.0, zeta: 0.68)
        advance(&pose.lift, &velocity.lift, target.lift, omega: 10.0, zeta: 0.48)
        advance(&pose.squashX, &velocity.squashX, target.squashX, omega: 12.0, zeta: 0.44)
        advance(&pose.squashY, &velocity.squashY, target.squashY, omega: 12.0, zeta: 0.44)
        advance(&pose.eyeX, &velocity.eyeX, target.eyeX, omega: 16.0, zeta: 0.68)
        advance(&pose.eyeY, &velocity.eyeY, target.eyeY, omega: 16.0, zeta: 0.68)
        advance(&pose.eyeOpen, &velocity.eyeOpen, target.eyeOpen, omega: 30.0, zeta: 1.0)
        advance(&pose.zoom, &velocity.zoom, target.zoom, omega: 12.0, zeta: 0.7)
    }
}
