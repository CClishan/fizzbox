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
