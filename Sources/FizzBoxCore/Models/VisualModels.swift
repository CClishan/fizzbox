import CoreGraphics
import Foundation

public enum AppLanguage: String, Codable, Sendable, CaseIterable, Identifiable, Hashable {
    case zhHans = "zh-Hans"
    case en = "en"

    public var id: String { rawValue }
    public var shortLabel: String { self == .zhHans ? "中" : "EN" }
    public var switchButtonLabel: String { self == .zhHans ? "EN" : "中" }
}

public enum WorkScreenTheme: String, Codable, Sendable, CaseIterable, Identifiable {
    case glanceCard
    case agentWeather
    case fireflies
    case sokoban

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .glanceCard: return "状态大字卡"
        case .agentWeather: return "Agent 天气"
        case .fireflies: return "萤火虫"
        case .sokoban: return "推箱子"
        }
    }

    public func title(in language: AppLanguage) -> String {
        guard language == .en else { return title }
        switch self {
        case .glanceCard: return "Glance Card"
        case .agentWeather: return "Agent Weather"
        case .fireflies: return "Fireflies"
        case .sokoban: return "Sokoban"
        }
    }
}

public enum IdleScreenTheme: String, Codable, Sendable, CaseIterable, Identifiable {
    case clock
    case aquarium
    case garden
    case lavaLamp
    case matrixRain
    case sky

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .clock: return "时钟"
        case .aquarium: return "鱼缸"
        case .garden: return "花园"
        case .lavaLamp: return "熔岩灯"
        case .matrixRain: return "代码雨"
        case .sky: return "天空"
        }
    }

    public func title(in language: AppLanguage) -> String {
        guard language == .en else { return title }
        switch self {
        case .clock: return "Clock"
        case .aquarium: return "Aquarium"
        case .garden: return "Garden"
        case .lavaLamp: return "Lava Lamp"
        case .matrixRain: return "Matrix Rain"
        case .sky: return "Sky"
        }
    }
}

public enum BezelStyle: String, Codable, Sendable, CaseIterable, Identifiable {
    case obsidianBlack
    case ceramicWhite
    case framelessGlass
    case nativeGlass

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .obsidianBlack: return "哑光黑"
        case .ceramicWhite: return "温润白"
        case .framelessGlass: return "无边框"
        case .nativeGlass: return "原生玻璃"
        }
    }

    public func title(in language: AppLanguage) -> String {
        guard language == .en else { return title }
        switch self {
        case .obsidianBlack: return "Obsidian"
        case .ceramicWhite: return "Ceramic"
        case .framelessGlass: return "Frameless"
        case .nativeGlass: return "Native Glass"
        }
    }
}

public enum CubeSizePreset: String, Codable, Sendable, CaseIterable, Identifiable {
    case compact
    case classic
    case large

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .compact: return "精致 164pt"
        case .classic: return "标准 212pt"
        case .large: return "大屏 260pt"
        }
    }

    public func title(in language: AppLanguage) -> String {
        guard language == .en else { return title }
        switch self {
        case .compact: return "Compact 164pt"
        case .classic: return "Classic 212pt"
        case .large: return "Large 260pt"
        }
    }

    public var sideLength: CGFloat {
        switch self {
        case .compact: return 164
        case .classic: return 212
        case .large: return 260
        }
    }
}

public enum WindowLevelMode: String, Codable, Sendable, CaseIterable, Identifiable {
    case floating
    case desktop

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .floating: return "置顶悬浮"
        case .desktop: return "桌面底层"
        }
    }

    public func title(in language: AppLanguage) -> String {
        guard language == .en else { return title }
        switch self {
        case .floating: return "Floating"
        case .desktop: return "Desktop"
        }
    }
}

public enum AppFontStyle: String, Codable, Sendable, CaseIterable, Identifiable, Hashable {
    case allo
    case alloFriendly
    case systemRounded
    case monospaced

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .allo: return "Allo"
        case .alloFriendly: return "Allo 圆润"
        case .systemRounded: return "系统圆体"
        case .monospaced: return "等宽"
        }
    }

    public func title(in language: AppLanguage) -> String {
        guard language == .en else { return title }
        switch self {
        case .allo: return "Allo"
        case .alloFriendly: return "Allo Friendly"
        case .systemRounded: return "SF Rounded"
        case .monospaced: return "SF Mono"
        }
    }
}

public enum AlertCardStyle: String, Codable, Sendable, CaseIterable, Identifiable {
    case darkFlip
    case fullOrange

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .darkFlip: return "暗黑大字 + 3秒翻面"
        case .fullOrange: return "满屏橙色强提醒"
        }
    }

    public func title(in language: AppLanguage) -> String {
        guard language == .en else { return title }
        switch self {
        case .darkFlip: return "Dark + 3s Flip"
        case .fullOrange: return "Full Orange"
        }
    }
}

