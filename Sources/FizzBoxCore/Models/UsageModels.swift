import Foundation

public enum UsageProviderID: String, Codable, Sendable, CaseIterable, Identifiable, Hashable {
    case codex
    case antigravity
    case claudeCode
    case cursor
    case kimiCode
    case deepseek

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .codex: return "Codex"
        case .antigravity: return "Antigravity"
        case .claudeCode: return "Claude Code"
        case .cursor: return "Cursor"
        case .kimiCode: return "Kimi Code"
        case .deepseek: return "DeepSeek"
        }
    }

    public var shortName: String {
        switch self {
        case .codex: return "Codex"
        case .antigravity: return "Antigravity"
        case .claudeCode: return "Claude"
        case .cursor: return "Cursor"
        case .kimiCode: return "Kimi"
        case .deepseek: return "DeepSeek"
        }
    }

    public var agentKind: AgentKind {
        switch self {
        case .codex: return .codex
        case .antigravity: return .antigravity
        case .claudeCode: return .claude
        case .cursor: return .cursor
        case .kimiCode: return .generic
        case .deepseek: return .generic
        }
    }
}

public enum UsageTimeRange: String, Codable, Sendable, CaseIterable, Identifiable, Hashable {
    case day = "1D"
    case week = "1W"
    case month = "1M"
    case year = "1Y"

    public var id: String { rawValue }
}

public enum HeatmapDisplayMode: String, Codable, Sendable, CaseIterable, Identifiable, Hashable {
    case daily = "Daily"
    case weekly = "Weekly"
    case cumulative = "Cumulative"

    public var id: String { rawValue }
}

public enum CubeUsageOverlayMode: String, Codable, Sendable, CaseIterable, Identifiable, Hashable {
    case none = "关闭"
    case quotaRings = "额度环"
    case tokenActivity = "Token 热力"

    public var id: String { rawValue }
}

public struct QuotaWindowMetric: Identifiable, Codable, Sendable, Equatable, Hashable {
    public let id: String
    public var label: String
    public var remainingPercent: Double?
    public var usedPercent: Double?
    public var resetsAt: Date?
    public var usedText: String?
    public var detailText: String?
    public var isPrimaryWindow: Bool

    public init(
        id: String,
        label: String,
        remainingPercent: Double? = nil,
        usedPercent: Double? = nil,
        resetsAt: Date? = nil,
        usedText: String? = nil,
        detailText: String? = nil,
        isPrimaryWindow: Bool = false
    ) {
        self.id = id
        self.label = label
        self.remainingPercent = remainingPercent
        self.usedPercent = usedPercent
        self.resetsAt = resetsAt
        self.usedText = usedText
        self.detailText = detailText
        self.isPrimaryWindow = isPrimaryWindow
    }
}

public struct DailyTokenBucket: Identifiable, Codable, Sendable, Equatable, Hashable {
    public var id: Int { Int(dayStart.timeIntervalSince1970) }
    public var dayStart: Date
    public var tokens: Int64
    public var costUSD: Double

    public init(dayStart: Date, tokens: Int64, costUSD: Double) {
        self.dayStart = dayStart
        self.tokens = tokens
        self.costUSD = costUSD
    }
}

public struct SourceShareSlice: Identifiable, Codable, Sendable, Equatable, Hashable {
    public var id: UsageProviderID { provider }
    public var provider: UsageProviderID
    public var displayName: String
    public var tokens: Int64
    public var sharePercent: Double

    public init(
        provider: UsageProviderID,
        displayName: String,
        tokens: Int64,
        sharePercent: Double
    ) {
        self.provider = provider
        self.displayName = displayName
        self.tokens = tokens
        self.sharePercent = sharePercent
    }
}

public struct TokenPeriodTotals: Codable, Sendable, Equatable, Hashable {
    public var day: Int64
    public var week: Int64
    public var month: Int64
    public var year: Int64
    public var allTime: Int64

    public init(
        day: Int64 = 0,
        week: Int64 = 0,
        month: Int64 = 0,
        year: Int64 = 0,
        allTime: Int64 = 0
    ) {
        self.day = day
        self.week = week
        self.month = month
        self.year = year
        self.allTime = allTime
    }
}

