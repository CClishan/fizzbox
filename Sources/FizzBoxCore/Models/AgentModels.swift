import Foundation

public enum AgentKind: String, Codable, Sendable, CaseIterable, Hashable {
    case claude
    case codex
    case antigravity
    case cursor
    case t3
    case generic

    public var displayName: String {
        switch self {
        case .claude: return "Claude Code"
        case .codex: return "Codex"
        case .antigravity: return "Antigravity"
        case .cursor: return "Cursor"
        case .t3: return "T3 Code"
        case .generic: return "AI Agent"
        }
    }

    public var shortTag: String {
        switch self {
        case .claude: return "CLAUDE"
        case .codex: return "CODEX"
        case .antigravity: return "AGY"
        case .cursor: return "CURSOR"
        case .t3: return "T3"
        case .generic: return "AGENT"
        }
    }

    public var defaultBundleID: String? {
        switch self {
        case .t3: return "com.t3tools.t3code"
        case .antigravity: return "com.google.antigravity"
        case .cursor: return "com.todesktop.230313mzl4w4u92"
        case .claude: return "com.mitchellh.ghostty"
        case .codex: return "com.mitchellh.ghostty"
        case .generic: return nil
        }
    }
}

public enum AgentStatus: String, Codable, Sendable, CaseIterable, Hashable {
    case onIt = "on_it"
    case teamWork = "team_work"
    case yourTurn = "your_turn"
    case overToYou = "over_to_you"
    case allSet = "all_set"
    case checkIn = "check_in"
    case stillThere = "still_there"
    case idle = "idle"

    public var priority: Int {
        switch self {
        case .yourTurn: return 100
        case .overToYou: return 90
        case .checkIn: return 80
        case .teamWork: return 65
        case .onIt: return 60
        case .stillThere: return 40
        case .allSet: return 20
        case .idle: return 0
        }
    }

    public var isUrgent: Bool {
        switch self {
        case .yourTurn, .overToYou, .checkIn:
            return true
        case .onIt, .teamWork, .allSet, .stillThere, .idle:
            return false
        }
    }

    public var isAskingUser: Bool {
        self == .yourTurn || self == .overToYou
    }

    public var isActiveWork: Bool {
        switch self {
        case .onIt, .teamWork, .yourTurn, .overToYou, .checkIn, .stillThere:
            return true
        case .allSet, .idle:
            return false
        }
    }

    public var headlineTop: String {
        switch self {
        case .onIt: return "on"
        case .teamWork: return "team"
        case .yourTurn: return "your"
        case .overToYou: return "over"
        case .allSet: return "all"
        case .checkIn: return "check"
        case .stillThere: return "still"
        case .idle: return "all"
        }
    }

    public var headlineBottom: String {
        switch self {
        case .onIt: return "it."
        case .teamWork: return "work."
        case .yourTurn: return "turn."
        case .overToYou: return "to you."
        case .allSet: return "set."
        case .checkIn: return "in."
        case .stillThere: return "there?"
        case .idle: return "quiet."
        }
    }

    public var chineseLabel: String {
        switch self {
        case .onIt: return "在跑"
        case .teamWork: return "子代理在跑"
        case .yourTurn: return "轮到你了"
        case .overToYou: return "等你回答"
        case .allSet: return "跑完了"
        case .checkIn: return "这轮失败"
        case .stillThere: return "状态未知"
        case .idle: return "待机"
        }
    }

    public func label(in language: AppLanguage) -> String {
        guard language == .en else { return chineseLabel }
        switch self {
        case .onIt: return "Working"
        case .teamWork: return "Team Work"
        case .yourTurn: return "Your Turn"
        case .overToYou: return "Waiting"
        case .allSet: return "All Set"
        case .checkIn: return "Failed"
        case .stillThere: return "Unknown"
        case .idle: return "Idle"
        }
    }
}

public enum SessionSource: String, Codable, Sendable, Hashable {
    case t3Code
    case claudeHook
    case codexLocal
    case antigravityLocal
    case cursorHook
    case customHTTP
    case demo
}

public struct AgentSession: Identifiable, Codable, Sendable, Equatable, Hashable {
    public let id: String
    public var agent: AgentKind
    public var source: SessionSource
    public var status: AgentStatus
    public var title: String
    public var projectName: String?
    public var promptSummary: String?
    public var startedAt: Date
    public var updatedAt: Date
    public var completedAt: Date?
    public var durationSeconds: Int?
    public var orchestratedByT3: Bool
    public var isSubagent: Bool
    public var activeSubagentCount: Int?
    public var targetBundleID: String?
    public var workspacePath: String?

