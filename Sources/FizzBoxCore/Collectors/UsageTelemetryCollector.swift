import Foundation

public final class UsageTelemetryCollector: @unchecked Sendable {
    public let codexDBPath: String
    public let codexSessionsDir: String
    public let claudeProjectsDir: String
    public let t3DBPath: String
    public let cursorStateDBPath: String
    public let antigravitySummariesDBPath: String
    private let scanDefaultAntigravityDatabases: Bool

    private let lock = NSLock()
    private let codexConnection: PersistentSQLiteConnection
    private let t3Connection: PersistentSQLiteConnection
    private let cursorConnection: PersistentSQLiteConnection

    private var codexThreadsCache: CodexThreadsCache?
    private var t3TurnsCache: T3TurnsCache?
    private var cursorPlanCache: CursorPlanCache?
    private var claudeFileCache: [String: ClaudeFileEntry] = [:]
    private var rolloutCache: [String: CodexRolloutEntry] = [:]

    public init(
        codexDBPath: String? = nil,
        codexSessionsDir: String? = nil,
        claudeProjectsDir: String? = nil,
        t3DBPath: String? = nil,
        cursorStateDBPath: String? = nil,
        antigravitySummariesDBPath: String? = nil
    ) {
        let resolvedCodexDB = CollectorParsing.expandPath(
            codexDBPath ?? CollectorParsing.defaultHomePath(".codex/state_5.sqlite")
        )
        let resolvedSessions = CollectorParsing.expandPath(
            codexSessionsDir ?? CollectorParsing.defaultHomePath(".codex/sessions")
        )
        let resolvedClaude = CollectorParsing.expandPath(
            claudeProjectsDir ?? CollectorParsing.defaultHomePath(".claude/projects")
        )
        let resolvedT3 = CollectorParsing.expandPath(
            t3DBPath ?? CollectorParsing.defaultHomePath(".t3/userdata/statev2.sqlite")
        )
        let resolvedCursor = CollectorParsing.expandPath(
            cursorStateDBPath
                ?? CollectorParsing.defaultHomePath(
                    "Library/Application Support/Cursor/User/globalStorage/state.vscdb"
                )
        )
        let resolvedAntigravity = CollectorParsing.expandPath(
            antigravitySummariesDBPath
                ?? AntigravityCollector.defaultPrimaryDBPath
        )
        self.codexDBPath = resolvedCodexDB
        self.codexSessionsDir = resolvedSessions
        self.claudeProjectsDir = resolvedClaude
        self.t3DBPath = resolvedT3
        self.cursorStateDBPath = resolvedCursor
        self.antigravitySummariesDBPath = resolvedAntigravity
        self.scanDefaultAntigravityDatabases = antigravitySummariesDBPath == nil
        self.codexConnection = PersistentSQLiteConnection(path: resolvedCodexDB)
        self.t3Connection = PersistentSQLiteConnection(path: resolvedT3)
        self.cursorConnection = PersistentSQLiteConnection(path: resolvedCursor)
    }