public struct ProviderUsageSummary: Identifiable, Codable, Sendable, Equatable, Hashable {
    public var id: UsageProviderID { provider }
    public var provider: UsageProviderID
    public var displayName: String
    public var planLabel: String?
    public var isPrimary: Bool
    public var hasLiveQuota: Bool
    public var windows: [QuotaWindowMetric]
    public var balanceAmount: Double?
    public var balanceCurrency: String?
    public var quotaResetCountText: String?
    public var latestTokens: Int64
    public var dayTokens: Int64
    public var weekTokens: Int64
    public var monthTokens: Int64
    public var yearTokens: Int64
    public var totalTokens: Int64
    public var estimatedCost30dUSD: Double
    public var estimatedCostLatestUSD: Double
    public var dailyBuckets: [DailyTokenBucket]
    public var isDetected: Bool

    public init(
        provider: UsageProviderID,
        displayName: String,
        planLabel: String? = nil,
        isPrimary: Bool = false,
        hasLiveQuota: Bool = false,
        windows: [QuotaWindowMetric] = [],
        balanceAmount: Double? = nil,
        balanceCurrency: String? = nil,
        quotaResetCountText: String? = nil,
        latestTokens: Int64 = 0,
        dayTokens: Int64 = 0,
        weekTokens: Int64 = 0,
        monthTokens: Int64 = 0,
        yearTokens: Int64 = 0,
        totalTokens: Int64 = 0,
        estimatedCost30dUSD: Double = 0,
        estimatedCostLatestUSD: Double = 0,
        dailyBuckets: [DailyTokenBucket] = [],
        isDetected: Bool = false
    ) {
        self.provider = provider
        self.displayName = displayName
        self.planLabel = planLabel
        self.isPrimary = isPrimary
        self.hasLiveQuota = hasLiveQuota
        self.windows = windows
        self.balanceAmount = balanceAmount
        self.balanceCurrency = balanceCurrency
        self.quotaResetCountText = quotaResetCountText
        self.latestTokens = latestTokens
        self.dayTokens = dayTokens
        self.weekTokens = weekTokens
        self.monthTokens = monthTokens
        self.yearTokens = yearTokens
        self.totalTokens = totalTokens
        self.estimatedCost30dUSD = estimatedCost30dUSD
        self.estimatedCostLatestUSD = estimatedCostLatestUSD
        self.dailyBuckets = dailyBuckets
        self.isDetected = isDetected
    }

    public func tokens(for range: UsageTimeRange) -> Int64 {
        switch range {
        case .day: return dayTokens
        case .week: return weekTokens
        case .month: return monthTokens
        case .year: return yearTokens
        }
    }
}

public struct UsageDashboardSnapshot: Codable, Sendable, Equatable {
    public var updatedAt: Date
    public var isDemoData: Bool
    public var providers: [ProviderUsageSummary]
    public var totals: TokenPeriodTotals
    public var dailyHeatmap: [DailyTokenBucket]

    public init(
        updatedAt: Date,
        isDemoData: Bool,
        providers: [ProviderUsageSummary],
        totals: TokenPeriodTotals,
        dailyHeatmap: [DailyTokenBucket]
    ) {
        self.updatedAt = updatedAt
        self.isDemoData = isDemoData
        self.providers = providers
        self.totals = totals
        self.dailyHeatmap = dailyHeatmap
    }

    public func sourceShares(for range: UsageTimeRange) -> [SourceShareSlice] {
        let active = providers.filter { $0.tokens(for: range) > 0 }
        let total = active.reduce(Int64(0)) { $0 + $1.tokens(for: range) }
        guard total > 0 else { return [] }
        let sorted = active.sorted { lhs, rhs in
            let left = lhs.tokens(for: range)
            let right = rhs.tokens(for: range)
            if left != right { return left > right }
            return lhs.provider.rawValue < rhs.provider.rawValue
        }
        var percents = sorted.map { summary -> Double in
            let raw = Double(summary.tokens(for: range)) / Double(total) * 100
            return (raw * 10).rounded() / 10
        }
        let sum = percents.reduce(0, +)
        if let last = percents.indices.last {
            percents[last] = min(100, max(0, percents[last] + (100 - sum)))
        }
        return zip(sorted, percents).map { summary, percent in
            SourceShareSlice(
                provider: summary.provider,
                displayName: summary.displayName,
                tokens: summary.tokens(for: range),
                sharePercent: percent
            )
        }
    }