    public init(
        id: String,
        agent: AgentKind,
        source: SessionSource,
        status: AgentStatus,
        title: String,
        projectName: String? = nil,
        promptSummary: String? = nil,
        startedAt: Date = Date(),
        updatedAt: Date = Date(),
        completedAt: Date? = nil,
        durationSeconds: Int? = nil,
        orchestratedByT3: Bool = false,
        isSubagent: Bool = false,
        activeSubagentCount: Int? = nil,
        targetBundleID: String? = nil,
        workspacePath: String? = nil
    ) {
        self.id = id
        self.agent = agent
        self.source = source
        self.status = status
        self.title = title
        self.projectName = projectName
        self.promptSummary = promptSummary
        self.startedAt = startedAt
        self.updatedAt = updatedAt
        self.completedAt = completedAt
        self.durationSeconds = durationSeconds
        self.orchestratedByT3 = orchestratedByT3
        self.isSubagent = isSubagent
        self.activeSubagentCount = activeSubagentCount
        self.targetBundleID = targetBundleID
        self.workspacePath = workspacePath
    }

    public func elapsedSeconds(at now: Date = Date()) -> Int {
        if let durationSeconds, status == .allSet || status == .checkIn {
            return max(0, durationSeconds)
        }
        let end = completedAt ?? now
        return max(0, Int(end.timeIntervalSince(startedAt)))
    }

    public func formattedDuration(at now: Date = Date()) -> String {
        let secs = elapsedSeconds(at: now)
        if secs < 60 {
            return "<1m"
        }
        let mins = secs / 60
        if mins < 60 {
            return "\(mins)m"
        }
        let hours = mins / 60
        let remMins = mins % 60
        return remMins == 0 ? "\(hours)h" : "\(hours)h \(remMins)m"
    }

    public func statusTimePhrase(at now: Date = Date()) -> String {
        let dur = formattedDuration(at: now)
        switch status {
        case .allSet, .checkIn:
            return "took \(dur)"
        default:
            return "\(dur) so far"
        }
    }

    public var activeSubagentSummary: String? {
        guard let activeSubagentCount, activeSubagentCount > 0 else { return nil }
        return activeSubagentCount == 1 ? "1 subagent" : "\(activeSubagentCount) subagents"
    }
}

public struct DailyStats: Codable, Sendable, Equatable {
    public var completedCount: Int
    public var askedYouCount: Int
    public var activeSessionsToday: Int
    public var cpuUsagePercent: Int

    public init(
        completedCount: Int = 0,
        askedYouCount: Int = 0,
        activeSessionsToday: Int = 0,
        cpuUsagePercent: Int = 0
    ) {
        self.completedCount = completedCount
        self.askedYouCount = askedYouCount
        self.activeSessionsToday = activeSessionsToday
        self.cpuUsagePercent = cpuUsagePercent
    }
}

public struct FizzBoxSnapshot: Codable, Sendable, Equatable {
    public var generatedAt: Date
    public var sessions: [AgentSession]
    public var selectedSessionID: String?
    public var preferences: FizzBoxPreferences?
    public var stats: DailyStats
    public var serverPort: Int
    public var lanURL: String?
    public var pairingCode: String
    public var usage: UsageDashboardSnapshot? = nil

    public init(
        generatedAt: Date = Date(),
        sessions: [AgentSession] = [],
        selectedSessionID: String? = nil,
        preferences: FizzBoxPreferences? = nil,
        stats: DailyStats = DailyStats(),
        serverPort: Int = 41731,
        lanURL: String? = nil,
        pairingCode: String = "000000",
        usage: UsageDashboardSnapshot? = nil
    ) {
        self.generatedAt = generatedAt
        self.sessions = sessions
        self.selectedSessionID = selectedSessionID
        self.preferences = preferences
        self.stats = stats
        self.serverPort = serverPort
        self.lanURL = lanURL
        self.pairingCode = pairingCode
        self.usage = usage
    }

    public var activeSession: AgentSession? {
        if let selectedSessionID,
           let matched = sessions.first(where: { $0.id == selectedSessionID }) {
            return matched
        }
        return sessions.first
    }