    public func collect(now: Date = Date()) -> UsageDashboardSnapshot {
        lock.lock()
        defer { lock.unlock() }
        let bounds = TimeBounds(now: now)
        let grid = Self.dayGrid(endingAt: bounds.dayStart)
        let codexThreads = loadCodexThreads()
        let codexQuota = loadCodexQuota(now: now)
        let claudeFiles = loadClaudeFiles(now: now)
        let t3Turns = loadT3Turns(now: now)
        let cursorPlan = loadCursorPlan()

        var accums: [UsageProviderID: ProviderAccum] = [:]
        let claudeDetected = claudeFiles.detected

        if !codexThreads.isEmpty || codexQuota != nil {
            var codex = ProviderAccum()
            codex.detected = true
            let providerName = codexThreads
                .max { $0.updatedAt < $1.updatedAt }?
                .provider
            for thread in codexThreads {
                let rates = ModelRates.forModel(thread.model)
                let cost = rates.blendedCost(tokens: thread.tokens)
                codex.totals.add(
                    tokens: thread.tokens,
                    cost: cost,
                    date: thread.updatedAt,
                    bounds: bounds,
                    now: now
                )
            }
            let derivedPlan = Self.planLabel(fromProvider: providerName)
            if let quota = codexQuota, quota.hasRateLimits {
                codex.hasLiveQuota = true
                codex.planLabel = quota.planLabel ?? derivedPlan
                codex.balanceAmount = quota.credits
                codex.balanceCurrency = quota.credits == nil ? nil : "USD"
                codex.quotaResetCountText = UsageFormatter.resetCountdown(
                    from: now,
                    to: quota.primaryReset
                )
                var windows: [QuotaWindowMetric] = []
                if let used = quota.primaryUsed {
                    windows.append(
                        QuotaWindowMetric(
                            id: "codex-5h",
                            label: "5h",
                            remainingPercent: Self.remaining(used),
                            usedPercent: Self.clampPercent(used),
                            resetsAt: quota.primaryReset,
                            usedText: "\(Int(used.rounded()))% used",
                            isPrimaryWindow: true
                        )
                    )
                }
                if let used = quota.secondaryUsed {
                    windows.append(
                        QuotaWindowMetric(
                            id: "codex-weekly",
                            label: "Weekly",
                            remainingPercent: Self.remaining(used),
                            usedPercent: Self.clampPercent(used),
                            resetsAt: quota.secondaryReset,
                            usedText: "\(Int(used.rounded()))% used",
                            detailText: codex.planLabel
                        )
                    )
                }
                if windows.isEmpty {
                    windows = Self.activityWindows(
                        prefix: "codex",
                        totals: codex.totals,
                        primaryLabel: "5h",
                        secondaryLabel: "Weekly"
                    )
                }
                codex.windows = windows
            } else {
                codex.hasLiveQuota = false
                codex.planLabel = derivedPlan ?? "Local"
                codex.windows = Self.activityWindows(
                    prefix: "codex",
                    totals: codex.totals,
                    primaryLabel: "5h",
                    secondaryLabel: "Weekly",
                    detail: "Local activity"
                )
            }
            accums[.codex] = codex
        }

        if claudeDetected {
            var claude = ProviderAccum()
            claude.detected = true
            for entry in claudeFiles.entries {
                for event in entry.events {
                    claude.totals.add(
                        tokens: event.tokens,
                        cost: event.costUSD,
                        date: event.timestamp,
                        bounds: bounds,
                        now: now
                    )
                }
            }
            claude.hasLiveQuota = false
            claude.windows = Self.activityWindows(
                prefix: "claude",
                totals: claude.totals,
                primaryLabel: "5h",
                secondaryLabel: "Weekly",
                detail: "Local activity"
            )
            accums[.claudeCode] = claude
        }

        for turn in t3Turns {
            let lowerProvider = turn.provider.lowercased()
            let lowerModel = (turn.model ?? "").lowercased()
            let isAntigravity = lowerProvider.hasPrefix("antigravity")
            let isCursor = lowerProvider.contains("cursor")
            let isKimi = lowerProvider.contains("kimi") || lowerModel.contains("kimi")
            let isDeepSeek = lowerModel.contains("deepseek") || lowerProvider.contains("deepseek")
            let isClaude = lowerProvider.contains("claude")
                || lowerModel.contains("claude")
                || lowerProvider.contains("magpie")
            let isCodex = lowerProvider.contains("codex")

            let target: UsageProviderID?
            if isDeepSeek {
                target = .deepseek
            } else if isAntigravity {
                target = .antigravity
            } else if isCursor {
                target = .cursor
            } else if isKimi {
                target = .kimiCode
            } else if isClaude {
                target = claudeDetected ? nil : .claudeCode
            } else if isCodex {
                target = codexThreads.isEmpty ? .codex : nil
            } else {
                target = nil
            }
            guard let target else { continue }
            var accum = accums[target] ?? ProviderAccum()
            accum.detected = true
            accum.totals.add(
                tokens: turn.tokens,
                cost: turn.costUSD,
                date: turn.date,
                bounds: bounds,
                now: now
            )
            if target == .antigravity {
                let bucket = Self.antigravityBucket(model: turn.model)
                accum.subMonth[bucket, default: 0] += bounds.containsMonth(turn.date)
                    ? turn.tokens
                    : 0
                accum.subTotal[bucket, default: 0] += turn.tokens
            }
            accums[target] = accum
        }

        let antigravityDetected = FileManager.default.fileExists(atPath: antigravitySummariesDBPath)
            || (scanDefaultAntigravityDatabases
                && !AntigravityCollector.discoverDefaultDatabases().isEmpty)
        if antigravityDetected {
            var antigravity = accums[.antigravity] ?? ProviderAccum()
            antigravity.detected = true
            accums[.antigravity] = antigravity
        }

        if FileManager.default.fileExists(atPath: cursorStateDBPath) {
            var cursor = accums[.cursor] ?? ProviderAccum()
            cursor.detected = true
            cursor.planLabel = cursorPlan
            accums[.cursor] = cursor
        }

        if let antigravity = accums[.antigravity] {
            let geminiMonth = antigravity.subMonth["gemini"] ?? 0
            let claudeMonth = antigravity.subMonth["claude"] ?? 0
            let geminiTotal = antigravity.subTotal["gemini"] ?? 0
            let claudeTotal = antigravity.subTotal["claude"] ?? 0
            let shareBase = max(1, geminiMonth + claudeMonth)
            var windows: [QuotaWindowMetric] = [
                QuotaWindowMetric(
                    id: "antigravity-gemini",
                    label: "Gemini",
                    usedText: UsageFormatter.compactTokens(geminiMonth),
                    detailText: UsageFormatter.compactTokens(geminiTotal) + " total",
                    isPrimaryWindow: true
                ),
                QuotaWindowMetric(
                    id: "antigravity-claude",
                    label: "Claude/GPT",
                    usedText: UsageFormatter.compactTokens(claudeMonth),
                    detailText: "\(Int((Double(claudeMonth) / Double(shareBase) * 100).rounded()))% of 30d · "
                        + UsageFormatter.compactTokens(claudeTotal)
                )
            ]
            windows.append(
                contentsOf: Self.activityWindows(
                    prefix: "antigravity",
                    totals: antigravity.totals,
                    primaryLabel: "5h",
                    secondaryLabel: "7d",
                    detail: "Local activity"
                )
            )
            var updated = antigravity
            updated.hasLiveQuota = false
            updated.windows = windows
            accums[.antigravity] = updated
        }

        if let cursor = accums[.cursor] {
            var updated = cursor
            updated.windows = [
                QuotaWindowMetric(
                    id: "cursor-monthly",
                    label: "Monthly",
                    usedText: UsageFormatter.compactTokens(cursor.totals.month),
                    detailText: cursor.planLabel,
                    isPrimaryWindow: true
                )
            ]
            accums[.cursor] = updated
        }

        for provider in [UsageProviderID.kimiCode, .deepseek] {
            guard var accum = accums[provider] else { continue }
            accum.windows = [
                QuotaWindowMetric(
                    id: "\(provider.rawValue)-30d",
                    label: "30d",
                    usedText: UsageFormatter.compactTokens(accum.totals.month),
                    detailText: "Local activity",
                    isPrimaryWindow: true
                )
            ]
            accums[provider] = accum
        }

        let primaryProvider = accums
            .filter { $0.value.detected }
            .max { lhs, rhs in
                if lhs.value.totals.month != rhs.value.totals.month {
                    return lhs.value.totals.month < rhs.value.totals.month
                }
                return Self.providerOrder(lhs.key) > Self.providerOrder(rhs.key)
            }?
            .key

        let summaries = accums.compactMap { provider, accum -> ProviderUsageSummary? in
            guard accum.detected else { return nil }
            return ProviderUsageSummary(
                provider: provider,
                displayName: provider.displayName,
                planLabel: accum.planLabel,
                isPrimary: provider == primaryProvider,
                hasLiveQuota: accum.hasLiveQuota,
                windows: accum.windows,
                balanceAmount: accum.balanceAmount,
                balanceCurrency: accum.balanceCurrency,
                quotaResetCountText: accum.quotaResetCountText,
                latestTokens: accum.totals.latest,
                dayTokens: accum.totals.day,
                weekTokens: accum.totals.week,
                monthTokens: accum.totals.month,
                yearTokens: accum.totals.year,
                totalTokens: accum.totals.total,
                estimatedCost30dUSD: accum.totals.cost30d,
                estimatedCostLatestUSD: accum.totals.costLatest,
                dailyBuckets: grid.map { day in
                    let key = Int64(day.timeIntervalSince1970)
                    let bucket = accum.totals.daily[key] ?? (0, 0)
                    return DailyTokenBucket(dayStart: day, tokens: bucket.0, costUSD: bucket.1)
                },
                isDetected: true
            )
        }
        .sorted { lhs, rhs in
            if lhs.isPrimary != rhs.isPrimary { return lhs.isPrimary }
            if lhs.monthTokens != rhs.monthTokens { return lhs.monthTokens > rhs.monthTokens }
            return Self.providerOrder(lhs.provider) < Self.providerOrder(rhs.provider)
        }

        let totals = TokenPeriodTotals(
            day: summaries.reduce(0) { $0 + $1.dayTokens },
            week: summaries.reduce(0) { $0 + $1.weekTokens },
            month: summaries.reduce(0) { $0 + $1.monthTokens },
            year: summaries.reduce(0) { $0 + $1.yearTokens },
            allTime: summaries.reduce(0) { $0 + $1.totalTokens }
        )
        let heatmap = grid.indices.map { index -> DailyTokenBucket in
            let day = grid[index]
            var tokens = Int64(0)
            var cost = 0.0
            for summary in summaries {
                guard summary.dailyBuckets.indices.contains(index) else { continue }
                let bucket = summary.dailyBuckets[index]
                tokens += bucket.tokens
                cost += bucket.costUSD
            }
            return DailyTokenBucket(dayStart: day, tokens: tokens, costUSD: cost)
        }
        return UsageDashboardSnapshot(
            updatedAt: now,
            isDemoData: false,
            providers: summaries,
            totals: totals,
            dailyHeatmap: heatmap
        )
    }

