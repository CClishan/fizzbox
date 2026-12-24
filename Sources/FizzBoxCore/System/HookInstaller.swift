import Foundation

public enum HookInstallerError: Error, LocalizedError, Sendable {
    case invalidJSON(String)
    case invalidSchema(String)
    case writeFailed(String)

    public var errorDescription: String? {
        switch self {
        case .invalidJSON(let path):
            return "Cannot update \(path): existing file is not valid JSON."
        case .invalidSchema(let path):
            return "Cannot update \(path): unexpected hook schema."
        case .writeFailed(let message):
            return message
        }
    }
}

public struct HookInstaller: Sendable {
    public let claudeSettingsPath: String
    public let cursorHooksPath: String
    public let hookScriptPath: String
    public let t3DBPath: String
    public let codexDBPath: String
    public let antigravityDBPath: String
    public let additionalAntigravityDBPaths: [String]
    public let orcaSessionDirectories: [String]

    public init() {
        self.init(
            claudeSettingsPath: CollectorParsing.defaultHomePath(".claude/settings.json"),
            cursorHooksPath: CollectorParsing.defaultHomePath(".cursor/hooks.json"),
            hookScriptPath: CollectorParsing.defaultHomePath(".fizzbox/fizzbox-hook.sh"),
            t3DBPath: CollectorParsing.defaultHomePath(".t3/userdata/statev2.sqlite"),
            codexDBPath: CollectorParsing.defaultHomePath(".codex/state_5.sqlite"),
            antigravityDBPath: AntigravityCollector.defaultPrimaryDBPath,
            additionalAntigravityDBPaths: AntigravityCollector.defaultAdditionalDBPaths,
            orcaSessionDirectories: AntigravityCollector.defaultSessionDirectories
        )
    }

    public init(
        claudeSettingsPath: String,
        cursorHooksPath: String = CollectorParsing.defaultHomePath(".cursor/hooks.json"),
        hookScriptPath: String = CollectorParsing.defaultHomePath(".fizzbox/fizzbox-hook.sh"),
        t3DBPath: String = CollectorParsing.defaultHomePath(".t3/userdata/statev2.sqlite"),
        codexDBPath: String = CollectorParsing.defaultHomePath(".codex/state_5.sqlite"),
        antigravityDBPath: String = CollectorParsing.defaultHomePath(
            ".gemini/antigravity/conversation_summaries.db"
        ),
        additionalAntigravityDBPaths: [String] = [],
        orcaSessionDirectories: [String] = []
    ) {
        self.claudeSettingsPath = CollectorParsing.expandPath(claudeSettingsPath)
        self.cursorHooksPath = CollectorParsing.expandPath(cursorHooksPath)
        self.hookScriptPath = CollectorParsing.expandPath(hookScriptPath)
        self.t3DBPath = CollectorParsing.expandPath(t3DBPath)
        self.codexDBPath = CollectorParsing.expandPath(codexDBPath)
        self.antigravityDBPath = CollectorParsing.expandPath(antigravityDBPath)
        self.additionalAntigravityDBPaths = additionalAntigravityDBPaths.map(CollectorParsing.expandPath)
        self.orcaSessionDirectories = orcaSessionDirectories.map(CollectorParsing.expandPath)
    }

    public func detectStatus() -> HookStatus {
        let fileManager = FileManager.default
        let orcaSessionsFound = !AntigravityCollector.discoverDatabases(
            primaryDBPath: nil,
            additionalDBPaths: [],
            sessionDirectories: orcaSessionDirectories
        ).isEmpty
        let additionalFound = additionalAntigravityDBPaths.contains {
            fileManager.fileExists(atPath: $0)
        }
        return HookStatus(
            claudeInstalled: containsFizzBoxHook(at: claudeSettingsPath),
            cursorInstalled: containsFizzBoxHook(at: cursorHooksPath),
            t3DatabaseFound: fileManager.fileExists(atPath: t3DBPath),
            codexDatabaseFound: fileManager.fileExists(atPath: codexDBPath),
            antigravityDatabaseFound: fileManager.fileExists(atPath: antigravityDBPath)
                || additionalFound
                || orcaSessionsFound,
            orcaSessionsFound: orcaSessionsFound
        )
    }

    public func installClaudeHooks() throws {
        try writeHookScript()
        try updateJSON(path: claudeSettingsPath, createIfMissing: true) { root in
            var hooks = try dictionary(root["hooks"], path: claudeSettingsPath, key: "hooks")
            for event in Self.claudeEvents {
                var entries = try array(hooks[event], path: claudeSettingsPath, key: "hooks.\(event)")
                if !entries.contains(where: entryContainsFizzBoxHook) {
                    let command = "\(shellQuoted(hookScriptPath)) claude \(event)"
                    entries.append([
                        "hooks": [
                            ["type": "command", "command": command]
                        ]
                    ])
                }
                hooks[event] = entries
            }
            root["hooks"] = hooks
        }
    }