    public var workingCount: Int {
        sessions.filter { $0.status == .onIt || $0.status == .teamWork }.count
    }

    public func hasSameDisplayState(as other: FizzBoxSnapshot) -> Bool {
        sessions == other.sessions
            && selectedSessionID == other.selectedSessionID
            && preferences == other.preferences
            && stats == other.stats
            && serverPort == other.serverPort
            && lanURL == other.lanURL
            && pairingCode == other.pairingCode
            && usage == other.usage
    }

    public var needsAttentionCount: Int {
        sessions.filter { $0.status.isUrgent }.count
    }

    public var isIdle: Bool {
        sessions.isEmpty
    }
}

public struct IngestEvent: Codable, Sendable, Equatable {
    public var sessionId: String?
    public var agent: String?
    public var event: String?
    public var status: String?
    public var title: String?
    public var projectName: String?
    public var promptSummary: String?
    public var cwd: String?
    public var toolName: String?
    public var timestamp: Date?
    public var targetBundleId: String?

    public init(
        sessionId: String? = nil,
        agent: String? = nil,
        event: String? = nil,
        status: String? = nil,
        title: String? = nil,
        projectName: String? = nil,
        promptSummary: String? = nil,
        cwd: String? = nil,
        toolName: String? = nil,
        timestamp: Date? = nil,
        targetBundleId: String? = nil
    ) {
        self.sessionId = sessionId
        self.agent = agent
        self.event = event
        self.status = status
        self.title = title
        self.projectName = projectName
        self.promptSummary = promptSummary
        self.cwd = cwd
        self.toolName = toolName
        self.timestamp = timestamp
        self.targetBundleId = targetBundleId
    }
}

public struct HookStatus: Codable, Sendable, Equatable {
    public var claudeInstalled: Bool
    public var cursorInstalled: Bool
    public var t3DatabaseFound: Bool
    public var codexDatabaseFound: Bool
    public var antigravityDatabaseFound: Bool
    public var orcaSessionsFound: Bool
    public var lastMessage: String?

    public init(
        claudeInstalled: Bool = false,
        cursorInstalled: Bool = false,
        t3DatabaseFound: Bool = false,
        codexDatabaseFound: Bool = false,
        antigravityDatabaseFound: Bool = false,
        orcaSessionsFound: Bool = false,
        lastMessage: String? = nil
    ) {
        self.claudeInstalled = claudeInstalled
        self.cursorInstalled = cursorInstalled
        self.t3DatabaseFound = t3DatabaseFound
        self.codexDatabaseFound = codexDatabaseFound
        self.antigravityDatabaseFound = antigravityDatabaseFound
        self.orcaSessionsFound = orcaSessionsFound
        self.lastMessage = lastMessage
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        claudeInstalled = try container.decodeIfPresent(Bool.self, forKey: .claudeInstalled) ?? false
        cursorInstalled = try container.decodeIfPresent(Bool.self, forKey: .cursorInstalled) ?? false
        t3DatabaseFound = try container.decodeIfPresent(Bool.self, forKey: .t3DatabaseFound) ?? false
        codexDatabaseFound = try container.decodeIfPresent(Bool.self, forKey: .codexDatabaseFound) ?? false
        antigravityDatabaseFound = try container.decodeIfPresent(Bool.self, forKey: .antigravityDatabaseFound) ?? false
        orcaSessionsFound = try container.decodeIfPresent(Bool.self, forKey: .orcaSessionsFound) ?? false
        lastMessage = try container.decodeIfPresent(String.self, forKey: .lastMessage)
    }

    public func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(claudeInstalled, forKey: .claudeInstalled)
        try container.encode(cursorInstalled, forKey: .cursorInstalled)
        try container.encode(t3DatabaseFound, forKey: .t3DatabaseFound)
        try container.encode(codexDatabaseFound, forKey: .codexDatabaseFound)
        try container.encode(antigravityDatabaseFound, forKey: .antigravityDatabaseFound)
        try container.encode(orcaSessionsFound, forKey: .orcaSessionsFound)
        try container.encodeIfPresent(lastMessage, forKey: .lastMessage)
    }

    private enum CodingKeys: String, CodingKey {
        case claudeInstalled
        case cursorInstalled
        case t3DatabaseFound
        case codexDatabaseFound
        case antigravityDatabaseFound
        case orcaSessionsFound
        case lastMessage
    }
}
