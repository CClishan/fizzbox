import AppKit
import Foundation
import Testing
@testable import FizzBoxCore
@testable import FizzBoxUI

@Suite("App font registry")
struct AppFontRegistryTests {
    @Test func registersBundledAlloFont() {
        #expect(AppFontRegistry.registerIfNeeded())
        let url = AppFontRegistry.fontURL
        #expect(url?.lastPathComponent == "AlloVariable.ttf")
        if let url {
            #expect(FileManager.default.fileExists(atPath: url.path))
        }
    }

    @Test func alloResolvesVariableWeights() {
        let regular = AppFontRegistry.nsFont(size: 15, weight: .regular, style: .allo)
        let bold = AppFontRegistry.nsFont(size: 15, weight: .bold, style: .allo)
        #expect(regular.fontName.contains("AlloVariable"))
        #expect(bold.fontName.contains("AlloVariable"))
        let regularWeight = AppFontRegistry.variation(for: regular, tag: AppFontRegistry.weightTag) ?? 400
        #expect(regularWeight == 400)
        #expect(AppFontRegistry.variation(for: bold, tag: AppFontRegistry.weightTag) == 700)
    }

    @Test func roundnessDistinguishesAlloStyles() {
        let plain = AppFontRegistry.nsFont(size: 15, weight: .medium, style: .allo)
        let friendly = AppFontRegistry.nsFont(size: 15, weight: .medium, style: .alloFriendly)
        let plainRoundness = AppFontRegistry.variation(for: plain, tag: AppFontRegistry.roundnessTag) ?? 50
        let friendlyRoundness = AppFontRegistry.variation(for: friendly, tag: AppFontRegistry.roundnessTag) ?? 50
        #expect(plainRoundness == 0)
        #expect(friendlyRoundness == 50)
        #expect(AppFontRegistry.variation(for: plain, tag: AppFontRegistry.weightTag) == 500)
        #expect(AppFontRegistry.variation(for: friendly, tag: AppFontRegistry.weightTag) == 500)
    }

    @Test func systemStylesAvoidAllo() {
        let rounded = AppFontRegistry.nsFont(size: 12, weight: .semibold, style: .systemRounded)
        let mono = AppFontRegistry.nsFont(size: 12, weight: .semibold, style: .monospaced)
        #expect(!rounded.fontName.contains("AlloVariable"))
        #expect(!mono.fontName.contains("AlloVariable"))
    }

    @Test func systemStylesKeepDistinctWeights() {
        let rounded = AppFontRegistry.nsFont(size: 12, weight: .regular, style: .systemRounded)
        let mono = AppFontRegistry.nsFont(size: 12, weight: .bold, style: .monospaced)
        let roundedTraits = NSFontManager.shared.traits(of: rounded)
        let monoTraits = NSFontManager.shared.traits(of: mono)
        #expect(roundedTraits.contains(.boldFontMask) == false)
        #expect(monoTraits.contains(.boldFontMask))
        #expect(rounded.fontName != mono.fontName)
        #expect(roundedTraits != monoTraits)
    }

    @Test func preferencesDefaultToAlloAndDecodeLegacyPayload() throws {
        #expect(FizzBoxPreferences().fontStyle == .allo)
        var legacy = FizzBoxPreferences()
        legacy.language = .en
        let encoded = try JSONEncoder().encode(legacy)
        var object = try #require(JSONSerialization.jsonObject(with: encoded) as? [String: Any])
        object.removeValue(forKey: "fontStyle")
        let stripped = try JSONSerialization.data(withJSONObject: object)
        let decoded = try JSONDecoder().decode(FizzBoxPreferences.self, from: stripped)
        #expect(decoded.fontStyle == .allo)
        #expect(decoded.language == .en)
    }

    @Test func preferencesRoundTripFontStyle() throws {
        var preferences = FizzBoxPreferences()
        preferences.fontStyle = .alloFriendly
        let data = try JSONEncoder().encode(preferences)
        let decoded = try JSONDecoder().decode(FizzBoxPreferences.self, from: data)
        #expect(decoded == preferences)
    }

    @Test func preferencesDefaultToFrostedAndDecodeLegacyPayload() throws {
        #expect(FizzBoxPreferences().panelGlassStyle == .frosted)
        var legacy = FizzBoxPreferences()
        legacy.language = .en
        let encoded = try JSONEncoder().encode(legacy)
        var object = try #require(JSONSerialization.jsonObject(with: encoded) as? [String: Any])
        object.removeValue(forKey: "panelGlassStyle")
        let stripped = try JSONSerialization.data(withJSONObject: object)
        let decoded = try JSONDecoder().decode(FizzBoxPreferences.self, from: stripped)
        #expect(decoded.panelGlassStyle == .frosted)
        #expect(decoded.language == .en)
    }

    @Test func preferencesRoundTripPanelGlassStyles() throws {
        for glassStyle in PanelGlassStyle.allCases {
            var preferences = FizzBoxPreferences()
            preferences.panelGlassStyle = glassStyle
            let data = try JSONEncoder().encode(preferences)
            let decoded = try JSONDecoder().decode(FizzBoxPreferences.self, from: data)
            #expect(decoded.panelGlassStyle == glassStyle)
            #expect(decoded == preferences)
        }
    }
}
