import CoreGraphics
import FizzBoxCore
import Foundation

struct OctopusPoint3D: Sendable {
    var x: Double
    var y: Double
    var z: Double
}

struct OctopusPose: Sendable, Equatable {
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

struct OctopusTransform3x3: Sendable {
    let m11: Double
    let m12: Double
    let m13: Double
    let m21: Double
    let m22: Double
    let m23: Double
    let m31: Double
    let m32: Double
    let m33: Double

    init(
        pose: OctopusPose,
        squashX: Double = 1,
        squashY: Double = 1,
        depthUnit: Double = 1
    ) {
        let yaw = pose.yaw * (Double.pi / 180.0)
        let pitch = pose.pitch * (Double.pi / 180.0)
        let roll = pose.roll * (Double.pi / 180.0)

        let cosYaw = cos(yaw)
        let sinYaw = sin(yaw)
        let cosPitch = cos(pitch)
        let sinPitch = sin(pitch)
        let cosRoll = cos(roll)
        let sinRoll = sin(roll)

        m11 = cosRoll * cosYaw * squashX
        m12 = (cosRoll * sinYaw * sinPitch - sinRoll * cosPitch) * squashY
        m13 = (cosRoll * sinYaw * cosPitch + sinRoll * sinPitch) * depthUnit
        m21 = sinRoll * cosYaw * squashX
        m22 = (sinRoll * sinYaw * sinPitch + cosRoll * cosPitch) * squashY
        m23 = (sinRoll * sinYaw * cosPitch - cosRoll * sinPitch) * depthUnit
        m31 = -sinYaw * squashX
        m32 = cosYaw * sinPitch * squashY
        m33 = cosYaw * cosPitch * depthUnit
    }

    func apply(_ point: OctopusPoint3D) -> OctopusPoint3D {
        OctopusPoint3D(
            x: m11 * point.x + m12 * point.y + m13 * point.z,
            y: m21 * point.x + m22 * point.y + m23 * point.z,
            z: m31 * point.x + m32 * point.y + m33 * point.z
        )
    }

    func apply(x: Double, y: Double, z: Double) -> OctopusPoint3D {
        OctopusPoint3D(
            x: m11 * x + m12 * y + m13 * z,
            y: m21 * x + m22 * y + m23 * z,
            z: m31 * x + m32 * y + m33 * z
        )
    }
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

struct OctopusLODMesh: Sendable {
    let points: [OctopusPoint3D]
    let ringCount: Int
    let pointsPerRing: Int
    let equatorRingIndex: Int
}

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

private struct OctopusEase: Sendable {
    let x1: Double
    let y1: Double
    let x2: Double
    let y2: Double

    init(_ values: (Double, Double, Double, Double)) {
        x1 = values.0
        y1 = values.1
        x2 = values.2
        y2 = values.3
    }
}

private struct OctopusTrack1D: Sendable {
    let times: [Double]
    let values: [Double]
    let eases: [OctopusEase]

    func sample(_ time: Double) -> Double? {
        guard let index = OctopusTrackSearch.index(times: times, time: time) else { return nil }
        if index >= times.count - 1 { return values[times.count - 1] }
        let progress = OctopusTrackSearch.progress(
            from: times[index],
            to: times[index + 1],
            time: time,
            ease: eases[index]
        )
        return OctopusMotionLibrary.lerp(values[index], values[index + 1], progress)
    }
}

private struct OctopusTrack2D: Sendable {
    let times: [Double]
    let valuesX: [Double]
    let valuesY: [Double]
    let eases: [OctopusEase]

    func sample(_ time: Double) -> (x: Double, y: Double)? {
        guard let index = OctopusTrackSearch.index(times: times, time: time) else { return nil }
        if index >= times.count - 1 {
            let last = times.count - 1
            return (valuesX[last], valuesY[last])
        }
        let progress = OctopusTrackSearch.progress(
            from: times[index],
            to: times[index + 1],
            time: time,
            ease: eases[index]
        )
        return (
            OctopusMotionLibrary.lerp(valuesX[index], valuesX[index + 1], progress),
            OctopusMotionLibrary.lerp(valuesY[index], valuesY[index + 1], progress)
        )
    }
}

private struct OctopusTrack3D: Sendable {
    let times: [Double]
    let valuesX: [Double]
    let valuesY: [Double]
    let valuesZ: [Double]
    let eases: [OctopusEase]