    public func totalTokens(for range: UsageTimeRange) -> Int64 {
        providers.reduce(Int64(0)) { $0 + $1.tokens(for: range) }
    }

    public static func demo(now: Date = Date()) -> UsageDashboardSnapshot {
        let window = DayWindow(containing: now)
        let today = window.startDate
        let calendar = Calendar.current
        let grid: [Date] = (0..<252).map { offset in
            calendar.date(byAdding: .day, value: offset - 251, to: today) ?? today
        }

        func weights(count: Int) -> [Double] {
            (0..<count).map { index in
                let noise = Double((index &* 37 &+ 11) % 19) / 19.0
                let base = 0.22 + noise * 0.78
                guard index >= count - 30 else { return base }
                let ramp = 1.0 + Double(index - (count - 30)) / 30.0 * 1.6
                return base * ramp
            }
        }

        let baseWeights = weights(count: grid.count)
        let recentStart = grid.count - 30
        let recentWeight = baseWeights[recentStart...].reduce(0, +)

        func buckets(monthTokens: Int64, cost30d: Double) -> [DailyTokenBucket] {
            let scale = recentWeight > 0 ? Double(monthTokens) / recentWeight : 0
            let costPerToken = monthTokens > 0 ? cost30d / Double(monthTokens) : 0
            return grid.indices.map { index in
                let tokens = Int64((baseWeights[index] * scale).rounded())
                return DailyTokenBucket(
                    dayStart: grid[index],
                    tokens: tokens,
                    costUSD: Double(tokens) * costPerToken
                )
            }
        }

        func reset(after seconds: TimeInterval) -> Date {
            now.addingTimeInterval(seconds)
        }

        let codex = ProviderUsageSummary(
            provider: .codex,
            displayName: "Codex",
            planLabel: "Pro 200",
            isPrimary: true,
            hasLiveQuota: true,
            windows: [
                QuotaWindowMetric(
                    id: "codex-5h",
                    label: "5h",
                    remainingPercent: 86,
                    usedPercent: 14,
                    resetsAt: reset(after: 2 * 3_600 + 48 * 60),
                    usedText: "14% used",
                    detailText: "Rolling window"
                ),
                QuotaWindowMetric(
                    id: "codex-weekly",
                    label: "Weekly",
                    remainingPercent: 76,
                    usedPercent: 24,
                    resetsAt: reset(after: 4 * 86_400 + 4 * 3_600),
                    usedText: "24% used",
                    detailText: "Pro 200",
                    isPrimaryWindow: true
                )
            ],
            balanceAmount: 18.40,
            balanceCurrency: "USD",
            quotaResetCountText: "3 left",
            latestTokens: 12_800_000,
            dayTokens: 12_800_000,
            weekTokens: 96_400_000,
            monthTokens: 325_100_000,
            yearTokens: 2_840_000_000,
            totalTokens: 11_100_000_000,
            estimatedCost30dUSD: 1_951,
            estimatedCostLatestUSD: 76.80,
            dailyBuckets: buckets(monthTokens: 325_100_000, cost30d: 1_951),
            isDetected: true
        )

        func activityWindow(id: String, label: String, tokens: Int64, detail: String) -> QuotaWindowMetric {
            QuotaWindowMetric(
                id: id,
                label: label,
                usedText: UsageFormatter.compactTokens(tokens),
                detailText: detail
            )
        }

        let antigravity = ProviderUsageSummary(
            provider: .antigravity,
            displayName: "Antigravity",
            planLabel: "AI Ultra",
            isPrimary: false,
            hasLiveQuota: true,
            windows: [
                QuotaWindowMetric(
                    id: "antigravity-gemini",
                    label: "Gemini · 5h",
                    remainingPercent: 58,
                    usedPercent: 42,
                    resetsAt: reset(after: 3_600 + 8 * 60),
                    usedText: "42% used",
                    detailText: "Gemini",
                    isPrimaryWindow: true
                ),
                QuotaWindowMetric(
                    id: "antigravity-claude",
                    label: "Claude · 7d",
                    remainingPercent: 64,
                    usedPercent: 36,
                    resetsAt: reset(after: 4 * 86_400 + 20 * 3_600),
                    usedText: "36% used",
                    detailText: "Claude / GPT"
                ),
                activityWindow(id: "antigravity-5h", label: "5h", tokens: 9_600_000, detail: "Gemini + Claude"),
                activityWindow(id: "antigravity-7d", label: "7d", tokens: 74_200_000, detail: "Gemini + Claude")
            ],
            latestTokens: 9_600_000,
            dayTokens: 9_600_000,
            weekTokens: 74_200_000,
            monthTokens: 268_400_000,
            yearTokens: 1_120_000_000,
            totalTokens: 2_460_000_000,
            estimatedCost30dUSD: 1_840,
            estimatedCostLatestUSD: 61.20,
            dailyBuckets: buckets(monthTokens: 268_400_000, cost30d: 1_840),
            isDetected: true
        )

        let claude = ProviderUsageSummary(
            provider: .claudeCode,
            displayName: "Claude Code",
            planLabel: "Max",
            isPrimary: false,
            hasLiveQuota: true,
            windows: [
                QuotaWindowMetric(
                    id: "claude-5h",
                    label: "5h",
                    remainingPercent: 9,
                    usedPercent: 91,
                    resetsAt: reset(after: 3_600 + 12 * 60),
                    usedText: "91% used",
                    isPrimaryWindow: true
                ),
                QuotaWindowMetric(
                    id: "claude-weekly",
                    label: "Weekly",
                    remainingPercent: 18,
                    usedPercent: 82,
                    resetsAt: reset(after: 5 * 86_400 + 2 * 3_600),
                    usedText: "82% used",
                    detailText: "Max"
                )
            ],
            latestTokens: 18_400_000,
            dayTokens: 18_400_000,
            weekTokens: 121_300_000,
            monthTokens: 412_600_000,
            yearTokens: 4_180_000_000,
            totalTokens: 9_820_000_000,
            estimatedCost30dUSD: 2_960,
            estimatedCostLatestUSD: 104.50,
            dailyBuckets: buckets(monthTokens: 412_600_000, cost30d: 2_960),
            isDetected: true
        )

        let cursor = ProviderUsageSummary(
            provider: .cursor,
            displayName: "Cursor",
            planLabel: "Pro",
            isPrimary: false,
            hasLiveQuota: true,
            windows: [
                QuotaWindowMetric(
                    id: "cursor-monthly",
                    label: "Monthly",
                    remainingPercent: 74,
                    usedPercent: 26,
                    resetsAt: reset(after: 12 * 86_400),
                    usedText: "26% used",
                    detailText: "Fast requests",
                    isPrimaryWindow: true
                )
            ],
            latestTokens: 4_300_000,
            dayTokens: 4_300_000,
            weekTokens: 31_200_000,
            monthTokens: 96_800_000,
            yearTokens: 640_000_000,
            totalTokens: 1_780_000_000,
            estimatedCost30dUSD: 720,
            estimatedCostLatestUSD: 24.60,
            dailyBuckets: buckets(monthTokens: 96_800_000, cost30d: 720),
            isDetected: true
        )

        let kimi = ProviderUsageSummary(
            provider: .kimiCode,
            displayName: "Kimi Code",
            planLabel: "Coding",
            isPrimary: false,
            hasLiveQuota: true,
            windows: [
                QuotaWindowMetric(
                    id: "kimi-5h",
                    label: "5h",
                    remainingPercent: 64,
                    usedPercent: 36,
                    resetsAt: reset(after: 3_600 + 26 * 60),
                    usedText: "36% used",
                    isPrimaryWindow: true
                ),
                QuotaWindowMetric(
                    id: "kimi-weekly",
                    label: "Weekly",
                    remainingPercent: 42,
                    usedPercent: 58,
                    resetsAt: reset(after: 5 * 86_400 + 8 * 3_600),
                    usedText: "58% used",
                    detailText: "Coding"
                )
            ],
            latestTokens: 6_100_000,
            dayTokens: 6_100_000,
            weekTokens: 44_600_000,
            monthTokens: 152_900_000,
            yearTokens: 980_000_000,
            totalTokens: 2_140_000_000,
            estimatedCost30dUSD: 410,
            estimatedCostLatestUSD: 12.90,
            dailyBuckets: buckets(monthTokens: 152_900_000, cost30d: 410),
            isDetected: true
        )

        let deepseek = ProviderUsageSummary(
            provider: .deepseek,
            displayName: "DeepSeek",
            planLabel: "Balance",
            isPrimary: false,
            hasLiveQuota: true,
            windows: [
                QuotaWindowMetric(
                    id: "deepseek-30d",
                    label: "30d",
                    remainingPercent: 69,
                    usedPercent: 31,
                    usedText: "31% used",
                    detailText: "Prepaid balance"
                )
            ],
            balanceAmount: 68.40,
            balanceCurrency: "CNY",
            latestTokens: 11_200_000,
            dayTokens: 11_200_000,
            weekTokens: 88_400_000,
            monthTokens: 238_700_000,
            yearTokens: 1_460_000_000,
            totalTokens: 3_050_000_000,
            estimatedCost30dUSD: 96.40,
            estimatedCostLatestUSD: 3.80,
            dailyBuckets: buckets(monthTokens: 238_700_000, cost30d: 96.40),
            isDetected: true
        )

        let providers = [codex, antigravity, claude, cursor, kimi, deepseek]
        let totals = TokenPeriodTotals(
            day: providers.reduce(0) { $0 + $1.dayTokens },
            week: providers.reduce(0) { $0 + $1.weekTokens },
            month: providers.reduce(0) { $0 + $1.monthTokens },
            year: providers.reduce(0) { $0 + $1.yearTokens },
            allTime: providers.reduce(0) { $0 + $1.totalTokens }
        )
        let heatmap = grid.indices.map { index in
            DailyTokenBucket(
                dayStart: grid[index],
                tokens: providers.reduce(0) { $0 + $1.dailyBuckets[index].tokens },
                costUSD: providers.reduce(0) { $0 + $1.dailyBuckets[index].costUSD }
            )
        }
        return UsageDashboardSnapshot(
            updatedAt: now,
            isDemoData: true,
            providers: providers,
            totals: totals,
            dailyHeatmap: heatmap
        )
    }
}