public enum PanelGlassStyle: String, Codable, Sendable, CaseIterable, Identifiable {
    case frosted
    case liquid
    case solid
    case spec

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .frosted: return "磨砂玻璃"
        case .liquid: return "液态玻璃"
        case .solid: return "深邃暗黑"
        case .spec: return "清透玻璃"
        }
    }

    public func title(in language: AppLanguage) -> String {
        guard language == .en else { return title }
        switch self {
        case .frosted: return "Frosted"
        case .liquid: return "Liquid"
        case .solid: return "Obsidian"
        case .spec: return "Clear"
        }
    }
}

public enum HeroIndicatorStyle: String, Codable, Sendable, CaseIterable, Identifiable {
    case asterisk
    case octopus
    case cloud

    public var id: String { rawValue }

    public init(from decoder: Decoder) throws {
        let raw = try decoder.singleValueContainer().decode(String.self)
        if raw == "sun" {
            self = .cloud
        } else {
            self = HeroIndicatorStyle(rawValue: raw) ?? .asterisk
        }
    }

    public var title: String {
        switch self {
        case .asterisk: return "星花旋转"
        case .octopus: return "3D 小章鱼"
        case .cloud: return "云朵"
        }
    }

    public func title(in language: AppLanguage) -> String {
        guard language == .en else { return title }
        switch self {
        case .asterisk: return "Asterisk"
        case .octopus: return "3D Octopus"
        case .cloud: return "Cloud"
        }
    }
}

public enum OctopusColorPalette: String, Codable, Sendable, CaseIterable, Identifiable {
    case cream
    case statusSync
    case violet
    case coral
    case mint
    case amber

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .cream: return "奶油"
        case .statusSync: return "随状态"
        case .violet: return "紫罗兰"
        case .coral: return "珊瑚"
        case .mint: return "薄荷"
        case .amber: return "琥珀"
        }
    }

    public func title(in language: AppLanguage) -> String {
        guard language == .en else { return title }
        switch self {
        case .cream: return "Cream"
        case .statusSync: return "Status"
        case .violet: return "Violet"
        case .coral: return "Coral"
        case .mint: return "Mint"
        case .amber: return "Amber"
        }
    }
}

public enum CloudColorPalette: String, Codable, Sendable, CaseIterable, Identifiable {
    case statusSync
    case ink
    case cream
    case violet
    case coral
    case mint
    case amber

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .statusSync: return "随状态"
        case .ink: return "墨云"
        case .cream: return "奶油"
        case .violet: return "紫罗兰"
        case .coral: return "珊瑚"
        case .mint: return "薄荷"
        case .amber: return "琥珀"
        }
    }

    public func title(in language: AppLanguage) -> String {
        guard language == .en else { return title }
        switch self {
        case .statusSync: return "Status"
        case .ink: return "Ink"
        case .cream: return "Cream"
        case .violet: return "Violet"
        case .coral: return "Coral"
        case .mint: return "Mint"
        case .amber: return "Amber"
        }
    }
}

public enum OctopusPokeAction: String, Codable, Sendable, CaseIterable, Identifiable {
    case blink
    case nod
    case bounce
    case spin
    case easterEgg = "easter_egg"

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .blink: return "眨眼"
        case .nod: return "点头"
        case .bounce: return "弹跳"
        case .spin: return "转圈"
        case .easterEgg: return "彩蛋"
        }
    }
}

public struct OctopusActionTrigger: Equatable, Sendable {
    public let id: UUID
    public let action: OctopusPokeAction

    public init(id: UUID = UUID(), action: OctopusPokeAction) {
        self.id = id
        self.action = action
    }
}

public struct FizzBoxPreferences: Codable, Sendable, Equatable {
    public var workTheme: WorkScreenTheme
    public var idleTheme: IdleScreenTheme
    public var bezelStyle: BezelStyle
    public var sizePreset: CubeSizePreset
    public var windowLevel: WindowLevelMode
    public var alertCardStyle: AlertCardStyle
    public var heroIndicatorStyle: HeroIndicatorStyle
    public var octopusPalette: OctopusColorPalette
    public var cloudPalette: CloudColorPalette
    public var pinnedIdleTheme: IdleScreenTheme?
    public var autoRotateSessions: Bool
    public var snapToScreenEdges: Bool
    public var showPixelGridOverlay: Bool
    public var demoMode: Bool
    public var cubeUsageOverlay: CubeUsageOverlayMode
    public var language: AppLanguage
    public var fontStyle: AppFontStyle
    public var panelGlassStyle: PanelGlassStyle