    func sample(_ time: Double) -> (x: Double, y: Double, z: Double)? {
        guard let index = OctopusTrackSearch.index(times: times, time: time) else { return nil }
        if index >= times.count - 1 {
            let last = times.count - 1
            return (valuesX[last], valuesY[last], valuesZ[last])
        }
        let progress = OctopusTrackSearch.progress(
            from: times[index],
            to: times[index + 1],
            time: time,
            ease: eases[index]
        )
        return (
            OctopusMotionLibrary.lerp(valuesX[index], valuesX[index + 1], progress),
            OctopusMotionLibrary.lerp(valuesY[index], valuesY[index + 1], progress),
            OctopusMotionLibrary.lerp(valuesZ[index], valuesZ[index + 1], progress)
        )
    }
}

private enum OctopusTrackSearch {
    static func index(times: [Double], time: Double) -> Int? {
        guard !times.isEmpty else { return nil }
        if time <= times[0] { return 0 }
        if time >= times[times.count - 1] { return times.count - 1 }
        var low = 0
        var high = times.count - 1
        while low < high {
            let mid = (low + high + 1) / 2
            if times[mid] <= time {
                low = mid
            } else {
                high = mid - 1
            }
        }
        return low
    }

    static func progress(
        from start: Double,
        to end: Double,
        time: Double,
        ease: OctopusEase
    ) -> Double {
        let linear = OctopusMotionLibrary.clamp((time - start) / max(end - start, 1e-9), 0, 1)
        return OctopusMotionLibrary.cubicBezier(
            x1: ease.x1,
            y1: ease.y1,
            x2: ease.x2,
            y2: ease.y2,
            time: linear
        )
    }
}

private struct CompiledExpressionEvent: Sendable {
    let t: Double
    let name: String
}

private struct CompiledClip: Sendable {
    let name: String
    let duration: Double
    let rotation: OctopusTrack3D?
    let position: OctopusTrack2D?
    let squash: OctopusTrack2D?
    let zoom: OctopusTrack1D?
    let lids: OctopusTrack1D?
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
    let fullLOD: OctopusLODMesh
    let mediumLOD: OctopusLODMesh
    let compactLOD: OctopusLODMesh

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
            let scale = (index == 0 || index == OctopusMotionData.ringSteps)
                ? 0.0
                : pow(max(0.0, cos(angle)), OctopusMotionData.loftPower)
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
        let equator = OctopusMotionData.ringSteps / 2
        self.equatorIndex = equator

        self.outlineRadii = (0..<Self.radialResolution).map { index in
            let angle = (Double(index) / Double(Self.radialResolution)) * Double.pi * 2.0
            return Self.rawOutlineRadius(angle: angle, points: parsedPoints, loftCenter: center)
        }

        self.fullLOD = Self.makeLOD(
            rings: builtRings,
            equatorIndex: equator,
            ringStride: 1,
            pointStride: 1
        )
        self.mediumLOD = Self.makeLOD(
            rings: builtRings,
            equatorIndex: equator,
            ringStride: 1,
            pointStride: 2
        )
        self.compactLOD = Self.makeLOD(
            rings: builtRings,
            equatorIndex: equator,
            ringStride: 2,
            pointStride: 2
        )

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

    func mesh(for size: CGFloat) -> OctopusLODMesh {
        if size < 38 { return compactLOD }
        if size < 96 { return mediumLOD }
        return fullLOD
    }

    func settleDelay(for stateId: String) -> Double? {
        states[stateId]?.settleAfter
    }

