import Foundation

public struct DayWindow: Sendable {
    public let start: TimeInterval
    public let end: TimeInterval

    public init(containing now: Date) {
        if let interval = Calendar.current.dateInterval(of: .day, for: now) {
            start = interval.start.timeIntervalSince1970
            end = interval.end.timeIntervalSince1970
        } else {
            let seconds = now.timeIntervalSince1970
            let lower = (seconds / 86_400).rounded(.down) * 86_400
            start = lower
            end = lower + 86_400
        }
    }

    public var startDate: Date {
        Date(timeIntervalSince1970: start)
    }

    public var endDate: Date {
        Date(timeIntervalSince1970: end)
    }

    public var isoStartString: String {
        CollectorParsing.iso8601String(from: start)
    }

    public var isoEndString: String {
        CollectorParsing.iso8601String(from: end)
    }

    public func contains(_ date: Date) -> Bool {
        let time = date.timeIntervalSince1970
        return time >= start && time < end
    }
}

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
    private final class RegexBox: @unchecked Sendable {
        let regex: NSRegularExpression
        let template: String

        init(_ pattern: String, template: String) {
            regex = try! NSRegularExpression(pattern: pattern, options: [.caseInsensitive])
            self.template = template
        }
    }

    private static let redactionPatterns = [
        RegexBox(
            #"\b(sk-[a-z0-9_-]{8,}|gh[pousr]_[a-z0-9_]{8,}|akia[0-9a-z]{12,}|bearer\s+[a-z0-9._-]+|xox[baprs]-[a-z0-9-]{8,}|aiza[0-9a-z_-]{20,}|npm_[a-z0-9]{8,})"#,
            template: "[redacted]"
        ),
        RegexBox(
            #"\b(p[a]ssword|p[a]sswd|secret|token|api[_-]?key)\s*[:=]\s*\S+"#,
            template: "$1=[redacted]"
        ),
        RegexBox(
            #"-----BEGIN[A-Z ]*-----"#,
            template: "[redacted]"
        )
    ]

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
        let utf8 = string.utf8
        if let parsed = utf8.withContiguousStorageIfAvailable({ parseDate($0) }) {
            return parsed
        }
        if utf8.count <= 64 {
            let parsed: Date?? = withUnsafeTemporaryAllocation(of: UInt8.self, capacity: utf8.count) { buffer in
                var index = 0
                for byte in utf8 {
                    buffer[index] = byte
                    index += 1
                }
                return parseDate(buffer)
            }
            return parsed ?? nil
        }
        return parseDate(Array(utf8))
    }

    static func date(fromUnixNumber value: Double) -> Date? {
        guard value.isFinite, value > 0 else { return nil }
        let seconds: Double
        if value > 1e16 {
            seconds = value / 1_000_000_000
        } else if value > 1e13 {
            seconds = value / 1_000_000
        } else if value > 1e10 {
            seconds = value / 1_000
        } else {
            seconds = value
        }
        return Date(timeIntervalSince1970: seconds)
    }

    static func isToday(_ date: Date, now: Date = Date()) -> Bool {
        DayWindow(containing: now).contains(date)
    }

    static func iso8601String(from time: TimeInterval) -> String {
        let whole = Int64(time.rounded(.down))
        let days = whole >= 0 ? whole / 86_400 : (whole - 86_399) / 86_400
        let secondsOfDay = whole - days * 86_400
        let (year, month, day) = civil(fromDays: days)
        let hour = Int(secondsOfDay / 3_600)
        let minute = Int((secondsOfDay % 3_600) / 60)
        let second = Int(secondsOfDay % 60)
        return "\(pad(year, 4))-\(pad(month, 2))-\(pad(day, 2))T\(pad(hour, 2)):\(pad(minute, 2)):\(pad(second, 2)).000Z"
    }

    static func daysFromCivil(_ year: Int, _ month: Int, _ day: Int) -> Int64 {
        var y = Int64(year)
        y -= month <= 2 ? 1 : 0
        let era = (y >= 0 ? y : y - 399) / 400
        let yearOfEra = y - era * 400
        let monthPrime = Int64((month + 9) % 12)
        let dayOfYear = (153 * monthPrime + 2) / 5 + Int64(day) - 1
        let dayOfEra = yearOfEra * 365 + yearOfEra / 4 - yearOfEra / 100 + dayOfYear
        return era * 146_097 + dayOfEra - 719_468
    }

    static func civil(fromDays days: Int64) -> (year: Int, month: Int, day: Int) {
        let shifted = days + 719_468
        let era = (shifted >= 0 ? shifted : shifted - 146_096) / 146_097
        let dayOfEra = shifted - era * 146_097
        let yearOfEra = (dayOfEra - dayOfEra / 1_460 + dayOfEra / 36_524 - dayOfEra / 146_096) / 365
        var year = yearOfEra + era * 400
        let dayOfYear = dayOfEra - (365 * yearOfEra + yearOfEra / 4 - yearOfEra / 100)
        let monthPrime = (5 * dayOfYear + 2) / 153
        let day = dayOfYear - (153 * monthPrime + 2) / 5 + 1
        let month = monthPrime + (monthPrime < 10 ? 3 : -9)
        year += month <= 2 ? 1 : 0
        return (Int(year), Int(month), Int(day))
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
        let tokens = blob.split { !$0.isLetter && !$0.isNumber }.map(String.init)
        if blob.contains("antigravity") || tokens.contains("agy") {
            return .antigravity
        }
        if blob.contains("cursor") {
            return .cursor
        }
        if blob.contains("orca") {
            return .generic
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

        for pattern in redactionPatterns {
            let range = NSRange(line.startIndex..<line.endIndex, in: line)
            line = pattern.regex.stringByReplacingMatches(
                in: line,
                range: range,
                withTemplate: pattern.template
            )
        }

        var normalized = String()
        normalized.reserveCapacity(line.utf8.count)
        var lastWasSpace = false
        for scalar in line.unicodeScalars {
            let value = scalar.value
            if scalar == "`" {
                continue
            }
            if value < 0x20 || value == 0x7F || CharacterSet.whitespacesAndNewlines.contains(scalar) {
                if !normalized.isEmpty, !lastWasSpace {
                    normalized.unicodeScalars.append(" ")
                    lastWasSpace = true
                }
                continue
            }
            normalized.unicodeScalars.append(scalar)
            lastWasSpace = false
        }
        if normalized.hasSuffix(" ") {
            normalized.removeLast()
        }
        guard !normalized.isEmpty else { return nil }
        if normalized.count > maxLength {
            normalized = String(normalized.prefix(max(0, maxLength - 1))) + "…"
        }
        return normalized
    }

    static func projectName(fromPath path: String?) -> String? {
        guard let path, !path.isEmpty else { return nil }
        let name = URL(fileURLWithPath: path).lastPathComponent
        return name.isEmpty ? nil : name
    }

    static func normalizedWorkspacePath(_ path: String?) -> String? {
        guard let path, !path.isEmpty else { return nil }
        let isAbsolute = path.hasPrefix("/")
        var components: [Substring] = []
        for component in path.split(separator: "/", omittingEmptySubsequences: true) {
            if component == "." {
                continue
            }
            if component == ".." {
                if !components.isEmpty {
                    components.removeLast()
                }
                continue
            }
            components.append(component)
        }
        let joined = components.joined(separator: "/")
        if isAbsolute {
            return "/" + joined
        }
        return joined.isEmpty ? nil : joined
    }

    static func expandPath(_ path: String) -> String {
        NSString(string: path).expandingTildeInPath
    }

    public static func defaultHomePath(_ relativePath: String) -> String {
        expandPath("~/\(relativePath)")
    }

    private static func parseDate<C: RandomAccessCollection>(
        _ bytes: C
    ) -> Date? where C.Element == UInt8, C.Index == Int {
        var start = bytes.startIndex
        var end = bytes.endIndex
        while start < end, isWhitespace(bytes[start]) {
            start += 1
        }
        while end > start, isWhitespace(bytes[end - 1]) {
            end -= 1
        }
        guard end - start >= 19 else {
            return parseNumber(bytes, start: start, end: end)
        }

        guard isDigit(bytes[start]),
              isDigit(bytes[start + 1]),
              isDigit(bytes[start + 2]),
              isDigit(bytes[start + 3]),
              bytes[start + 4] == 45,
              isDigit(bytes[start + 5]),
              isDigit(bytes[start + 6]),
              bytes[start + 7] == 45,
              isDigit(bytes[start + 8]),
              isDigit(bytes[start + 9]),
              bytes[start + 10] == 84 || bytes[start + 10] == 32,
              isDigit(bytes[start + 11]),
              isDigit(bytes[start + 12]),
              bytes[start + 13] == 58,
              isDigit(bytes[start + 14]),
              isDigit(bytes[start + 15]),
              bytes[start + 16] == 58,
              isDigit(bytes[start + 17]),
              isDigit(bytes[start + 18]) else {
            return parseNumber(bytes, start: start, end: end)
        }

        let year = number(bytes, start, 4)
        let month = number(bytes, start + 5, 2)
        let day = number(bytes, start + 8, 2)
        let hour = number(bytes, start + 11, 2)
        let minute = number(bytes, start + 14, 2)
        let second = number(bytes, start + 17, 2)
        guard (1...12).contains(month),
              (1...daysInMonth(year: year, month: month)).contains(day),
              (0...23).contains(hour),
              (0...59).contains(minute),
              (0...60).contains(second) else {
            return parseNumber(bytes, start: start, end: end)
        }

        var index = start + 19
        var fraction = 0.0
        if index < end, bytes[index] == 46 {
            index += 1
            let fractionStart = index
            while index < end, isDigit(bytes[index]) {
                index += 1
            }
            let digits = index - fractionStart
            guard (1...9).contains(digits) else { return nil }
            let value = number(bytes, fractionStart, digits)
            fraction = Double(value) / pow10(digits)
        }

        var offset = 0
        if index < end {
            let marker = bytes[index]
            if marker == 90 || marker == 122 {
                index += 1
            } else if marker == 43 || marker == 45 {
                let sign = marker == 45 ? -1 : 1
                index += 1
                guard index + 2 <= end, isDigit(bytes[index]), isDigit(bytes[index + 1]) else {
                    return nil
                }
                let offsetHours = number(bytes, index, 2)
                index += 2
                var offsetMinutes = 0
                if index < end, bytes[index] == 58 {
                    index += 1
                    guard index + 2 <= end, isDigit(bytes[index]), isDigit(bytes[index + 1]) else {
                        return nil
                    }
                    offsetMinutes = number(bytes, index, 2)
                    index += 2
                } else if index + 2 <= end, isDigit(bytes[index]), isDigit(bytes[index + 1]) {
                    offsetMinutes = number(bytes, index, 2)
                    index += 2
                }
                guard offsetHours <= 23, offsetMinutes <= 59 else { return nil }
                offset = sign * (offsetHours * 3_600 + offsetMinutes * 60)
            } else {
                return nil
            }
        }
        guard index == end else { return nil }

        let days = daysFromCivil(year, month, day)
        let seconds = Double(days) * 86_400
            + Double(hour * 3_600 + minute * 60 + second)
            + fraction
            - Double(offset)
        return Date(timeIntervalSince1970: seconds)
    }

    private static func parseNumber<C: RandomAccessCollection>(
        _ bytes: C,
        start: Int,
        end: Int
    ) -> Date? where C.Element == UInt8, C.Index == Int {
        guard end > start else { return nil }
        guard let value = Double(String(decoding: bytes[start..<end], as: UTF8.self)) else {
            return nil
        }
        return date(fromUnixNumber: value)
    }

    private static func number<C: RandomAccessCollection>(
        _ bytes: C,
        _ start: Int,
        _ length: Int
    ) -> Int where C.Element == UInt8, C.Index == Int {
        var value = 0
        for index in start..<(start + length) {
            value = value * 10 + Int(bytes[index] - 48)
        }
        return value
    }

    private static func daysInMonth(year: Int, month: Int) -> Int {
        switch month {
        case 2:
            let leap = (year % 4 == 0 && year % 100 != 0) || year % 400 == 0
            return leap ? 29 : 28
        case 4, 6, 9, 11:
            return 30
        default:
            return 31
        }
    }

    private static func pow10(_ digits: Int) -> Double {
        var value = 1.0
        for _ in 0..<digits {
            value *= 10
        }
        return value
    }

    private static func isDigit(_ byte: UInt8) -> Bool {
        byte >= 48 && byte <= 57
    }

    private static func isWhitespace(_ byte: UInt8) -> Bool {
        byte == 32 || byte == 9 || byte == 10 || byte == 13
    }

    private static func pad(_ value: Int, _ width: Int) -> String {
        var text = String(value)
        if text.count < width {
            text = String(repeating: "0", count: width - text.count) + text
        }
        return text
    }
}