    public func uninstallClaudeHooks() throws {
        try removeHooks(
            path: claudeSettingsPath,
            events: Self.claudeEvents,
            hooksKey: "hooks"
        )
    }

    public func installCursorHooks() throws {
        try writeHookScript()
        try updateJSON(path: cursorHooksPath, createIfMissing: true) { root in
            if root["version"] == nil {
                root["version"] = 1
            }
            var hooks = try dictionary(root["hooks"], path: cursorHooksPath, key: "hooks")
            for event in Self.cursorEvents {
                var entries = try array(hooks[event], path: cursorHooksPath, key: "hooks.\(event)")
                if !entries.contains(where: entryContainsFizzBoxHook) {
                    let command = "\(shellQuoted(hookScriptPath)) cursor \(event)"
                    entries.append(["command": command])
                }
                hooks[event] = entries
            }
            root["hooks"] = hooks
        }
    }

    public func uninstallCursorHooks() throws {
        try removeHooks(
            path: cursorHooksPath,
            events: Self.cursorEvents,
            hooksKey: "hooks"
        )
    }

    public func writeRuntimePort(_ port: Int) {
        guard (1...65_535).contains(port) else { return }
        let url = URL(fileURLWithPath: hookScriptPath)
            .deletingLastPathComponent()
            .appendingPathComponent("port")
            .resolvingSymlinksInPath()
        do {
            try FileManager.default.createDirectory(
                at: url.deletingLastPathComponent(),
                withIntermediateDirectories: true
            )
            try Data("\(port)\n".utf8).write(to: url, options: .atomic)
        } catch {
            return
        }
    }

    public func removeRuntimePort() {
        let path = URL(fileURLWithPath: hookScriptPath)
            .deletingLastPathComponent()
            .appendingPathComponent("port")
            .path
        try? FileManager.default.removeItem(atPath: path)
    }

    public static let claudeEvents = [
        "UserPromptSubmit",
        "PreToolUse",
        "PermissionRequest",
        "Notification",
        "Stop",
        "StopFailure",
        "SessionEnd"
    ]

    public static let cursorEvents = [
        "beforeSubmitPrompt",
        "preToolUse",
        "beforeShellExecution",
        "beforeMCPExecution",
        "stop",
        "postToolUseFailure"
    ]

    private func writeHookScript() throws {
        let fileManager = FileManager.default
        let writeURL = resolvedURL(for: hookScriptPath)
        let directory = writeURL.deletingLastPathComponent()
        try fileManager.createDirectory(at: directory, withIntermediateDirectories: true)

        if fileManager.fileExists(atPath: writeURL.path) {
            try backup(path: hookScriptPath)
        }

        let script = """
        #!/bin/sh
        agent="${1:-unknown}"
        event="${2:-unknown}"
        agent="$(printf '%s' "$agent" | tr -c 'A-Za-z0-9._-' '_')"
        event="$(printf '%s' "$event" | tr -c 'A-Za-z0-9._-' '_')"
        port_file="$(dirname "$0")/port"
        url="http://127.0.0.1:41731/api/event"
        if [ -r "$port_file" ]; then
          port="$(tr -d '[:space:]' < "$port_file" 2>/dev/null || true)"
          case "$port" in
            ''|*[!0-9]*) ;;
            *)
              if [ "$port" -ge 1 ] 2>/dev/null && [ "$port" -le 65535 ] 2>/dev/null; then
                url="http://127.0.0.1:$port/api/event"
              fi
              ;;
          esac
        fi
        body='{}'
        if [ ! -t 0 ]; then
          body="$(cat 2>/dev/null || true)"
        fi
        if [ -z "$body" ]; then
          body='{}'
        fi
        printf '%s' "$body" | curl -sS -m 1 -X POST -H "Content-Type: application/json" --data-binary @- "$url?agent=$agent&event=$event" >/dev/null 2>&1 || true
        exit 0
        """
        do {
            try Data(script.utf8).write(to: writeURL, options: .atomic)
            try fileManager.setAttributes(
                [.posixPermissions: 0o755],
                ofItemAtPath: writeURL.path
            )
        } catch {
            throw HookInstallerError.writeFailed(error.localizedDescription)
        }
    }

    private func updateJSON(
        path: String,
        createIfMissing: Bool,
        mutate: (inout [String: Any]) throws -> Void
    ) throws {
        let fileManager = FileManager.default
        let exists = fileManager.fileExists(atPath: path)
        if !exists && !createIfMissing {
            return
        }

        var root: [String: Any] = [:]
        if exists {
            guard let data = fileManager.contents(atPath: path),
                  let object = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any] else {
                throw HookInstallerError.invalidJSON(path)
            }
            root = object
        }

