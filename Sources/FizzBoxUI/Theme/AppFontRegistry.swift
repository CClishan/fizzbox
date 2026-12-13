import AppKit
import CoreText
import FizzBoxCore
import SwiftUI

public extension EnvironmentValues {
    @Entry var appFontStyle: AppFontStyle = .allo
}

public enum AppFontRegistry {
    public static let fontFileName = "AlloVariable.ttf"
    public static let postScriptName = "AlloVariable-Regular"

    private static let weightAxis: UInt32 = 0x7767_6874
    private static let opticalSizeAxis: UInt32 = 0x6F70_737A
    private static let roundnessAxis: UInt32 = 0x524F_4E44

    public static var fontURL: URL? {
        locateFont()
    }

    @discardableResult
    public static func registerIfNeeded() -> Bool {
        registration.resolve()
    }

    public static func nsFont(
        size: CGFloat,
        weight: Font.Weight,
        style: AppFontStyle,
        monospacedDigits: Bool = false
    ) -> NSFont {
        let resolvedSize = size > 0 ? size : 12
        let weightValue = weightNumber(for: weight)
        let key = FontKey(
            size: (resolvedSize * 10).rounded() / 10,
            weight: Int(weightValue),
            style: style,
            monospacedDigits: monospacedDigits
        )
        return cache.font(for: key) {
            buildFont(
                size: resolvedSize,
                weight: weight,
                weightValue: weightValue,
                style: style,
                monospacedDigits: monospacedDigits
            )
        }
    }

    public static func font(
        size: CGFloat,
        weight: Font.Weight,
        style: AppFontStyle,
        monospacedDigits: Bool = false
    ) -> Font {
        Font(nsFont(size: size, weight: weight, style: style, monospacedDigits: monospacedDigits))
    }

    public static func variation(for font: NSFont, tag: UInt32) -> Double? {
        guard let variations = CTFontCopyVariation(font as CTFont) as? [NSNumber: NSNumber] else {
            return nil
        }
        return variations[NSNumber(value: tag)]?.doubleValue
    }

    public static func roundnessValue(for style: AppFontStyle) -> Double {
        switch style {
        case .alloFriendly: return 50
        default: return 0
        }
    }

    public static let roundnessTag: UInt32 = roundnessAxis
    public static let weightTag: UInt32 = weightAxis

    private static func buildFont(
        size: CGFloat,
        weight: Font.Weight,
        weightValue: Double,
        style: AppFontStyle,
        monospacedDigits: Bool
    ) -> NSFont {
        switch style {
        case .monospaced:
            return NSFont.monospacedSystemFont(ofSize: size, weight: nsWeight(weight))
        case .systemRounded:
            return systemFont(size: size, weight: weight, monospacedDigits: monospacedDigits)
        case .allo, .alloFriendly:
            guard registerIfNeeded(),
                  let base = NSFont(name: postScriptName, size: size) else {
                return systemFont(size: size, weight: weight, monospacedDigits: monospacedDigits)
            }
            let attributes: [CFString: Any] = [
                kCTFontVariationAttribute: [
                    NSNumber(value: weightAxis): NSNumber(value: weightValue),
                    NSNumber(value: opticalSizeAxis): NSNumber(value: min(32, max(9, Double(size)))),
                    NSNumber(value: roundnessAxis): NSNumber(value: roundnessValue(for: style))
                ]
            ]
            let descriptor = CTFontDescriptorCreateCopyWithAttributes(
                base.fontDescriptor as CTFontDescriptor,
                attributes as CFDictionary
            )
            let varied = CTFontCreateWithFontDescriptor(descriptor, size, nil) as NSFont
            if monospacedDigits {
                return applyingMonospacedDigits(to: varied, size: size)
            }
            return varied
        }
    }

