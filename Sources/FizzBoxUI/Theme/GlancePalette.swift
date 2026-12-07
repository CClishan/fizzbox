import FizzBoxCore
import SwiftUI

public enum GlancePalette {
    // Core hardware & screen colors
    public static let oledBlack = Color(hex: 0x060608)
    public static let pureBlack = Color(hex: 0x030305)
    public static let creamInk = Color(hex: 0xF3EEE2)
    public static let mutedCreamInk = Color(hex: 0xB8B3A7)
    public static let slateTimePhrase = Color(hex: 0x7F97B3)

    // Status accent palette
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

    // Hardware bezel colors
    public static let obsidianTop = Color(hex: 0x24252A)
    public static let obsidianBottom = Color(hex: 0x141518)
    public static let ceramicTop = Color(hex: 0xEFEFE8)
    public static let ceramicBottom = Color(hex: 0xDCDCD2)

    // Unlit LED well
    public static let matrixWell = Color.white.opacity(0.045)

    // Typography helpers scaled proportionally from classic 212pt reference
    public static func scale(for sideLength: CGFloat) -> CGFloat {
        max(0.6, sideLength / 212.0)
    }

    public static func heroFont(size: CGFloat) -> Font {
        .system(size: size, weight: .bold, design: .rounded)
    }

    public static func uiFont(size: CGFloat, weight: Font.Weight = .medium) -> Font {
        .system(size: size, weight: weight, design: .rounded)
    }

    public static func monoFont(size: CGFloat, weight: Font.Weight = .semibold) -> Font {
        .system(size: size, weight: weight, design: .monospaced)
    }

    public static func formattedClock(_ date: Date) -> String {
        let formatter = clockFormatter
        return formatter.string(from: date)
    }

    public static func formattedClockHours(_ date: Date) -> String {
        hoursFormatter.string(from: date)
    }

    public static func formattedClockMinutes(_ date: Date) -> String {
        minutesFormatter.string(from: date)
    }

    public static func formattedWeekday(_ date: Date) -> String {
        weekdayFormatter.string(from: date)
    }

    public static func formattedMonthDay(_ date: Date) -> String {
        monthDayFormatter.string(from: date)
    }

    private static let clockFormatter: DateFormatter = {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.dateFormat = "HH:mm"
        return f
    }()

    private static let hoursFormatter: DateFormatter = {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.dateFormat = "HH"
        return f
    }()

    private static let minutesFormatter: DateFormatter = {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.dateFormat = "mm"
        return f
    }()

    private static let weekdayFormatter: DateFormatter = {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.dateFormat = "EEE"
        return f
    }()

    private static let monthDayFormatter: DateFormatter = {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.dateFormat = "MMM d"
        return f
    }()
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