        try mutate(&root)

        let writeURL = resolvedURL(for: path)
        if exists {
            try backup(path: path)
        }
        try createParentDirectory(for: writeURL.path)

        do {
            let data = try JSONSerialization.data(
                withJSONObject: root,
                options: [.prettyPrinted, .sortedKeys]
            )
            try data.write(to: writeURL, options: .atomic)
        } catch let error as HookInstallerError {
            throw error
        } catch {
            throw HookInstallerError.writeFailed(error.localizedDescription)
        }
    }

    private func removeHooks(path: String, events: [String], hooksKey: String) throws {
        let fileManager = FileManager.default
        guard fileManager.fileExists(atPath: path) else { return }
        guard let data = fileManager.contents(atPath: path),
              var root = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any] else {
            throw HookInstallerError.invalidJSON(path)
        }
        guard let existingHooks = root[hooksKey] else {
            return
        }
        guard var hooks = existingHooks as? [String: Any] else {
            throw HookInstallerError.invalidSchema(path)
        }

        var changed = false
        for event in events {
            guard let entries = hooks[event] as? [Any] else { continue }
            let remaining = entries.filter { !entryContainsFizzBoxHook($0) }
            if remaining.count != entries.count {
                changed = true
                if remaining.isEmpty {
                    hooks.removeValue(forKey: event)
                } else {
                    hooks[event] = remaining
                }
            }
        }
        guard changed else { return }

        root[hooksKey] = hooks
        try backup(path: path)
        do {
            let output = try JSONSerialization.data(
                withJSONObject: root,
                options: [.prettyPrinted, .sortedKeys]
            )
            try output.write(to: resolvedURL(for: path), options: .atomic)
        } catch {
            throw HookInstallerError.writeFailed(error.localizedDescription)
        }
    }

    private func dictionary(
        _ value: Any?,
        path: String,
        key: String
    ) throws -> [String: Any] {
        guard let value else { return [:] }
        guard let dictionary = value as? [String: Any] else {
            throw HookInstallerError.invalidSchema("\(path) [\(key)]")
        }
        return dictionary
    }

    private func array(_ value: Any?, path: String, key: String) throws -> [Any] {
        guard let value else { return [] }
        guard let array = value as? [Any] else {
            throw HookInstallerError.invalidSchema("\(path) [\(key)]")
        }
        return array
    }

    private func createParentDirectory(for path: String) throws {
        let directory = URL(fileURLWithPath: path).deletingLastPathComponent()
        do {
            try FileManager.default.createDirectory(
                at: directory,
                withIntermediateDirectories: true
            )
        } catch {
            throw HookInstallerError.writeFailed(error.localizedDescription)
        }
    }

    private func backup(path: String) throws {
        let fileManager = FileManager.default
        guard fileManager.fileExists(atPath: path) else { return }
        let timestamp = Int(Date().timeIntervalSince1970)
        var candidate = "\(path).fizzbox-bak-\(timestamp)"
        var suffix = 1
        while fileManager.fileExists(atPath: candidate) {
            candidate = "\(path).fizzbox-bak-\(timestamp)-\(suffix)"
            suffix += 1
        }
        do {
            try fileManager.copyItem(atPath: path, toPath: candidate)
        } catch {
            throw HookInstallerError.writeFailed("Backup failed: \(error.localizedDescription)")
        }
    }

    private func containsFizzBoxHook(at path: String) -> Bool {
        guard let data = FileManager.default.contents(atPath: path),
              let text = String(data: data, encoding: .utf8) else {
            return false
        }
        guard text.contains("fizzbox-hook") else { return false }
        guard let root = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any] else {
            return true
        }
        guard let hooks = root["hooks"] as? [String: Any] else {
            return false
        }
        return hooks.values.contains { value in
            if let entries = value as? [Any] {
                return entries.contains(where: entryContainsFizzBoxHook)
            }
            return entryContainsFizzBoxHook(value)
        }
    }

    private func shellQuoted(_ value: String) -> String {
        "'" + value.replacingOccurrences(of: "'", with: "'\\''") + "'"
    }

    private func resolvedURL(for path: String) -> URL {
        URL(fileURLWithPath: path).resolvingSymlinksInPath()
    }
}

private func entryContainsFizzBoxHook(_ entry: Any) -> Bool {
    if let string = entry as? String {
        return string.contains("fizzbox-hook")
    }
    if let object = entry as? [String: Any] {
        if let command = object["command"] as? String, command.contains("fizzbox-hook") {
            return true
        }
        if let nested = object["hooks"] as? [Any],
           nested.contains(where: entryContainsFizzBoxHook) {
            return true
        }
    }
    return false
}