    private static func systemFont(
        size: CGFloat,
        weight: Font.Weight,
        monospacedDigits: Bool
    ) -> NSFont {
        let nsWeight = nsWeight(weight)
        let base = NSFont.systemFont(ofSize: size, weight: nsWeight)
        guard let rounded = base.fontDescriptor.withDesign(.rounded) else {
            return monospacedDigits
                ? NSFont.monospacedDigitSystemFont(ofSize: size, weight: nsWeight)
                : base
        }
        let font = NSFont(descriptor: rounded, size: size) ?? base
        guard monospacedDigits else { return font }
        return applyingMonospacedDigits(to: font, size: size)
    }

    private static func applyingMonospacedDigits(to font: NSFont, size: CGFloat) -> NSFont {
        let features: [[CFString: Any]] = [
            [
                kCTFontFeatureTypeIdentifierKey: kNumberSpacingType,
                kCTFontFeatureSelectorIdentifierKey: kMonospacedNumbersSelector
            ]
        ]
        let descriptor = CTFontDescriptorCreateCopyWithAttributes(
            font.fontDescriptor as CTFontDescriptor,
            [kCTFontFeatureSettingsAttribute: features] as CFDictionary
        )
        return CTFontCreateWithFontDescriptor(descriptor, size, nil) as NSFont
    }

    private static func nsWeight(_ weight: Font.Weight) -> NSFont.Weight {
        switch weight {
        case .ultraLight: return .ultraLight
        case .thin: return .thin
        case .light: return .light
        case .regular: return .regular
        case .medium: return .medium
        case .semibold: return .semibold
        case .bold: return .bold
        case .heavy: return .heavy
        case .black: return .black
        default: return .regular
        }
    }

    private static func weightNumber(for weight: Font.Weight) -> Double {
        switch weight {
        case .ultraLight: return 200
        case .thin: return 250
        case .light: return 300
        case .regular: return 400
        case .medium: return 500
        case .semibold: return 600
        case .bold: return 700
        case .heavy: return 800
        case .black: return 900
        default: return 400
        }
    }

    private static func locateFont() -> URL? {
        let bundles = [Bundle.module, Bundle.main]
        for bundle in bundles {
            if let url = bundle.url(forResource: "AlloVariable", withExtension: "ttf") {
                return url
            }
            if let url = bundle.url(forResource: "AlloVariable", withExtension: "ttf", subdirectory: "Fonts") {
                return url
            }
            if let resourceURL = bundle.resourceURL,
               case let url = resourceURL.appendingPathComponent("Fonts/\(fontFileName)"),
               FileManager.default.fileExists(atPath: url.path) {
                return url
            }
        }
        return nil
    }

    private static let cache = FontCache()
    private static let registration = RegistrationState()
}

private struct FontKey: Hashable {
    let size: CGFloat
    let weight: Int
    let style: AppFontStyle
    let monospacedDigits: Bool
}

private final class FontCache: @unchecked Sendable {
    private let lock = NSLock()
    private var storage: [FontKey: NSFont] = [:]

    func font(for key: FontKey, build: () -> NSFont) -> NSFont {
        lock.lock()
        if let cached = storage[key] {
            lock.unlock()
            return cached
        }
        lock.unlock()
        let font = build()
        lock.lock()
        storage[key] = font
        lock.unlock()
        return font
    }
}

private final class RegistrationState: @unchecked Sendable {
    private let lock = NSLock()
    private var isResolved = false
    private var isAvailable = false

    func resolve() -> Bool {
        lock.lock()
        defer { lock.unlock() }
        if isResolved {
            return isAvailable
        }
        isAvailable = Self.registerFont()
        isResolved = true
        return isAvailable
    }

    private static func registerFont() -> Bool {
        guard let url = AppFontRegistry.fontURL else { return false }
        var error: Unmanaged<CFError>?
        let registered = CTFontManagerRegisterFontsForURL(url as CFURL, .process, &error)
        if !registered {
            let code = error.map { Int(CFErrorGetCode($0.takeRetainedValue())) } ?? 0
            if code != 105 {
                return false
            }
        }
        return NSFont(name: AppFontRegistry.postScriptName, size: 12) != nil
    }
}