    private func loadCodexThreads() -> [CodexThreadRecord] {
        let fingerprint = SQLiteDatabaseFingerprint(path: codexDBPath)
        guard fingerprint.databaseExists else {
            codexThreadsCache = nil
            return []
        }
        if let cached = codexThreadsCache, cached.fingerprint == fingerprint {
            return cached.threads
        }
        let columns = codexConnection.tableColumns("threads")
        guard columns.contains("id") else {
            codexThreadsCache = nil
            return []
        }
        var selected = ["id"]
        for name in ["created_at", "updated_at", "tokens_used", "model", "model_provider"] {
            if columns.contains(name) {
                selected.append(name)
            }
        }
        guard columns.contains("created_at") || columns.contains("updated_at") else {
            codexThreadsCache = nil
            return []
        }
        let indexes = Dictionary(uniqueKeysWithValues: selected.enumerated().map { ($1, Int32($0)) })
        let sql = "SELECT \(selected.joined(separator: ", ")) FROM threads"
        var threads: [CodexThreadRecord] = []
        codexConnection.queryEach(sql, row: { row in
            guard let id = row.text(indexes["id"] ?? 0) else { return }
            let createdAt = indexes["created_at"].flatMap { row.double($0) }
                .flatMap { CollectorParsing.date(fromUnixNumber: $0) }
            let updatedAt = indexes["updated_at"].flatMap { row.double($0) }
                .flatMap { CollectorParsing.date(fromUnixNumber: $0) }
            guard let date = updatedAt ?? createdAt else { return }
            let tokens = indexes["tokens_used"].flatMap { row.int($0) } ?? 0
            threads.append(
                CodexThreadRecord(
                    id: id,
                    createdAt: createdAt ?? date,
                    updatedAt: date,
                    tokens: max(0, tokens),
                    model: indexes["model"].flatMap { row.text($0) },
                    provider: indexes["model_provider"].flatMap { row.text($0) }
                )
            )
        })
        codexThreadsCache = CodexThreadsCache(fingerprint: fingerprint, threads: threads)
        return threads
    }

