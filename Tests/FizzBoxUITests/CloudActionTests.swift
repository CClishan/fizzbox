import FizzBoxCore
import Testing
@testable import FizzBoxUI

@Suite("Cloud actions")
struct CloudActionTests {
    @Test func everyActionEndsNeutral() {
        for action in OctopusPokeAction.allCases {
            let pose = CloudActionPose.pose(action: action, progress: 1, size: 64)
            #expect(abs(pose.offsetX) < 0.001)
            #expect(abs(pose.offsetY) < 0.001)
            #expect(abs(pose.rotation.truncatingRemainder(dividingBy: 360)) < 0.001)
            #expect(abs(pose.scale - 1) < 0.001)
            #expect(abs(pose.eyeScaleY - 1) < 0.001)
        }
    }

    @Test func blinkClosesEyesAtMidpoint() {
        let pose = CloudActionPose.pose(action: .blink, progress: 0.5, size: 64)
        #expect(pose.eyeScaleY < 0.2)
    }

    @Test func easterEggSpinsThenLandsUpright() {
        let mid = CloudActionPose.pose(action: .easterEgg, progress: 0.4, size: 64)
        let end = CloudActionPose.pose(action: .easterEgg, progress: 1, size: 64)
        #expect(abs(mid.rotation) > 90)
        #expect(abs(end.rotation.truncatingRemainder(dividingBy: 360)) < 0.001)
    }
}
