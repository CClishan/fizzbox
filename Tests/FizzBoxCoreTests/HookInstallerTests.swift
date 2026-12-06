import Foundation
import Testing
@testable import FizzBoxCore

@Suite("HookInstallerTests")
struct HookInstallerTests {
    @Test func installsBacksUpPreservesAndUninstallsCleanly() throws {
        let directory = try TempDirectory()
        let claudePath = directory.file("settings.json")
        let cursorPath = directory.file("hooks.json")
        let scriptPath = directory.file("fizzbox-hook.sh")
        let t3Path = directory.file("t3.sqlite")
        let codexPath = directory.file("codex.sqlite")
        let antigravityPath = directory.file("antigravity.sqlite")

        let existingClaude: [String: Any] = [
            "theme": "dark",
            "hooks": [
                "UserPromptSubmit": [
                    ["hooks": [["type": "command", "command": "/opt/otty/bin/otty-hook"]]]
                ],
                "Stop": [
                    ["hooks": [["type": "command", "command": "/usr/local/bin/orca stop"]]]
                ]
            ]
        ]
        let existingCursor: [String: Any] = [
            "version": 1,
            "hooks": [
                "beforeSubmitPrompt": [
                    ["command": "/opt/codegraph/codegraph-hook"]
                ]
            ]
        ]
        try writeJSON(existingClaude, to: claudePath)
        try writeJSON(existingCursor, to: cursorPath)
        try Data().write(to: t3Path)
        try Data().write(to: codexPath)
        try Data().write(to: antigravityPath)

        let installer = HookInstaller(
            claudeSettingsPath: claudePath.path,
            cursorHooksPath: cursorPath.path,
            hookScriptPath: scriptPath.path,
            t3DBPath: t3Path.path,
            codexDBPath: codexPath.path,
            antigravityDBPath: antigravityPath.path
        )

        let initialStatus = installer.detectStatus()
        #expect(!initialStatus.claudeInstalled)
        #expect(!initialStatus.cursorInstalled)
        #expect(initialStatus.t3DatabaseFound)
        #expect(initialStatus.codexDatabaseFound)
        #expect(initialStatus.antigravityDatabaseFound)

        try installer.installClaudeHooks()
        try installer.installCursorHooks()

        let claudeText = try String(contentsOf: claudePath, encoding: .utf8)
        let cursorText = try String(contentsOf: cursorPath, encoding: .utf8)
        #expect(claudeText.contains("otty-hook"))
        #expect(claudeText.contains("orca stop"))
        #expect(claudeText.contains("fizzbox-hook"))
        #expect(cursorText.contains("codegraph-hook"))
        #expect(cursorText.contains("fizzbox-hook"))

        let claudeRoot = try jsonObject(claudePath)
        let claudeHooks = try #require(claudeRoot["hooks"] as? [String: Any])
        for event in HookInstaller.claudeEvents {
            let entries = try #require(claudeHooks[event] as? [Any])
            let fizzBoxEntries = entries.filter { entryContains($0, marker: "fizzbox-hook") }
            #expect(fizzBoxEntries.count == 1)
        }
        #expect((claudeRoot["theme"] as? String) == "dark")

        let cursorRoot = try jsonObject(cursorPath)
        let cursorHooks = try #require(cursorRoot["hooks"] as? [String: Any])
        for event in HookInstaller.cursorEvents {
            let entries = try #require(cursorHooks[event] as? [Any])
            let fizzBoxEntries = entries.filter { entryContains($0, marker: "fizzbox-hook") }
            #expect(fizzBoxEntries.count == 1)
        }

        let script = try String(contentsOf: scriptPath, encoding: .utf8)
        #expect(script.hasPrefix("#!/bin/sh"))
        #expect(script.contains("--data-binary @-"))
        #expect(script.contains("http://127.0.0.1:41731/api/event"))
        let attributes = try FileManager.default.attributesOfItem(atPath: scriptPath.path)
        let permissions = try #require((attributes[.posixPermissions] as? NSNumber)?.intValue)
        #expect((permissions & 0o777) == 0o755)

        let backups = try FileManager.default.contentsOfDirectory(
            at: directory.url,
            includingPropertiesForKeys: nil
        )
        #expect(backups.contains { $0.lastPathComponent.hasPrefix("settings.json.fizzbox-bak-") })
        #expect(backups.contains { $0.lastPathComponent.hasPrefix("hooks.json.fizzbox-bak-") })

        let installedStatus = installer.detectStatus()
        #expect(installedStatus.claudeInstalled)
        #expect(installedStatus.cursorInstalled)

        try installer.uninstallClaudeHooks()
        try installer.uninstallCursorHooks()

        let cleanedClaude = try String(contentsOf: claudePath, encoding: .utf8)
        let cleanedCursor = try String(contentsOf: cursorPath, encoding: .utf8)
        #expect(!cleanedClaude.contains("fizzbox-hook"))
        #expect(!cleanedCursor.contains("fizzbox-hook"))
        #expect(cleanedClaude.contains("otty-hook"))
        #expect(cleanedClaude.contains("orca stop"))
        #expect(cleanedCursor.contains("codegraph-hook"))

        let finalStatus = installer.detectStatus()
        #expect(!finalStatus.claudeInstalled)
        #expect(!finalStatus.cursorInstalled)
    }

    @Test func invalidJSONIsNotOverwritten() throws {
        let directory = try TempDirectory()
        let claudePath = directory.file("settings.json")
        let invalid = Data("{not-json".utf8)
        try invalid.write(to: claudePath)
        let installer = HookInstaller(
            claudeSettingsPath: claudePath.path,
            cursorHooksPath: directory.file("hooks.json").path,
            hookScriptPath: directory.file("hook.sh").path,
            t3DBPath: directory.file("t3.sqlite").path,
            codexDBPath: directory.file("codex.sqlite").path,
            antigravityDBPath: directory.file("antigravity.sqlite").path
        )

        #expect(throws: HookInstallerError.self) {
            try installer.installClaudeHooks()
        }
        #expect(try Data(contentsOf: claudePath) == invalid)
    }

    private func writeJSON(_ object: [String: Any], to url: URL) throws {
        let data = try JSONSerialization.data(withJSONObject: object, options: [.prettyPrinted, .sortedKeys])
        try data.write(to: url)
    }

    private func jsonObject(_ url: URL) throws -> [String: Any] {
        let data = try Data(contentsOf: url)
        return try #require(try JSONSerialization.jsonObject(with: data) as? [String: Any])
    }

    private func entryContains(_ entry: Any, marker: String) -> Bool {
        if let string = entry as? String {
            return string.contains(marker)
        }
        if let object = entry as? [String: Any] {
            if let command = object["command"] as? String, command.contains(marker) {
                return true
            }
            if let nested = object["hooks"] as? [Any] {
                return nested.contains { entryContains($0, marker: marker) }
            }
        }
        return false
    }
}