    private func loadCodexQuota(now: Date) -> CodexQuotaRecord? {
        let files = Self.recentRolloutFiles(in: codexSessionsDir, limit: 24)
        var newest: CodexQuotaRecord?
        for file in files {
            let entry: CodexRolloutEntry
            if let cached = rolloutCache[file.path],
               cached.modifiedAt == file.modifiedAt,
               cached.size == file.size {
                entry = cached
            } else {
                let quota = Self.parseCodexQuota(path: file.path, size: file.size, now: now)
                entry = CodexRolloutEntry(
                    modifiedAt: file.modifiedAt,
                    size: file.size,
                    quota: quota
                )
                rolloutCache[file.path] = entry
            }
            if let quota = entry.quota, quota.hasRateLimits {
                newest = quota
                break
            }
        }
        if rolloutCache.count > 64 {
            let keys = Set(files.map(\.path))
            rolloutCache = rolloutCache.filter { keys.contains($0.key) }
        }
        return newest
    }

    private func loadClaudeFiles(now: Date) -> ClaudeFilesResult {
        let root = URL(fileURLWithPath: claudeProjectsDir, isDirectory: true)
        guard FileManager.default.fileExists(atPath: claudeProjectsDir),
              let enumerator = FileManager.default.enumerator(
                at: root,
                includingPropertiesForKeys: [
                    .isRegularFileKey,
                    .contentModificationDateKey,
                    .fileSizeKey
                ],
                options: [.skipsHiddenFiles]
              ) else {
            claudeFileCache = [:]
            return ClaudeFilesResult(entries: [], detected: false)
        }

        var entries: [ClaudeFileEntry] = []
        var seen: Set<String> = []
        for case let url as URL in enumerator {
            guard url.pathExtension == "jsonl" else { continue }
            let values = try? url.resourceValues(forKeys: [
                .isRegularFileKey,
                .contentModificationDateKey,
                .fileSizeKey
            ])
            guard values?.isRegularFile == true else { continue }
            let modifiedAt = Int64((values?.contentModificationDate?.timeIntervalSince1970 ?? 0) * 1_000)
            let size = Int64(values?.fileSize ?? 0)
            let path = url.path
            seen.insert(path)
            if let cached = claudeFileCache[path],
               cached.modifiedAt == modifiedAt,
               cached.size == size {
                entries.append(cached)
                continue
            }
            let events = Self.parseClaudeFile(path: path, modifiedAt: values?.contentModificationDate)
            let entry = ClaudeFileEntry(
                path: path,
                modifiedAt: modifiedAt,
                size: size,
                events: events
            )
            claudeFileCache[path] = entry
            entries.append(entry)
        }
        claudeFileCache = claudeFileCache.filter { seen.contains($0.key) }
        return ClaudeFilesResult(entries: entries, detected: !seen.isEmpty)
    }

