import FizzBoxCore
import SwiftUI

public enum GlancePalette {
    public static let oledBlack = Color(hex: 0x060608)
    public static let pureBlack = Color(hex: 0x030305)
    public static let creamInk = Color(hex: 0xF3EEE2)
    public static let mutedCreamInk = Color(hex: 0xB8B3A7)
    public static let slateTimePhrase = Color(hex: 0x7F97B3)

    public static let onItLavender = Color(hex: 0x9D9BFF)
    public static let onItBloomOrchid = Color(hex: 0xC48BFF)
    public static let onItBloomIndigo = Color(hex: 0x7C7BFF)

    public static let yourTurnCoral = Color(hex: 0xFF6A2B)
    public static let fullOrangeBackground = Color(hex: 0xF06A28)
    public static let fullOrangeInk = Color(hex: 0x161210)

    public static let overToYouOrchid = Color(hex: 0xE39BFF)
    public static let allSetLime = Color(hex: 0x7FE65A)
    public static let checkInCrimson = Color(hex: 0xFF5247)
    public static let stillThereMist = Color(hex: 0x9EA4B2)

    public static let obsidianTop = Color(hex: 0x24252A)
    public static let obsidianBottom = Color(hex: 0x141518)
    public static let ceramicTop = Color(hex: 0xEFEFE8)
    public static let ceramicBottom = Color(hex: 0xDCDCD2)

    public static let matrixWell = Color.white.opacity(0.045)

    public static func scale(for sideLength: CGFloat) -> CGFloat {
        max(0.6, sideLength / 212.0)
    }

    public static func heroFont(size: CGFloat, style: AppFontStyle = .systemRounded) -> Font {
        AppFontRegistry.font(size: size, weight: .bold, style: style)
    }

    public static func uiFont(
        size: CGFloat,
        weight: Font.Weight = .medium,
        style: AppFontStyle = .systemRounded
    ) -> Font {
        AppFontRegistry.font(size: size, weight: weight, style: style)
    }

    public static func monoFont(
        size: CGFloat,
        weight: Font.Weight = .semibold,
        style: AppFontStyle = .systemRounded
    ) -> Font {
        guard style != .systemRounded else {
            return .system(size: size, weight: weight, design: .monospaced)
        }
        return AppFontRegistry.font(size: size, weight: weight, style: style, monospacedDigits: true)
    }

    public static func formattedClock(_ date: Date) -> String {
        let parts = parts(for: date)
        return "\(pad(parts.hour)):\(pad(parts.minute))"
    }

    public static func formattedClockHours(_ date: Date) -> String {
        pad(parts(for: date).hour)
    }

    public static func formattedClockMinutes(_ date: Date) -> String {
        pad(parts(for: date).minute)
    }

    public static func formattedWeekday(_ date: Date) -> String {
        let index = min(max((parts(for: date).weekday ?? 1) - 1, 0), weekdays.count - 1)
        return weekdays[index]
    }

    public static func formattedMonthDay(_ date: Date) -> String {
        let parts = parts(for: date)
        let index = min(max((parts.month ?? 1) - 1, 0), months.count - 1)
        return "\(months[index]) \(parts.day ?? 1)"
    }

    private static let weekdays = ["Sun", "Mon", "Tue", "Wed", "Thu", "Fri", "Sat"]
    private static let months = ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"]

    private static func parts(for date: Date) -> DateComponents {
        Calendar.current.dateComponents([.hour, .minute, .weekday, .month, .day], from: date)
    }

    private static func pad(_ value: Int?) -> String {
        let resolved = max(0, value ?? 0)
        return resolved < 10 ? "0\(resolved)" : "\(resolved)"
    }
}

public extension AgentStatus {
    var accentColor: Color {
        switch self {
        case .onIt, .teamWork:
            return GlancePalette.onItLavender
        case .yourTurn:
            return GlancePalette.yourTurnCoral
        case .overToYou:
            return GlancePalette.overToYouOrchid
        case .allSet:
            return GlancePalette.allSetLime
        case .checkIn:
            return GlancePalette.checkInCrimson
        case .stillThere:
            return GlancePalette.stillThereMist
        case .idle:
            return GlancePalette.slateTimePhrase
        }
    }

    var glowColor: Color {
        switch self {
        case .onIt, .teamWork:
            return GlancePalette.onItBloomOrchid
        case .yourTurn:
            return Color(hex: 0xFF8347)
        case .overToYou:
            return Color(hex: 0xC678FF)
        case .allSet:
            return Color(hex: 0x5AD642)
        case .checkIn:
            return Color(hex: 0xFF6B57)
        case .stillThere:
            return Color(hex: 0x7A8291)
        case .idle:
            return Color(hex: 0x5B708B)
        }
    }

    var secondaryTextColor: Color {
        switch self {
        case .onIt, .teamWork:
            return GlancePalette.slateTimePhrase
        case .yourTurn:
            return Color(hex: 0xFFA27A)
        case .overToYou:
            return Color(hex: 0xC9A8DB)
        case .allSet:
            return Color(hex: 0x8DBA83)
        case .checkIn:
            return Color(hex: 0xD98B86)
        case .stillThere:
            return GlancePalette.stillThereMist
        case .idle:
            return GlancePalette.slateTimePhrase
        }
    }
}

public extension Color {
    init(hex: UInt32, alpha: Double = 1.0) {
        let r = Double((hex >> 16) & 0xFF) / 255.0
        let g = Double((hex >> 8) & 0xFF) / 255.0
        let b = Double(hex & 0xFF) / 255.0
        self.init(.sRGB, red: r, green: g, blue: b, opacity: alpha)
    }
}
