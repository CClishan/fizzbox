import Testing
@testable import FizzBoxUI

@Suite("Session switch controls")
struct SessionSwitchControlsTests {
    @Test func showsControlsOnlyForMultipleSessions() {
        #expect(!FizzBoxCubeView.showsSessionSwitchControls(sessionCount: 0))
        #expect(!FizzBoxCubeView.showsSessionSwitchControls(sessionCount: 1))
        #expect(FizzBoxCubeView.showsSessionSwitchControls(sessionCount: 2))
        #expect(FizzBoxCubeView.showsSessionSwitchControls(sessionCount: 5))
    }
}