    private func loadT3Turns(now: Date) -> [T3TurnRecord] {
        let fingerprint = SQLiteDatabaseFingerprint(path: t3DBPath)
        guard fingerprint.databaseExists else {
            t3TurnsCache = nil
            return []
        }
        if let cached = t3TurnsCache, cached.fingerprint == fingerprint {
            return cached.turns
        }
        var tables: Set<String> = []
        t3Connection.queryEach(
            "SELECT name FROM sqlite_master WHERE type = 'table'",
            row: { row in
                if let name = row.text(0) {
                    tables.insert(name)
                }
            }
        )
        let turnsTable = "orchestration_v2_projection_provider_turns"
        let sessionsTable = "orchestration_v2_projection_provider_sessions"
        guard tables.contains(turnsTable), tables.contains(sessionsTable) else {
            t3TurnsCache = nil
            return []
        }

        var sessionInfo: [String: (provider: String, model: String?)] = [:]
        let sessionColumns = t3Connection.tableColumns(sessionsTable)
        if sessionColumns.contains("thread_id"), sessionColumns.contains("provider") {
            let hasModel = sessionColumns.contains("model")
            let hasPayload = sessionColumns.contains("payload_json")
            var selected = ["thread_id", "provider"]
            if hasModel { selected.append("model") }
            if hasPayload { selected.append("payload_json") }
            let indexes = Dictionary(
                uniqueKeysWithValues: selected.enumerated().map { ($1, Int32($0)) }
            )
            t3Connection.queryEach(
                "SELECT \(selected.joined(separator: ", ")) FROM \(sessionsTable)",
                row: { row in
                    guard let threadID = row.text(indexes["thread_id"] ?? 0),
                          let provider = row.text(indexes["provider"] ?? 1) else {
                        return
                    }
                    var model = indexes["model"].flatMap { row.text($0) }
                    if let payloadIndex = indexes["payload_json"],
                       let payload = CollectorParsing.jsonObject(
                           from: row.text(payloadIndex).flatMap { $0.data(using: .utf8) }
                       ) {
                        if let direct = payload["model"] as? String, !direct.isEmpty {
                            model = direct
                        } else if model == nil {
                            model = CollectorParsing.string(in: payload, keys: ["model"], maxDepth: 2)
                        }
                    }
                    if let existing = sessionInfo[threadID], existing.model != nil {
                        return
                    }
                    sessionInfo[threadID] = (provider, model)
                }
            )
        }

        var turns: [T3TurnRecord] = []
        let turnColumns = t3Connection.tableColumns(turnsTable)
        guard turnColumns.contains("payload_json") else {
            t3TurnsCache = nil
            return []
        }
        var selected = ["payload_json"]
        for name in ["thread_id", "started_at", "completed_at"] {
            if turnColumns.contains(name) {
                selected.append(name)
            }
        }
        let indexes = Dictionary(uniqueKeysWithValues: selected.enumerated().map { ($1, Int32($0)) })
        t3Connection.queryEach(
            "SELECT \(selected.joined(separator: ", ")) FROM \(turnsTable)",
            row: { row in
                guard let payloadIndex = indexes["payload_json"],
                      let payload = CollectorParsing.jsonObject(
                          from: row.text(payloadIndex).flatMap { $0.data(using: .utf8) }
                      ) else {
                    return
                }
                let threadID = indexes["thread_id"].flatMap { row.text($0) }
                let session = threadID.flatMap { sessionInfo[$0] }
                var provider = session?.provider
                if let native = payload["nativeTurnRef"] as? [String: Any],
                   let driver = native["driver"] as? String,
                   provider == nil {
                    provider = driver
                }
                if provider == nil, let direct = payload["provider"] as? String {
                    provider = direct
                }
                guard let provider, !provider.isEmpty else { return }

                let startedAt = indexes["started_at"].flatMap { row.text($0) }
                    .flatMap { CollectorParsing.date(from: $0) }
                let completedAt = indexes["completed_at"].flatMap { row.text($0) }
                    .flatMap { CollectorParsing.date(from: $0) }
                let payloadStarted = CollectorParsing.date(from: payload["startedAt"] as? String)
                let payloadCompleted = CollectorParsing.date(from: payload["completedAt"] as? String)
                let date = completedAt ?? startedAt ?? payloadCompleted ?? payloadStarted ?? now

                var model = session?.model
                var tokens = Int64(0)
                var cost = 0.0
                if let usage = payload["turnTokenUsage"] as? [String: Any] {
                    let input = Self.intValue(usage["inputTokens"])
                    let cached = Self.intValue(usage["cachedInputTokens"])
                    let cacheCreation = Self.intValue(usage["cacheCreationTokens"])
                    let output = Self.intValue(usage["outputTokens"])
                    if model == nil, let models = usage["models"] as? [String], let first = models.first {
                        model = first
                    }
                    tokens = max(input, cached) + cacheCreation + output
                    let rates = ModelRates.forModel(model)
                    cost = rates.turnCost(
                        input: max(input, cached),
                        cached: min(cached, max(input, cached)),
                        cacheCreation: cacheCreation,
                        output: output
                    )
                } else if let usage = payload["tokenUsage"] as? [String: Any] {
                    let input = Self.intValue(usage["inputTokens"])
                    let cached = Self.intValue(usage["cachedInputTokens"])
                    let output = Self.intValue(usage["outputTokens"])
                    let used = Self.intValue(usage["usedTokens"])
                    if input > 0 || output > 0 {
                        tokens = max(input, cached) + output
                        let rates = ModelRates.forModel(model)
                        cost = rates.turnCost(
                            input: max(input, cached),
                            cached: min(cached, max(input, cached)),
                            cacheCreation: 0,
                            output: output
                        )
                    } else {
                        tokens = used
                        cost = ModelRates.forModel(model).blendedCost(tokens: used)
                    }
                }
                guard tokens > 0 else { return }
                turns.append(
                    T3TurnRecord(
                        provider: provider,
                        model: model,
                        date: date,
                        tokens: tokens,
                        costUSD: cost
                    )
                )
            }
        )
        t3TurnsCache = T3TurnsCache(fingerprint: fingerprint, turns: turns)
        return turns
    }

    private func loadCursorPlan() -> String? {
        let fingerprint = SQLiteDatabaseFingerprint(path: cursorStateDBPath)
        guard fingerprint.databaseExists else {
            cursorPlanCache = nil
            return nil
        }
        if let cached = cursorPlanCache, cached.fingerprint == fingerprint {
            return cached.plan
        }
        let columns = cursorConnection.tableColumns("ItemTable")
        guard columns.contains("key"), columns.contains("value") else {
            cursorPlanCache = nil
            return nil
        }
        var raw: String?
        cursorConnection.queryEach(
            "SELECT value FROM ItemTable WHERE key = ? LIMIT 1",
            bindings: [.text("cursorAuth/stripeMembershipType")],
            row: { row in
                raw = row.text(0)
            }
        )
        let plan = Self.cursorPlanLabel(raw)
        cursorPlanCache = CursorPlanCache(fingerprint: fingerprint, plan: plan)
        return plan
    }

    private static func dayGrid(endingAt dayStart: Date) -> [Date] {
        let calendar = Calendar.current
        return (0..<252).map { offset in
            calendar.date(byAdding: .day, value: offset - 251, to: dayStart) ?? dayStart
        }
    }

