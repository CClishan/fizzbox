import Foundation
import Testing
@testable import FizzBoxCore

@Suite("AppUpdateCheckerTests")
struct AppUpdateCheckerTests {
    @Test func parsesSemanticVersions() {
        let tagged = SemanticVersion("v0.3.4")
        let plain = SemanticVersion("0.3.4")
        let prerelease = SemanticVersion("0.3.4-beta.1")
        let short = SemanticVersion("1.2")

        #expect(tagged == plain)
        #expect(tagged == prerelease)
        #expect(short?.major == 1)
        #expect(short?.minor == 2)
        #expect(short?.patch == 0)
        #expect(SemanticVersion("nope") == nil)
        #expect(SemanticVersion("0.3.4.5") == nil)
    }

    @Test func ordersSemanticVersions() {
        #expect(SemanticVersion("0.3.3")! < SemanticVersion("0.3.4")!)
        #expect(SemanticVersion("0.3.4")! < SemanticVersion("0.4.0")!)
        #expect(SemanticVersion("1.2")! < SemanticVersion("1.10.0")!)
        #expect(!(SemanticVersion("v0.3.4")! < SemanticVersion("0.3.4")!))
    }

    @Test func detectsAvailableReleaseWithDMG() throws {
        let data = try releaseData(
            tag: "v0.3.4",
            html: "https://github.com/CClishan/fizzbox/releases/tag/v0.3.4",
            assets: [
                ("FizzBox-macOS.zip", "https://example.com/FizzBox-macOS.zip"),
                ("FizzBox-macOS.dmg", "https://example.com/FizzBox-macOS.dmg")
            ]
        )
        let state = AppUpdateChecker.parseRelease(data: data, currentVersion: "0.3.3")

        guard case .available(let currentVersion, let latest) = state else {
            Issue.record("expected available, got \(state)")
            return
        }
        #expect(currentVersion == "0.3.3")
        #expect(latest.version == "0.3.4")
        #expect(latest.tagName == "v0.3.4")
        #expect(latest.releaseURL.absoluteString == "https://github.com/CClishan/fizzbox/releases/tag/v0.3.4")
        #expect(latest.downloadURL?.absoluteString == "https://example.com/FizzBox-macOS.dmg")
    }

    @Test func reportsUpToDateForSameVersion() throws {
        let data = try releaseData(
            tag: "v0.3.4",
            html: "https://github.com/CClishan/fizzbox/releases/tag/v0.3.4",
            assets: []
        )
        let state = AppUpdateChecker.parseRelease(data: data, currentVersion: "0.3.4")
        #expect(state == .upToDate(currentVersion: "0.3.4"))
    }

    @Test func reportsFailureForInvalidPayload() {
        let state = AppUpdateChecker.parseRelease(data: Data("not json".utf8), currentVersion: "0.3.3")
        #expect(state == .failed(currentVersion: "0.3.3"))
    }

    private func releaseData(
        tag: String,
        html: String,
        assets: [(String, String)]
    ) throws -> Data {
        let payload: [String: Any] = [
            "tag_name": tag,
            "html_url": html,
            "assets": assets.map { ["name": $0.0, "browser_download_url": $0.1] }
        ]
        return try JSONSerialization.data(withJSONObject: payload)
    }
}