    public init(
        workTheme: WorkScreenTheme = .glanceCard,
        idleTheme: IdleScreenTheme = .clock,
        bezelStyle: BezelStyle = .obsidianBlack,
        sizePreset: CubeSizePreset = .classic,
        windowLevel: WindowLevelMode = .floating,
        alertCardStyle: AlertCardStyle = .darkFlip,
        heroIndicatorStyle: HeroIndicatorStyle = .asterisk,
        octopusPalette: OctopusColorPalette = .cream,
        cloudPalette: CloudColorPalette = .statusSync,
        pinnedIdleTheme: IdleScreenTheme? = nil,
        autoRotateSessions: Bool = true,
        snapToScreenEdges: Bool = true,
        showPixelGridOverlay: Bool = true,
        demoMode: Bool = false,
        cubeUsageOverlay: CubeUsageOverlayMode = .none,
        language: AppLanguage = .zhHans,
        fontStyle: AppFontStyle = .allo,
        panelGlassStyle: PanelGlassStyle = .spec
    ) {
        self.workTheme = workTheme
        self.idleTheme = idleTheme
        self.bezelStyle = bezelStyle
        self.sizePreset = sizePreset
        self.windowLevel = windowLevel
        self.alertCardStyle = alertCardStyle
        self.heroIndicatorStyle = heroIndicatorStyle
        self.octopusPalette = octopusPalette
        self.cloudPalette = cloudPalette
        self.pinnedIdleTheme = pinnedIdleTheme
        self.autoRotateSessions = autoRotateSessions
        self.snapToScreenEdges = snapToScreenEdges
        self.showPixelGridOverlay = showPixelGridOverlay
        self.demoMode = demoMode
        self.cubeUsageOverlay = cubeUsageOverlay
        self.language = language
        self.fontStyle = fontStyle
        self.panelGlassStyle = panelGlassStyle
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        let defaults = FizzBoxPreferences()
        self.workTheme = try container.decodeIfPresent(WorkScreenTheme.self, forKey: .workTheme) ?? defaults.workTheme
        self.idleTheme = try container.decodeIfPresent(IdleScreenTheme.self, forKey: .idleTheme) ?? defaults.idleTheme
        self.bezelStyle = try container.decodeIfPresent(BezelStyle.self, forKey: .bezelStyle) ?? defaults.bezelStyle
        self.sizePreset = try container.decodeIfPresent(CubeSizePreset.self, forKey: .sizePreset) ?? defaults.sizePreset
        self.windowLevel = try container.decodeIfPresent(WindowLevelMode.self, forKey: .windowLevel) ?? defaults.windowLevel
        self.alertCardStyle = try container.decodeIfPresent(AlertCardStyle.self, forKey: .alertCardStyle) ?? defaults.alertCardStyle
        self.heroIndicatorStyle = try container.decodeIfPresent(HeroIndicatorStyle.self, forKey: .heroIndicatorStyle) ?? defaults.heroIndicatorStyle
        self.octopusPalette = try container.decodeIfPresent(OctopusColorPalette.self, forKey: .octopusPalette) ?? defaults.octopusPalette
        self.cloudPalette = try container.decodeIfPresent(CloudColorPalette.self, forKey: .cloudPalette) ?? defaults.cloudPalette
        self.pinnedIdleTheme = try container.decodeIfPresent(IdleScreenTheme.self, forKey: .pinnedIdleTheme) ?? defaults.pinnedIdleTheme
        self.autoRotateSessions = try container.decodeIfPresent(Bool.self, forKey: .autoRotateSessions) ?? defaults.autoRotateSessions
        self.snapToScreenEdges = try container.decodeIfPresent(Bool.self, forKey: .snapToScreenEdges) ?? defaults.snapToScreenEdges
        self.showPixelGridOverlay = try container.decodeIfPresent(Bool.self, forKey: .showPixelGridOverlay) ?? defaults.showPixelGridOverlay
        self.demoMode = try container.decodeIfPresent(Bool.self, forKey: .demoMode) ?? defaults.demoMode
        self.cubeUsageOverlay = try container.decodeIfPresent(CubeUsageOverlayMode.self, forKey: .cubeUsageOverlay) ?? defaults.cubeUsageOverlay
        self.language = try container.decodeIfPresent(AppLanguage.self, forKey: .language) ?? defaults.language
        self.fontStyle = try container.decodeIfPresent(AppFontStyle.self, forKey: .fontStyle) ?? .allo
        self.panelGlassStyle = try container.decodeIfPresent(PanelGlassStyle.self, forKey: .panelGlassStyle) ?? .spec
    }
}

public extension CubeUsageOverlayMode {
    func title(in language: AppLanguage) -> String {
        guard language == .en else { return rawValue }
        switch self {
        case .none: return "Off"
        case .quotaRings: return "Quota Rings"
        case .tokenActivity: return "Token Pulse"
        }
    }
}