    private static func providerOrder(_ provider: UsageProviderID) -> Int {
        UsageProviderID.allCases.firstIndex(of: provider) ?? 99
    }

    private static func activityWindows(
        prefix: String,
        totals: AggregatedTokens,
        primaryLabel: String,
        secondaryLabel: String,
        detail: String? = nil
    ) -> [QuotaWindowMetric] {
        [
            QuotaWindowMetric(
                id: "\(prefix)-\(primaryLabel.lowercased())",
                label: primaryLabel,
                usedText: UsageFormatter.compactTokens(totals.last5h),
                detailText: detail,
                isPrimaryWindow: true
            ),
            QuotaWindowMetric(
                id: "\(prefix)-\(secondaryLabel.lowercased())",
                label: secondaryLabel,
                usedText: UsageFormatter.compactTokens(totals.last7d),
                detailText: detail
            )
        ]
    }

    private static func planLabel(fromProvider provider: String?) -> String? {
        guard let provider else { return nil }
        let trimmed = provider.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }
        let lowered = trimmed.lowercased()
        if lowered == "openai" || lowered.contains("magpie") {
            return "Local"
        }
        let spaced = trimmed.replacingOccurrences(of: "-", with: " ")
            .replacingOccurrences(of: "_", with: " ")
        return spaced.prefix(1).uppercased() + spaced.dropFirst()
    }

    private static func cursorPlanLabel(_ raw: String?) -> String? {
        guard var raw else { return nil }
        raw = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        if raw.hasPrefix("\""), raw.hasSuffix("\""), raw.count >= 2 {
            raw = String(raw.dropFirst().dropLast())
        }
        let lowered = raw.lowercased()
        switch lowered {
        case "pro": return "Pro"
        case "pro_plus", "proplus": return "Pro+"
        case "free", "hobby": return "Free"
        case "business": return "Business"
        case "team": return "Business"
        case "enterprise": return "Enterprise"
        default:
            guard !raw.isEmpty else { return nil }
            return raw.prefix(1).uppercased() + raw.dropFirst()
        }
    }

    private static func clampPercent(_ value: Double) -> Double {
        min(100, max(0, value))
    }

    private static func remaining(_ used: Double) -> Double {
        100 - clampPercent(used)
    }

    private static func antigravityBucket(model: String?) -> String {
        let lowered = (model ?? "").lowercased()
        if lowered.contains("claude") || lowered.contains("gpt") {
            return "claude"
        }
        return "gemini"
    }

    private static func intValue(_ value: Any?) -> Int64 {
        switch value {
        case let number as NSNumber:
            return number.int64Value
        case let string as String:
            return Int64(string) ?? 0
        default:
            return 0
        }
    }

    private static func doubleValue(_ value: Any?) -> Double? {
        switch value {
        case let number as NSNumber:
            return number.doubleValue
        case let string as String:
            return Double(string)
        default:
            return nil
        }
    }

    private static func recentRolloutFiles(in directory: String, limit: Int) -> [RolloutFile] {
        let root = URL(fileURLWithPath: directory, isDirectory: true)
        guard let enumerator = FileManager.default.enumerator(
            at: root,
            includingPropertiesForKeys: [
                .isRegularFileKey,
                .contentModificationDateKey,
                .fileSizeKey
            ],
            options: [.skipsHiddenFiles]
        ) else {
            return []
        }
        var files: [RolloutFile] = []
        for case let url as URL in enumerator {
            guard url.pathExtension == "jsonl" else { continue }
            let values = try? url.resourceValues(forKeys: [
                .isRegularFileKey,
                .contentModificationDateKey,
                .fileSizeKey
            ])
            guard values?.isRegularFile == true else { continue }
            files.append(
                RolloutFile(
                    path: url.path,
                    modifiedAt: values?.contentModificationDate?.timeIntervalSince1970 ?? 0,
                    size: Int64(values?.fileSize ?? 0)
                )
            )
        }
        files.sort { lhs, rhs in
            if lhs.modifiedAt != rhs.modifiedAt { return lhs.modifiedAt > rhs.modifiedAt }
            return lhs.path > rhs.path
        }
        return Array(files.prefix(limit))
    }

    private static func parseCodexQuota(path: String, size: Int64, now: Date) -> CodexQuotaRecord? {
        guard let data = readTail(path: path, size: size, limit: 65_536) else { return nil }
        let marker = Data("\"rate_limits\"".utf8)
        let lines = data.split(separator: 0x0A, omittingEmptySubsequences: true)
        for line in lines.reversed() {
            guard line.range(of: marker) != nil else { continue }
            guard let object = CollectorParsing.jsonObject(from: Data(line)) else { continue }
            guard let payload = object["payload"] as? [String: Any],
                  let rateLimits = payload["rate_limits"] as? [String: Any] else {
                continue
            }
            let primary = rateLimits["primary"] as? [String: Any]
            let secondary = rateLimits["secondary"] as? [String: Any]
            let creditsObject = rateLimits["credits"] as? [String: Any]
            let planType = rateLimits["plan_type"] as? String
            let primaryUsed = primary.flatMap { doubleValue($0["used_percent"]) }
            let secondaryUsed = secondary.flatMap { doubleValue($0["used_percent"]) }
            let credits = creditsObject.flatMap { creditBalance($0["balance"]) }
            let hasRateLimits = primaryUsed != nil
                || secondaryUsed != nil
                || credits != nil
                || planType != nil
            guard hasRateLimits else { continue }
            return CodexQuotaRecord(
                planLabel: codexPlanLabel(planType),
                primaryUsed: primaryUsed,
                primaryReset: primary.flatMap { resetDate($0, now: now) },
                secondaryUsed: secondaryUsed,
                secondaryReset: secondary.flatMap { resetDate($0, now: now) },
                credits: credits,
                hasRateLimits: true
            )
        }
        return nil
    }

    private static func codexPlanLabel(_ raw: String?) -> String? {
        guard let raw else { return nil }
        switch raw.lowercased() {
        case "pro": return "Pro 200"
        case "plus": return "Plus"
        case "team": return "Team"
        case "business": return "Business"
        case "free": return "Free"
        case "enterprise": return "Enterprise"
        default: return raw.prefix(1).uppercased() + raw.dropFirst()
        }
    }

    private static func resetDate(_ object: [String: Any], now: Date) -> Date? {
        if let date = CollectorParsing.date(from: object["resets_at"]) {
            return date
        }
        if let seconds = doubleValue(object["resets_in_seconds"]) {
            return now.addingTimeInterval(seconds)
        }
        return nil
    }

    private static func creditBalance(_ value: Any?) -> Double? {
        guard let value else { return nil }
        if let number = value as? NSNumber {
            return number.doubleValue
        }
        guard var text = value as? String else { return nil }
        text = text.replacingOccurrences(of: ",", with: "")
        text = text.replacingOccurrences(of: "$", with: "")
        text = text.replacingOccurrences(of: "¥", with: "")
        text = text.trimmingCharacters(in: .whitespacesAndNewlines)
        return Double(text)
    }

    private static func readTail(path: String, size: Int64, limit: Int) -> Data? {
        guard let handle = FileHandle(forReadingAtPath: path) else { return nil }
        defer { try? handle.close() }
        let offset = max(0, size - Int64(limit))
        do {
            try handle.seek(toOffset: UInt64(offset))
            return try handle.readToEnd()
        } catch {
            return nil
        }
    }

    private static func parseClaudeFile(path: String, modifiedAt: Date?) -> [UsageEvent] {
        guard let data = FileManager.default.contents(atPath: path) else { return [] }
        let marker = Data("\"usage\"".utf8)
        let fallbackDate = modifiedAt ?? Date()
        var deduped: [String: UsageEvent] = [:]
        var order: [String] = []
        var lineIndex = 0
        for line in data.split(separator: 0x0A, omittingEmptySubsequences: true) {
            lineIndex += 1
            guard line.range(of: marker) != nil else { continue }
            guard let object = CollectorParsing.jsonObject(from: Data(line)) else { continue }
            guard let message = object["message"] as? [String: Any],
                  let usage = message["usage"] as? [String: Any] else {
                continue
            }
            if let type = object["type"] as? String, type != "assistant" {
                continue
            }
            let input = intValue(usage["input_tokens"])
            let output = intValue(usage["output_tokens"])
            let cacheRead = intValue(usage["cache_read_input_tokens"])
            let cacheCreation = intValue(usage["cache_creation_input_tokens"])
            let tokens = input + output + cacheRead + cacheCreation
            guard tokens > 0 else { continue }
            let model = message["model"] as? String
            let rates = ModelRates.forModel(model)
            let cost = rates.claudeCost(
                input: input,
                output: output,
                cacheRead: cacheRead,
                cacheCreation: cacheCreation
            )
            let timestamp = CollectorParsing.date(from: object["timestamp"] as? String)
                ?? CollectorParsing.date(from: object["timestamp"])
                ?? fallbackDate
            let messageID = (message["id"] as? String).flatMap { $0.isEmpty ? nil : $0 }
            let requestID = (object["requestId"] as? String).flatMap { $0.isEmpty ? nil : $0 }
            let key = messageID ?? requestID ?? "line-\(lineIndex)"
            let event = UsageEvent(
                timestamp: timestamp,
                tokens: tokens,
                costUSD: cost,
                model: model
            )
            if let existing = deduped[key] {
                if event.tokens > existing.tokens {
                    deduped[key] = event
                }
            } else {
                deduped[key] = event
                order.append(key)
            }
        }
        return order.compactMap { deduped[$0] }
    }
}