    func frontSurfaceZ(x: Double, y: Double) -> Double {
        let distance = hypot(x, y)
        if distance < 0.001 { return 1.0 }
        let boundary = outlineRadiusAt(x: x, y: y)
        let ringScale = Self.clamp(distance / max(boundary, 0.001), 0.0, 1.0)
        let cosine = pow(ringScale, 1.0 / loftPower)
        return sqrt(max(0.0, 1.0 - cosine * cosine))
    }

    func frontSurfaceNormal(
        x: Double,
        y: Double,
        squashX: Double = 1.0,
        squashY: Double = 1.0
    ) -> OctopusPoint3D {
        let eps = 0.5
        let dzdx = (frontSurfaceZ(x: x + eps, y: y) - frontSurfaceZ(x: x - eps, y: y))
            * depthUnit / (2.0 * eps)
        let dzdy = (frontSurfaceZ(x: x, y: y + eps) - frontSurfaceZ(x: x, y: y - eps))
            * depthUnit / (2.0 * eps)
        let sx = max(0.25, squashX)
        let sy = max(0.25, squashY)
        let nx = -dzdx / sx
        let ny = -dzdy / sy
        let nz = 1.0
        let length = max(1e-9, sqrt(nx * nx + ny * ny + nz * nz))
        return OctopusPoint3D(x: nx / length, y: ny / length, z: nz / length)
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
        guard let state = states[stateId] ?? states["idle"] else {
            return OctopusMotionSample(
                rotation: (0, 0, 0),
                position: (0, 0),
                squash: (1, 1),
                scale: nil,
                lids: 0,
                expression: "neutral",
                stateId: stateId
            )
        }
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
        let t = Self.cubicBezier(
            x1: Self.bridgeEase.0,
            y1: Self.bridgeEase.1,
            x2: Self.bridgeEase.2,
            y2: Self.bridgeEase.3,
            time: Self.clamp(progress, 0, 1)
        )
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
        let t = Self.cubicBezier(
            x1: Self.faceEase.0,
            y1: Self.faceEase.1,
            x2: Self.faceEase.2,
            y2: Self.faceEase.3,
            time: Self.clamp(progress, 0, 1)
        )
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
            let next = (index + 1) % points.count
            let x1 = points[index].x - loftCenter.x
            let y1 = points[index].y - loftCenter.y
            let x2 = points[next].x - loftCenter.x
            let y2 = points[next].y - loftCenter.y
            let denominator = dx * (y2 - y1) - dy * (x2 - x1)
            if abs(denominator) < 1e-9 { continue }
            let t = (dy * x1 - dx * y1) / denominator
            let s = (x1 * (y2 - y1) - y1 * (x2 - x1)) / denominator
            if t >= 0, t <= 1, s > 0 {
                radius = max(radius, s)
            }
        }
        return radius > 0 ? radius : 1.0
    }

    private static func makeLOD(
        rings: [[OctopusPoint3D]],
        equatorIndex: Int,
        ringStride: Int,
        pointStride: Int
    ) -> OctopusLODMesh {
        var ringIndices = Array(stride(from: 0, to: rings.count, by: ringStride))
        if let last = ringIndices.last, last != rings.count - 1 {
            ringIndices.append(rings.count - 1)
        }
        let pointsPerRing = max(1, (rings[0].count + pointStride - 1) / pointStride)
        var points: [OctopusPoint3D] = []
        points.reserveCapacity(ringIndices.count * pointsPerRing)
        var equatorIndexInMesh = -1
        for (meshIndex, ringIndex) in ringIndices.enumerated() {
            if ringIndex == equatorIndex {
                equatorIndexInMesh = meshIndex
            }
            let ring = rings[ringIndex]
            for pointIndex in stride(from: 0, to: ring.count, by: pointStride) {
                points.append(ring[pointIndex])
            }
        }
        if equatorIndexInMesh < 0 {
            var bestDistance = Int.max
            for (meshIndex, ringIndex) in ringIndices.enumerated() {
                let distance = abs(ringIndex - equatorIndex)
                if distance < bestDistance {
                    bestDistance = distance
                    equatorIndexInMesh = meshIndex
                }
            }
        }
        return OctopusLODMesh(
            points: points,
            ringCount: ringIndices.count,
            pointsPerRing: pointsPerRing,
            equatorRingIndex: max(0, equatorIndexInMesh)
        )
    }

