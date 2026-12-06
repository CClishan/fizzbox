import Testing
@testable import FizzBoxCore

@Test func placeholderCoreModelBuilds() {
    let snapshot = FizzBoxSnapshot()
    #expect(snapshot.isIdle)
}