private struct RolloutFile {
    let path: String
    let modifiedAt: TimeInterval
    let size: Int64
}

private struct CodexQuotaRecord {
    let planLabel: String?
    let primaryUsed: Double?
    let primaryReset: Date?
    let secondaryUsed: Double?
    let secondaryReset: Date?
    let credits: Double?
    let hasRateLimits: Bool
}

private struct CodexRolloutEntry {
    let modifiedAt: TimeInterval
    let size: Int64
    let quota: CodexQuotaRecord?
}

private struct CodexThreadRecord {
    let id: String
    let createdAt: Date
    let updatedAt: Date
    let tokens: Int64
    let model: String?
    let provider: String?
}

private struct CodexThreadsCache {
    let fingerprint: SQLiteDatabaseFingerprint
    let threads: [CodexThreadRecord]
}

private struct UsageEvent {
    let timestamp: Date
    let tokens: Int64
    let costUSD: Double
    let model: String?
}

private struct ClaudeFileEntry {
    let path: String
    let modifiedAt: Int64
    let size: Int64
    let events: [UsageEvent]
}

private struct ClaudeFilesResult {
    let entries: [ClaudeFileEntry]
    let detected: Bool
}

private struct T3TurnRecord {
    let provider: String
    let model: String?
    let date: Date
    let tokens: Int64
    let costUSD: Double
}