public enum UsageFormatter {
    public static func compactTokens(_ tokens: Int64) -> String {
        let value = Double(tokens)
        let magnitude = abs(value)
        if magnitude < 1_000 {
            return String(Int64(value))
        }
        let units: [(Double, String)] = [
            (1_000_000_000, "B"),
            (1_000_000, "M"),
            (1_000, "K")
        ]
        for (divisor, suffix) in units where magnitude >= divisor {
            let scaled = value / divisor
            let text = scaled >= 100 ? String(format: "%.0f", scaled) : String(format: "%.1f", scaled)
            if text.hasSuffix(".0") {
                return String(text.dropLast(2)) + suffix
            }
            return text + suffix
        }
        return String(Int64(value))
    }

    public static func currency(_ amount: Double, code: String = "USD") -> String {
        guard amount.isFinite else { return "—" }
        let sign = amount < 0 ? "-" : ""
        let scaled = Int64((abs(amount) * 100).rounded())
        let whole = scaled / 100
        let cents = Int(scaled % 100)
        let wholeText = grouped(whole)
        let numberText = cents == 0 ? wholeText : "\(wholeText).\(String(format: "%02d", cents))"
        switch code.uppercased() {
        case "USD":
            return sign + "$" + numberText
        case "CNY":
            return sign + "¥" + numberText
        default:
            return sign + numberText + " " + code.uppercased()
        }
    }

    public static func resetCountdown(from now: Date, to target: Date?) -> String? {
        guard let target else { return nil }
        let interval = target.timeIntervalSince(now)
        guard interval.isFinite, interval >= 60 else { return "soon" }
        let minutes = Int(interval / 60)
        if minutes < 60 {
            return "\(minutes)m"
        }
        let hours = minutes / 60
        if hours < 24 {
            return "\(hours)h \(minutes % 60)m"
        }
        return "\(hours / 24)d \(hours % 24)h"
    }

    private static func grouped(_ value: Int64) -> String {
        let digits = String(value)
        guard digits.count > 3 else { return digits }
        var result = ""
        for (offset, character) in digits.enumerated() {
            if offset > 0, (digits.count - offset) % 3 == 0 {
                result.append(",")
            }
            result.append(character)
        }
        return result
    }
}