    private static func convertEyePreset(_ raw: RawEyePreset) -> OctopusEyePreset {
        var ovalPair: (rx: Double, ry: Double)?
        if let oval = raw.oval, oval.count >= 2 {
            ovalPair = (rx: oval[0], ry: oval[1])
        }
        let pts: [(x: Double, y: Double)] = raw.pts.compactMap { point in
            guard point.count >= 2 else { return nil }
            return (x: point[0], y: point[1])
        }
        return OctopusEyePreset(
            offX: raw.off.count > 0 ? raw.off[0] : 0,
            offY: raw.off.count > 1 ? raw.off[1] : 0,
            width: raw.wid,
            oval: ovalPair,
            points: pts
        )
    }

    private static func normalizeEase(_ raw: [Double]?) -> OctopusEase {
        guard let raw, raw.count == 4 else { return OctopusEase(defaultEase) }
        return OctopusEase((raw[0], raw[1], raw[2], raw[3]))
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
        var rotationTimes: [Double] = []
        var rotationX: [Double] = []
        var rotationY: [Double] = []
        var rotationZ: [Double] = []
        var rotationEases: [OctopusEase] = []

        var positionTimes: [Double] = []
        var positionX: [Double] = []
        var positionY: [Double] = []
        var positionEases: [OctopusEase] = []

        var squashTimes: [Double] = []
        var squashX: [Double] = []
        var squashY: [Double] = []
        var squashEases: [OctopusEase] = []

        var zoomTimes: [Double] = []
        var zoomValues: [Double] = []
        var zoomEases: [OctopusEase] = []

        var lidTimes: [Double] = []
        var lidValues: [Double] = []
        var lidEases: [OctopusEase] = []

        var expressions: [CompiledExpressionEvent] = []
        var blinkTimes: [Double] = []

        func numbers(_ keyframe: RawKeyframe) -> [Double] {
            if case .numbers(let values) = keyframe.v { return values }
            return []
        }

        for (sourceKey, keyframes) in clip.tracks {
            let trackName = trackAliases[sourceKey] ?? sourceKey
            if trackName == "expression" {
                for keyframe in keyframes {
                    if case .string(let value) = keyframe.v {
                        if value == "blink" {
                            blinkTimes.append(keyframe.t)
                        } else {
                            expressions.append(
                                CompiledExpressionEvent(
                                    t: keyframe.t,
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

            switch trackName {
            case "rotation":
                for keyframe in keyframes {
                    let values = numbers(keyframe)
                    rotationTimes.append(keyframe.t)
                    rotationX.append(values.count > 0 ? values[0] : 0)
                    rotationY.append(values.count > 1 ? values[1] : 0)
                    rotationZ.append(values.count > 2 ? values[2] : 0)
                    rotationEases.append(normalizeEase(keyframe.ease))
                }
            case "position":
                for keyframe in keyframes {
                    let values = numbers(keyframe)
                    positionTimes.append(keyframe.t)
                    positionX.append(values.count > 0 ? values[0] : 0)
                    positionY.append(values.count > 1 ? values[1] : 0)
                    positionEases.append(normalizeEase(keyframe.ease))
                }
            case "squash":
                for keyframe in keyframes {
                    let values = numbers(keyframe)
                    squashTimes.append(keyframe.t)
                    squashX.append(values.count > 0 ? values[0] : 1)
                    squashY.append(values.count > 1 ? values[1] : 1)
                    squashEases.append(normalizeEase(keyframe.ease))
                }
            case "zoom":
                for keyframe in keyframes {
                    let values = numbers(keyframe)
                    zoomTimes.append(keyframe.t)
                    zoomValues.append(values.first ?? 0)
                    zoomEases.append(normalizeEase(keyframe.ease))
                }
            case "lids":
                for keyframe in keyframes {
                    let values = numbers(keyframe)
                    lidTimes.append(keyframe.t)
                    lidValues.append(values.first ?? 0)
                    lidEases.append(normalizeEase(keyframe.ease))
                }
            default:
                continue
            }
        }

        if !blinkTimes.isEmpty {
            for blinkTime in blinkTimes {
                lidTimes.append(blinkTime)
                lidValues.append(0)
                lidEases.append(OctopusEase(defaultEase))
                lidTimes.append(blinkTime + blinkSeconds * 0.45)
                lidValues.append(1)
                lidEases.append(OctopusEase(defaultEase))
                lidTimes.append(blinkTime + blinkSeconds)
                lidValues.append(0)
                lidEases.append(OctopusEase(defaultEase))
            }
            let order = lidTimes.indices.sorted { lidTimes[$0] < lidTimes[$1] }
            lidTimes = order.map { lidTimes[$0] }
            lidValues = order.map { lidValues[$0] }
            lidEases = order.map { lidEases[$0] }
        }

        expressions.sort { $0.t < $1.t }
        return CompiledClip(
            name: clip.name,
            duration: clip.duration,
            rotation: rotationTimes.isEmpty ? nil : OctopusTrack3D(
                times: rotationTimes,
                valuesX: rotationX,
                valuesY: rotationY,
                valuesZ: rotationZ,
                eases: rotationEases
            ),
            position: positionTimes.isEmpty ? nil : OctopusTrack2D(
                times: positionTimes,
                valuesX: positionX,
                valuesY: positionY,
                eases: positionEases
            ),
            squash: squashTimes.isEmpty ? nil : OctopusTrack2D(
                times: squashTimes,
                valuesX: squashX,
                valuesY: squashY,
                eases: squashEases
            ),
            zoom: zoomTimes.isEmpty ? nil : OctopusTrack1D(
                times: zoomTimes,
                values: zoomValues,
                eases: zoomEases
            ),
            lids: lidTimes.isEmpty ? nil : OctopusTrack1D(
                times: lidTimes,
                values: lidValues,
                eases: lidEases
            ),
            expressions: expressions
        )
    }

    private static func sampleClip(
        _ clip: CompiledClip,
        time: Double,
        fallbackExpression: String,
        stateId: String
    ) -> OctopusMotionSample {
        var expression = fallbackExpression
        for event in clip.expressions {
            if event.t > time + 1e-9 { break }
            expression = event.name
        }
        let rotation = clip.rotation?.sample(time) ?? (0, 0, 0)
        let position = clip.position?.sample(time) ?? (0, 0)
        let squash = clip.squash?.sample(time) ?? (1, 1)
        let zoom = clip.zoom?.sample(time)
        let lids = clip.lids?.sample(time) ?? 0

        return OctopusMotionSample(
            rotation: rotation,
            position: position,
            squash: squash,
            scale: zoom,
            lids: clamp(lids, 0, 1),
            expression: expression,
            stateId: stateId
        )
    }

    static func cubicBezier(
        x1: Double,
        y1: Double,
        x2: Double,
        y2: Double,
        time: Double
    ) -> Double {
        if time <= 0 { return 0 }
        if time >= 1 { return 1 }

        func curveX(_ t: Double) -> Double {
            let omt = 1.0 - t
            return 3.0 * omt * omt * t * x1 + 3.0 * omt * t * t * x2 + t * t * t
        }

        func curveY(_ t: Double) -> Double {
            let omt = 1.0 - t
            return 3.0 * omt * omt * t * y1 + 3.0 * omt * t * t * y2 + t * t * t
        }

        func derivativeX(_ t: Double) -> Double {
            let omt = 1.0 - t
            return 3.0 * omt * omt * x1 + 6.0 * omt * t * (x2 - x1) + 3.0 * t * t * (1.0 - x2)
        }

        func bisect() -> Double {
            var low = 0.0
            var high = 1.0
            for _ in 0..<12 {
                let mid = (low + high) * 0.5
                if curveX(mid) < time {
                    low = mid
                } else {
                    high = mid
                }
            }
            return (low + high) * 0.5
        }

        var t = time
        for _ in 0..<4 {
            let error = curveX(t) - time
            if abs(error) < 1e-7 { break }
            let derivative = derivativeX(t)
            if abs(derivative) < 1e-6 {
                t = bisect()
                break
            }
            let next = t - error / derivative
            if next < 0 || next > 1 {
                t = bisect()
                break
            }
            t = next
        }
        return curveY(t)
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

@MainActor
public final class HoverGazeController {
    public var gaze: CGPoint?

    public init() {}
}

@MainActor
final class OctopusProjectionBuffer {
    private var rotatedX: [Double] = []
    private var rotatedY: [Double] = []
    private var canvasX: [Double] = []
    private var canvasY: [Double] = []

    private var cachedPath: CGPath?
    private var cachedPose: OctopusPose?
    private var cachedSize: CGSize = .zero
    private var cachedRingCount = 0
    private var cachedPointsPerRing = 0
    private var cachedFace: UInt64 = 0
    private var cachedEquator = 0

    func surfacePath(
        library: OctopusMotionLibrary,
        mesh: OctopusLODMesh,
        pose: OctopusPose,
        expression: OctopusExpressionPreset,
        canvasSize: CGSize,
        reuseIgnoringPose: Bool = false
    ) -> CGPath {
        let face = Self.faceSignature(expression)
        if let cachedPath,
           cachedSize == canvasSize,
           cachedRingCount == mesh.ringCount,
           cachedPointsPerRing == mesh.pointsPerRing,
           cachedEquator == mesh.equatorRingIndex,
           cachedFace == face,
           reuseIgnoringPose || cachedPose == pose {
            return cachedPath
        }

        let count = mesh.points.count
        if rotatedX.count != count {
            rotatedX = Array(repeating: 0, count: count)
            rotatedY = Array(repeating: 0, count: count)
            canvasX = Array(repeating: 0, count: count)
            canvasY = Array(repeating: 0, count: count)
        }

        let vbMinX = -5.0
        let vbMinY = -8.0
        let vbWidth = library.viewWidth + 10.0
        let vbHeight = library.viewHeight + 18.0
        let uniformScale = min(canvasSize.width / vbWidth, canvasSize.height / vbHeight)
        let originOffsetX = (canvasSize.width - vbWidth * uniformScale) * 0.5 - vbMinX * uniformScale
        let originOffsetY = (canvasSize.height - vbHeight * uniformScale) * 0.5 - vbMinY * uniformScale
        let transform = OctopusTransform3x3(
            pose: pose,
            squashX: pose.squashX,
            squashY: pose.squashY,
            depthUnit: library.depthUnit
        )

        for index in 0..<count {
            let rotated = transform.apply(mesh.points[index])
            rotatedX[index] = rotated.x
            rotatedY[index] = rotated.y
            canvasX[index] = originOffsetX
                + (library.viewCenterX + rotated.x * pose.zoom + pose.offsetX) * uniformScale
            canvasY[index] = originOffsetY
                + (library.viewCenterY + rotated.y * pose.zoom + pose.lift) * uniformScale
        }

        let path = CGMutablePath()
        let pointsPerRing = mesh.pointsPerRing
        let equatorBase = mesh.equatorRingIndex * pointsPerRing
        if mesh.ringCount > 0, pointsPerRing > 0 {
            var equatorArea = 0.0
            for offset in 0..<pointsPerRing {
                let next = (offset + 1) % pointsPerRing
                let currIndex = equatorBase + offset
                let nextIndex = equatorBase + next
                equatorArea += rotatedX[currIndex] * rotatedY[nextIndex]
                    - rotatedX[nextIndex] * rotatedY[currIndex]
            }
            if equatorArea < -1e-6 {
                path.move(to: CGPoint(x: canvasX[equatorBase], y: canvasY[equatorBase]))
                for offset in 1..<pointsPerRing {
                    path.addLine(
                        to: CGPoint(x: canvasX[equatorBase + offset], y: canvasY[equatorBase + offset])
                    )
                }
                path.closeSubpath()
            } else if equatorArea > 1e-6 {
                let lastOffset = pointsPerRing - 1
                path.move(
                    to: CGPoint(x: canvasX[equatorBase + lastOffset], y: canvasY[equatorBase + lastOffset])
                )
                for offset in stride(from: lastOffset - 1, through: 0, by: -1) {
                    path.addLine(
                        to: CGPoint(x: canvasX[equatorBase + offset], y: canvasY[equatorBase + offset])
                    )
                }
                path.closeSubpath()
            }
        }

        let areaEpsilon = 1e-9
        for ringIndex in 0..<max(0, mesh.ringCount - 1) {
            let backBase = ringIndex * pointsPerRing
            let frontBase = (ringIndex + 1) * pointsPerRing
            for offset in 0..<pointsPerRing {
                let next = (offset + 1) % pointsPerRing
                let backIndex = backBase + offset
                let backNext = backBase + next
                let frontIndex = frontBase + offset
                let frontNext = frontBase + next
                let area1 = (rotatedX[backNext] - rotatedX[backIndex])
                    * (rotatedY[frontNext] - rotatedY[backIndex])
                    - (rotatedY[backNext] - rotatedY[backIndex])
                    * (rotatedX[frontNext] - rotatedX[backIndex])
                let area2 = (rotatedX[frontNext] - rotatedX[backIndex])
                    * (rotatedY[frontIndex] - rotatedY[backIndex])
                    - (rotatedY[frontNext] - rotatedY[backIndex])
                    * (rotatedX[frontIndex] - rotatedX[backIndex])
                if area1 < -areaEpsilon, area2 < -areaEpsilon {
                    path.move(to: CGPoint(x: canvasX[backIndex], y: canvasY[backIndex]))
                    path.addLine(to: CGPoint(x: canvasX[backNext], y: canvasY[backNext]))
                    path.addLine(to: CGPoint(x: canvasX[frontNext], y: canvasY[frontNext]))
                    path.addLine(to: CGPoint(x: canvasX[frontIndex], y: canvasY[frontIndex]))
                    path.closeSubpath()
                } else if area1 < -areaEpsilon {
                    path.move(to: CGPoint(x: canvasX[backIndex], y: canvasY[backIndex]))
                    path.addLine(to: CGPoint(x: canvasX[backNext], y: canvasY[backNext]))
                    path.addLine(to: CGPoint(x: canvasX[frontNext], y: canvasY[frontNext]))
                    path.closeSubpath()
                } else if area2 < -areaEpsilon {
                    path.move(to: CGPoint(x: canvasX[backIndex], y: canvasY[backIndex]))
                    path.addLine(to: CGPoint(x: canvasX[frontNext], y: canvasY[frontNext]))
                    path.addLine(to: CGPoint(x: canvasX[frontIndex], y: canvasY[frontIndex]))
                    path.closeSubpath()
                }
            }
        }

        let result: CGPath = path
        cachedPath = result
        cachedPose = pose
        cachedSize = canvasSize
        cachedRingCount = mesh.ringCount
        cachedPointsPerRing = mesh.pointsPerRing
        cachedEquator = mesh.equatorRingIndex
        cachedFace = face
        return result
    }

    private static func faceSignature(_ expression: OctopusExpressionPreset) -> UInt64 {
        var hash: UInt64 = 1469598103934665603
        func mix(_ value: Double) {
            hash ^= value.bitPattern
            hash = hash &* 1099511628211
        }
        func mixEye(_ eye: OctopusEyePreset) {
            mix(eye.offX)
            mix(eye.offY)
            mix(eye.width)
            if let oval = eye.oval {
                mix(oval.rx)
                mix(oval.ry)
                mix(1)
            } else {
                mix(0)
            }
            for point in eye.points {
                mix(point.x)
                mix(point.y)
            }
        }
        mixEye(expression.left)
        mixEye(expression.right)
        return hash
    }
}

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

    private var lastEffectiveGaze: CGPoint?
    private var gazeChangedThisFrame = false
    private var lastOutputPose: OctopusPose?
    private var poseDelta: Double = .infinity
    private var lastStepTime: TimeInterval = 0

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

    func isSettled(at now: TimeInterval, gaze: CGPoint?) -> Bool {
        guard !gazeChangedThisFrame else { return false }
        guard bridgeFrom == nil,
              spinStartTime == 0,
              blinkStartTime == 0,
              easterEggClipName == nil,
              faceStartTime == nil else {
            return false
        }
        guard let settleDelay = library.settleDelay(for: stateId) else { return false }
        guard now - stateStartTime >= settleDelay - 1e-9 else { return false }
        guard poseDelta < 0.08 else { return false }
        let velocityMagnitude = abs(velocity.yaw)
            + abs(velocity.pitch)
            + abs(velocity.roll)
            + abs(velocity.offsetX)
            + abs(velocity.lift)
            + abs(velocity.squashX)
            + abs(velocity.squashY)
            + abs(velocity.eyeX)
            + abs(velocity.eyeY)
            + abs(velocity.zoom)
        return velocityMagnitude < 1.2
    }

    func step(
        stateId requestedState: String,
        gaze: CGPoint?,
        compact: Bool,
        now: TimeInterval
    ) -> (pose: OctopusPose, expression: OctopusExpressionPreset) {
        let now = max(0, now)
        gazeChangedThisFrame = gaze != lastEffectiveGaze
        lastEffectiveGaze = gaze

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
        lastStepTime = now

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

        var blinkOpen = 1.0
        if blinkStartTime > 0 {
            let elapsedMs = (now - blinkStartTime) * 1000.0
            if elapsedMs < 0 {
                blinkStartTime = 0
            } else if elapsedMs < 70 {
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
        let gazeX = gaze.map { OctopusMotionLibrary.clamp(Double($0.x), -1, 1) } ?? lookTarget.x
        let gazeY = gaze.map { OctopusMotionLibrary.clamp(Double($0.y), -1, 1) } ?? lookTarget.y

        let breathe = sin(now * 1.35) * 0.4
        let zoom = motion.scale.map { OctopusMotionLibrary.clamp($0 / 0.6, 0.72, 1.28) } ?? 1.0

        let target = OctopusPose(
            yaw: OctopusPose.base.yaw + rotation.y + gazeX * 16.0 * gazeScale,
            pitch: OctopusPose.base.pitch + rotation.x - gazeY * 10.0 * gazeScale,
            roll: rotation.z + gazeX * 0.9 * gazeScale,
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
        if let previous = lastOutputPose {
            poseDelta = abs(outputPose.yaw - previous.yaw)
                + abs(outputPose.pitch - previous.pitch)
                + abs(outputPose.roll - previous.roll)
                + abs(outputPose.offsetX - previous.offsetX)
                + abs(outputPose.lift - previous.lift)
                + abs(outputPose.squashX - previous.squashX) * 10
                + abs(outputPose.squashY - previous.squashY) * 10
                + abs(outputPose.eyeX - previous.eyeX)
                + abs(outputPose.eyeY - previous.eyeY)
                + abs(outputPose.eyeOpen - previous.eyeOpen) * 10
                + abs(outputPose.zoom - previous.zoom) * 10
        }
        lastOutputPose = outputPose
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
            yaw: OctopusPose.base.yaw + motion.rotation.y + Double(gaze?.x ?? 0) * 16,
            pitch: OctopusPose.base.pitch + motion.rotation.x - Double(gaze?.y ?? 0) * 10,
            roll: motion.rotation.z,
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
