import Foundation

public struct CollectorResult: Sendable, Equatable {
    public var sessions: [AgentSession]
    public var completedCount: Int
    public var activeSessionsToday: Int
    public var askedYouCount: Int

    public init(
        sessions: [AgentSession] = [],
        completedCount: Int = 0,
        activeSessionsToday: Int = 0,
        askedYouCount: Int = 0
    ) {
        self.sessions = sessions
        self.completedCount = completedCount
        self.activeSessionsToday = activeSessionsToday
        self.askedYouCount = askedYouCount
    }
}

public enum CollectorParsing {
    static func date(from value: Any?) -> Date? {
        switch value {
        case let date as Date:
            return date
        case let number as NSNumber:
            return date(fromUnixNumber: number.doubleValue)
        case let string as String:
            return date(from: string)
        default:
            return nil
        }
    }

    static func date(from string: String?) -> Date? {
        guard let string else { return nil }
        let trimmed = string.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }

        if let number = Double(trimmed) {
            return date(fromUnixNumber: number)
        }

        let fractional = ISO8601DateFormatter()
        fractional.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        if let date = fractional.date(from: trimmed) {
            return date
        }

        let standard = ISO8601DateFormatter()
        standard.formatOptions = [.withInternetDateTime]
        if let date = standard.date(from: trimmed) {
            return date
        }

        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = TimeZone(secondsFromGMT: 0)
        for format in [
            "yyyy-MM-dd HH:mm:ss.SSSSSSXXXXX",
            "yyyy-MM-dd HH:mm:ss.SSSXXXXX",
            "yyyy-MM-dd HH:mm:ss.SSSSSS",
            "yyyy-MM-dd HH:mm:ss.SSS",
            "yyyy-MM-dd HH:mm:ss"
        ] {
            formatter.dateFormat = format
            if let date = formatter.date(from: trimmed) {
                return date
            }
        }
        return nil
    }

    static func date(fromUnixNumber value: Double) -> Date? {
        guard value.isFinite, value > 0 else { return nil }
        let seconds = value > 10_000_000_000 ? value / 1_000 : value
        return Date(timeIntervalSince1970: seconds)
    }

    static func isToday(_ date: Date, now: Date = Date()) -> Bool {
        Calendar.current.isDate(date, inSameDayAs: now)
    }

    static func jsonObject(from data: Data?) -> [String: Any]? {
        guard let data, !data.isEmpty else { return nil }
        return (try? JSONSerialization.jsonObject(with: data)) as? [String: Any]
    }

    static func string(in object: [String: Any], keys: [String], maxDepth: Int = 3) -> String? {
        let wanted = keys.map { $0.lowercased() }
        return string(in: object, wanted: wanted, depth: maxDepth)
    }

    private static func string(in object: [String: Any], wanted: [String], depth: Int) -> String? {
        for wantedKey in wanted {
            for (key, value) in object where key.lowercased() == wantedKey {
                if let string = value as? String {
                    let trimmed = string.trimmingCharacters(in: .whitespacesAndNewlines)
                    if !trimmed.isEmpty {
                        return trimmed
                    }
                }
            }
        }
        guard depth > 0 else { return nil }
        for value in object.values {
            if let nested = value as? [String: Any],
               let string = string(in: nested, wanted: wanted, depth: depth - 1) {
                return string
            }
            if let array = value as? [Any] {
                for item in array {
                    if let nested = item as? [String: Any],
                       let string = string(in: nested, wanted: wanted, depth: depth - 1) {
                        return string
                    }
                }
            }
        }
        return nil
    }

    static func boolValue(_ value: Any?) -> Bool {
        switch value {
        case let bool as Bool:
            return bool
        case let number as NSNumber:
            return number.intValue != 0
        case let string as String:
            switch string.lowercased() {
            case "1", "true", "yes", "y":
                return true
            default:
                return false
            }
        default:
            return false
        }
    }

    static func agentKind(from values: [String?]) -> AgentKind {
        let blob = values.compactMap { $0 }.joined(separator: " ").lowercased()
        if blob.contains("codex") {
            return .codex
        }
        if blob.contains("claude") || (blob.contains("magpie") && !blob.contains("magpie-codex")) {
            return .claude
        }
        if blob.contains("antigravity") {
            return .antigravity
        }
        if blob.contains("cursor") {
            return .cursor
        }
        return .t3
    }

    static func sanitizeSummary(_ raw: String?, maxLength: Int = 80) -> String? {
        guard let raw else { return nil }
        let firstLine = raw
            .split(whereSeparator: \.isNewline)
            .first
            .map(String.init)?
            .trimmingCharacters(in: .whitespacesAndNewlines)
        guard var line = firstLine, !line.isEmpty else { return nil }

        let lowered = line.lowercased()
        if lowered.hasPrefix("diff --git")
            || lowered.hasPrefix("@@")
            || lowered.hasPrefix("+++")
            || lowered.hasPrefix("---")
            || lowered.hasPrefix("-----begin")
            || lowered.hasPrefix("```") {
            return nil
        }

        line = line.replacingOccurrences(
            of: #"(?i)\b(sk-[a-z0-9_-]{8,}|gh[pousr]_[a-z0-9_]{8,}|akia[0-9a-z]{12,}|bearer\s+[a-z0-9._-]+)"#,
            with: "[redacted]",
            options: .regularExpression
        )
        line = line.replacingOccurrences(
            of: #"(?i)\b(p[a]ssword|p[a]sswd|secret|token|api[_-]?key)\s*[:=]\s*\S+"#,
            with: "$1=[redacted]",
            options: .regularExpression
        )
        line = line
            .replacingOccurrences(of: "`", with: "")
            .replacingOccurrences(of: "\t", with: " ")
            .replacingOccurrences(
                of: #"[\u{0000}-\u{001F}\u{007F}]"#,
                with: " ",
                options: .regularExpression
            )
            .replacingOccurrences(of: #"\s+"#, with: " ", options: .regularExpression)
            .trimmingCharacters(in: .whitespacesAndNewlines)

        guard !line.isEmpty else { return nil }
        if line.count > maxLength {
            line = String(line.prefix(max(0, maxLength - 1))) + "…"
        }
        return line
    }

    static func projectName(fromPath path: String?) -> String? {
        guard let path, !path.isEmpty else { return nil }
        let name = URL(fileURLWithPath: path).lastPathComponent
        return name.isEmpty ? nil : name
    }

    static func normalizedWorkspacePath(_ path: String?) -> String? {
        guard let path, !path.isEmpty else { return nil }
        return URL(fileURLWithPath: path).standardizedFileURL.path
    }

    static func expandPath(_ path: String) -> String {
        NSString(string: path).expandingTildeInPath
    }

    public static func defaultHomePath(_ relativePath: String) -> String {
        expandPath("~/\(relativePath)")
    }
}