private struct T3TurnsCache {
    let fingerprint: SQLiteDatabaseFingerprint
    let turns: [T3TurnRecord]
}

private struct CursorPlanCache {
    let fingerprint: SQLiteDatabaseFingerprint
    let plan: String?
}

private struct TimeBounds {
    let dayStart: Date
    let weekStart: Date
    let monthStart: Date
    let yearStart: Date

    init(now: Date) {
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: now)
        dayStart = today
        weekStart = calendar.date(byAdding: .day, value: -6, to: today) ?? today
        monthStart = calendar.date(byAdding: .day, value: -29, to: today) ?? today
        yearStart = calendar.date(byAdding: .day, value: -364, to: today) ?? today
    }

    func containsMonth(_ date: Date) -> Bool {
        date >= monthStart
    }
}

private struct AggregatedTokens {
    var day: Int64 = 0
    var week: Int64 = 0
    var month: Int64 = 0
    var year: Int64 = 0
    var total: Int64 = 0
    var latest: Int64 = 0
    var cost30d: Double = 0
    var costLatest: Double = 0
    var last5h: Int64 = 0
    var last7d: Int64 = 0
    var latestAt: Date?
    var daily: [Int64: (Int64, Double)] = [:]

    mutating func add(tokens: Int64, cost: Double, date: Date, bounds: TimeBounds, now: Date) {
        guard tokens > 0 else { return }
        total += tokens
        if date >= bounds.dayStart {
            day += tokens
        }
        if date >= bounds.weekStart {
            week += tokens
        }
        if date >= bounds.monthStart {
            month += tokens
            cost30d += cost
        }
        if date >= bounds.yearStart {
            year += tokens
        }
        if date >= now.addingTimeInterval(-5 * 3_600) {
            last5h += tokens
        }
        if date >= now.addingTimeInterval(-7 * 86_400) {
            last7d += tokens
        }
        let key = Int64(Calendar.current.startOfDay(for: date).timeIntervalSince1970)
        let existing = daily[key] ?? (0, 0)
        daily[key] = (existing.0 + tokens, existing.1 + cost)
        if latestAt == nil || date >= latestAt! {
            latestAt = date
            latest = tokens
            costLatest = cost
        }
    }
}

private struct ProviderAccum {
    var totals = AggregatedTokens()
    var detected = false
    var planLabel: String?
    var hasLiveQuota = false
    var windows: [QuotaWindowMetric] = []
    var balanceAmount: Double?
    var balanceCurrency: String?
    var quotaResetCountText: String?
    var subMonth: [String: Int64] = [:]
    var subTotal: [String: Int64] = [:]
}

private struct ModelRates {
    let inputPerMillion: Double
    let outputPerMillion: Double

    static func forModel(_ model: String?) -> ModelRates {
        let name = (model ?? "").lowercased()
        if name.contains("deepseek") {
            return ModelRates(inputPerMillion: 0.28, outputPerMillion: 0.42)
        }
        if name.contains("opus") {
            return ModelRates(inputPerMillion: 15, outputPerMillion: 75)
        }
        if name.contains("sonnet") {
            return ModelRates(inputPerMillion: 3, outputPerMillion: 15)
        }
        if name.contains("haiku") {
            return ModelRates(inputPerMillion: 1, outputPerMillion: 5)
        }
        if name.contains("gemini") {
            return ModelRates(inputPerMillion: 1.25, outputPerMillion: 5)
        }
        if name.contains("kimi") {
            return ModelRates(inputPerMillion: 0.6, outputPerMillion: 2.5)
        }
        if name.contains("grok") {
            return ModelRates(inputPerMillion: 3, outputPerMillion: 15)
        }
        if name.contains("gpt") || name.contains("codex") {
            return ModelRates(inputPerMillion: 2.5, outputPerMillion: 10)
        }
        return ModelRates(inputPerMillion: 3, outputPerMillion: 15)
    }

    func blendedCost(tokens: Int64) -> Double {
        guard tokens > 0 else { return 0 }
        let inputShare = 0.9
        let outputShare = 0.1
        return Double(tokens) / 1_000_000
            * (inputPerMillion * inputShare + outputPerMillion * outputShare)
    }

    func claudeCost(
        input: Int64,
        output: Int64,
        cacheRead: Int64,
        cacheCreation: Int64
    ) -> Double {
        let raw = Double(input) * inputPerMillion
            + Double(output) * outputPerMillion
            + Double(cacheRead) * inputPerMillion * 0.1
            + Double(cacheCreation) * inputPerMillion * 1.25
        return raw / 1_000_000
    }

    func turnCost(input: Int64, cached: Int64, cacheCreation: Int64, output: Int64) -> Double {
        let uncached = max(0, input - cached)
        let raw = Double(uncached) * inputPerMillion
            + Double(cached) * inputPerMillion * 0.1
            + Double(cacheCreation) * inputPerMillion * 1.25
            + Double(output) * outputPerMillion
        return raw / 1_000_000
    }
}
