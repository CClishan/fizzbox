import AppKit
import CoreGraphics
import CoreText
import FizzBoxCore
import Foundation
import SwiftUI
import Testing
@testable import FizzBoxUI

@Suite("FizzBoxUI Screen Render & Visual Contact Sheet Tests")
@MainActor
struct ScreenRenderTests {

    private enum BackdropPreset {
        case dark
        case colorfulWallpaper
        case lightWallpaper
    }

    private struct RenderCase {
        let filename: String
        let label: String
        let snapshot: FizzBoxSnapshot
        let preferences: FizzBoxPreferences
        let forceFlipSide: Bool?
        let phaseOverride: Double?
        let forceShowHoverDock: Bool
        let backdrop: BackdropPreset

        init(
            filename: String,
            label: String,
            snapshot: FizzBoxSnapshot,
            preferences: FizzBoxPreferences,
            forceFlipSide: Bool?,
            phaseOverride: Double?,
            forceShowHoverDock: Bool = false,
            backdrop: BackdropPreset = .dark
        ) {
            self.filename = filename
            self.label = label
            self.snapshot = snapshot
            self.preferences = preferences
            self.forceFlipSide = forceFlipSide
            self.phaseOverride = phaseOverride
            self.forceShowHoverDock = forceShowHoverDock
            self.backdrop = backdrop
        }
    }

    @Test func renderAllScreensAndBuildContactSheet() throws {
        let outputDir = URL(fileURLWithPath: "/tmp/fizzbox-visual-check", isDirectory: true)
        try FileManager.default.createDirectory(at: outputDir, withIntermediateDirectories: true)

        let fixedDate = Calendar.current.date(
            from: DateComponents(year: 2026, month: 11, day: 6, hour: 14, minute: 32, second: 10)
        ) ?? Date()

        let stats = DailyStats(
            completedCount: 9,
            askedYouCount: 2,
            activeSessionsToday: 7,
            cpuUsagePercent: 34
        )

        let onItSession = AgentSession(
            id: "s-on-it",
            agent: .claude,
            source: .t3Code,
            status: .onIt,
            title: "聊天本地优先缓存",
            projectName: "fizzbox",
            startedAt: fixedDate.addingTimeInterval(-125),
            updatedAt: fixedDate,
            orchestratedByT3: true
        )

        let yourTurnSession = AgentSession(
            id: "s-your-turn",
            agent: .claude,
            source: .t3Code,
            status: .yourTurn,
            title: "迁移测试环境的数据库",
            projectName: "frontend / 2d",
            promptSummary: "要在 staging 执行迁移吗？",
            startedAt: fixedDate.addingTimeInterval(-1080),
            updatedAt: fixedDate,
            orchestratedByT3: true
        )

        let overToYouSession = AgentSession(
            id: "s-over-to-you",
            agent: .codex,
            source: .t3Code,
            status: .overToYou,
            title: "确认认证中间件策略",
            projectName: "api-gateway",
            promptSummary: "要启用 JWT 刷新令牌轮换吗？",
            startedAt: fixedDate.addingTimeInterval(-340),
            updatedAt: fixedDate,
            orchestratedByT3: true
        )

        let allSetSession = AgentSession(
            id: "s-all-set",
            agent: .cursor,
            source: .cursorHook,
            status: .allSet,
            title: "发布更新说明",
            projectName: "release-notes",
            startedAt: fixedDate.addingTimeInterval(-2520),
            updatedAt: fixedDate,
            completedAt: fixedDate,
            durationSeconds: 2520
        )

        let checkInSession = AgentSession(
            id: "s-check-in",
            agent: .antigravity,
            source: .t3Code,
            status: .checkIn,
            title: "重构支付接口",
            projectName: "checkout-core",
            promptSummary: "Webhook 签名单元测试未通过",
            startedAt: fixedDate.addingTimeInterval(-380),
            updatedAt: fixedDate,
            completedAt: fixedDate,
            durationSeconds: 380,
            orchestratedByT3: true
        )

        let multiSessions = [yourTurnSession, onItSession, overToYouSession, allSetSession]

        func snap(_ sessions: [AgentSession], selected: String? = nil) -> FizzBoxSnapshot {
            FizzBoxSnapshot(
                generatedAt: fixedDate,
                sessions: sessions,
                selectedSessionID: selected ?? sessions.first?.id,
                stats: stats,
                serverPort: 41731,
                lanURL: "http://192.168.1.42:41731",
                pairingCode: "482910"
            )
        }

        func prefs(
            work: WorkScreenTheme = .glanceCard,
            idle: IdleScreenTheme = .clock,
            bezel: BezelStyle = .obsidianBlack,
            alert: AlertCardStyle = .darkFlip,
            indicator: HeroIndicatorStyle = .asterisk,
            octopusPalette: OctopusColorPalette = .cream,
            cloudPalette: CloudColorPalette = .statusSync,
            overlay: CubeUsageOverlayMode = .none,
            language: AppLanguage = .zhHans
        ) -> FizzBoxPreferences {
            FizzBoxPreferences(
                workTheme: work,
                idleTheme: idle,
                bezelStyle: bezel,
                sizePreset: .classic,
                windowLevel: .floating,
                alertCardStyle: alert,
                heroIndicatorStyle: indicator,
                octopusPalette: octopusPalette,
                cloudPalette: cloudPalette,
                autoRotateSessions: true,
                snapToScreenEdges: true,
                showPixelGridOverlay: true,
                demoMode: true,
                cubeUsageOverlay: overlay,
                language: language
            )
        }

        let cases: [RenderCase] = [
            RenderCase(
                filename: "01_on_it_obsidian.png",
                label: "01 on it (obsidian)",
                snapshot: snap([onItSession, yourTurnSession, allSetSession]),
                preferences: prefs(bezel: .obsidianBlack),
                forceFlipSide: nil,
                phaseOverride: 0.45
            ),
            RenderCase(
                filename: "02_on_it_ceramic.png",
                label: "02 on it (ceramic)",
                snapshot: snap([onItSession]),
                preferences: prefs(bezel: .ceramicWhite),
                forceFlipSide: nil,
                phaseOverride: 0.90
            ),
            RenderCase(
                filename: "03_your_turn_dark.png",
                label: "03 your turn (dark)",
                snapshot: snap(multiSessions, selected: yourTurnSession.id),
                preferences: prefs(alert: .darkFlip),
                forceFlipSide: false,
                phaseOverride: 0.5
            ),
            RenderCase(
                filename: "04_your_turn_allow.png",
                label: "04 your turn (allow)",
                snapshot: snap(multiSessions, selected: yourTurnSession.id),
                preferences: prefs(alert: .darkFlip),
                forceFlipSide: true,
                phaseOverride: 0.5
            ),
            RenderCase(
                filename: "05_your_turn_orange.png",
                label: "05 your turn (orange)",
                snapshot: snap(multiSessions, selected: yourTurnSession.id),
                preferences: prefs(alert: .fullOrange),
                forceFlipSide: nil,
                phaseOverride: 0.5
            ),
            RenderCase(
                filename: "06_over_to_you.png",
                label: "06 over to you",
                snapshot: snap([overToYouSession, onItSession]),
                preferences: prefs(),
                forceFlipSide: nil,
                phaseOverride: 0.6
            ),
            RenderCase(
                filename: "07_all_set.png",
                label: "07 all set",
                snapshot: snap([allSetSession]),
                preferences: prefs(),
                forceFlipSide: nil,
                phaseOverride: 0.7
            ),
            RenderCase(
                filename: "08_check_in.png",
                label: "08 check in",
                snapshot: snap([checkInSession]),
                preferences: prefs(),
                forceFlipSide: nil,
                phaseOverride: 0.2
            ),
            RenderCase(
                filename: "09_agent_weather.png",
                label: "09 agent weather",
                snapshot: snap(multiSessions),
                preferences: prefs(work: .agentWeather),
                forceFlipSide: nil,
                phaseOverride: nil
            ),
            RenderCase(
                filename: "10_fireflies.png",
                label: "10 fireflies",
                snapshot: snap(multiSessions),
                preferences: prefs(work: .fireflies),
                forceFlipSide: nil,
                phaseOverride: nil
            ),
            RenderCase(
                filename: "11_sokoban.png",
                label: "11 sokoban",
                snapshot: snap(multiSessions),
                preferences: prefs(work: .sokoban),
                forceFlipSide: nil,
                phaseOverride: nil
            ),
            RenderCase(
                filename: "12_idle_clock.png",
                label: "12 idle clock",
                snapshot: snap([]),
                preferences: prefs(idle: .clock),
                forceFlipSide: nil,
                phaseOverride: nil
            ),
            RenderCase(
                filename: "13_idle_aquarium.png",
                label: "13 idle aquarium",
                snapshot: snap([]),
                preferences: prefs(idle: .aquarium),
                forceFlipSide: nil,
                phaseOverride: nil
            ),
            RenderCase(
                filename: "14_idle_garden.png",
                label: "14 idle garden",
                snapshot: snap([]),
                preferences: prefs(idle: .garden),
                forceFlipSide: nil,
                phaseOverride: nil
            ),
            RenderCase(
                filename: "15_idle_lava.png",
                label: "15 idle lava",
                snapshot: snap([]),
                preferences: prefs(idle: .lavaLamp),
                forceFlipSide: nil,
                phaseOverride: nil
            ),
            RenderCase(
                filename: "16_idle_matrix.png",
                label: "16 idle matrix",
                snapshot: snap([]),
                preferences: prefs(idle: .matrixRain),
                forceFlipSide: nil,
                phaseOverride: nil
            ),
            RenderCase(
                filename: "17_idle_sky.png",
                label: "17 idle sky",
                snapshot: snap([]),
                preferences: prefs(idle: .sky),
                forceFlipSide: nil,
                phaseOverride: nil
            ),
            RenderCase(
                filename: "18_octopus_on_it_cream.png",
                label: "18 octopus on it",
                snapshot: snap([onItSession, yourTurnSession]),
                preferences: prefs(indicator: .octopus, octopusPalette: .cream),
                forceFlipSide: nil,
                phaseOverride: 0.25
            ),
            RenderCase(
                filename: "19_octopus_your_turn_sync.png",
                label: "19 octopus your turn",
                snapshot: snap(multiSessions, selected: yourTurnSession.id),
                preferences: prefs(indicator: .octopus, octopusPalette: .statusSync),
                forceFlipSide: false,
                phaseOverride: 0.3
            ),
            RenderCase(
                filename: "20_octopus_over_to_you.png",
                label: "20 octopus over to you",
                snapshot: snap([overToYouSession, onItSession]),
                preferences: prefs(indicator: .octopus, octopusPalette: .cream),
                forceFlipSide: nil,
                phaseOverride: 0.2
            ),
            RenderCase(
                filename: "21_octopus_all_set_happy.png",
                label: "21 octopus all set",
                snapshot: snap([allSetSession]),
                preferences: prefs(indicator: .octopus, octopusPalette: .statusSync),
                forceFlipSide: nil,
                phaseOverride: 0.35
            ),
            RenderCase(
                filename: "22_octopus_still_there_violet.png",
                label: "22 octopus sleepy",
                snapshot: snap([
                    AgentSession(
                        id: "s-still-there",
                        agent: .claude,
                        source: .t3Code,
                        status: .stillThere,
                        title: "等待子代理返回超时",
                        projectName: "fizzbox",
                        startedAt: fixedDate.addingTimeInterval(-900),
                        updatedAt: fixedDate.addingTimeInterval(-420),
                        orchestratedByT3: true
                    )
                ]),
                preferences: prefs(indicator: .octopus, octopusPalette: .violet),
                forceFlipSide: nil,
                phaseOverride: 0.2
            ),
            RenderCase(
                filename: "23_hover_dock_below.png",
                label: "23 hover dock below",
                snapshot: snap([onItSession, yourTurnSession, allSetSession]),
                preferences: prefs(indicator: .octopus, octopusPalette: .cream),
                forceFlipSide: nil,
                phaseOverride: 0.25,
                forceShowHoverDock: true
            ),
            RenderCase(
                filename: "24_native_glass_octopus.png",
                label: "24 native glass",
                snapshot: snap([onItSession, yourTurnSession, allSetSession]),
                preferences: prefs(bezel: .nativeGlass, indicator: .octopus, octopusPalette: .cream),
                forceFlipSide: nil,
                phaseOverride: 0.25,
                forceShowHoverDock: true,
                backdrop: .colorfulWallpaper
            ),
            RenderCase(
                filename: "25_native_glass_weather.png",
                label: "25 glass weather",
                snapshot: snap(multiSessions),
                preferences: prefs(work: .agentWeather, bezel: .nativeGlass),
                forceFlipSide: nil,
                phaseOverride: nil,
                forceShowHoverDock: false,
                backdrop: .colorfulWallpaper
            ),
            RenderCase(
                filename: "26_octopus_team_work.png",
                label: "26 octopus team work",
                snapshot: snap([
                    AgentSession(
                        id: "s-team-work",
                        agent: .codex,
                        source: .t3Code,
                        status: .teamWork,
                        title: "Release Preflight",
                        projectName: "fizzbox",
                        orchestratedByT3: true,
                        activeSubagentCount: 2
                    )
                ]),
                preferences: prefs(indicator: .octopus),
                forceFlipSide: nil,
                phaseOverride: 0.25
            ),
            RenderCase(
                filename: "28_cloud_indicator.png",
                label: "28 cloud indicator",
                snapshot: snap([onItSession, yourTurnSession, allSetSession]),
                preferences: prefs(indicator: .cloud),
                forceFlipSide: nil,
                phaseOverride: 0.25
            ),
            RenderCase(
                filename: "29_cloud_team_work.png",
                label: "29 cloud team work",
                snapshot: snap([
                    AgentSession(
                        id: "s-team-work",
                        agent: .codex,
                        source: .t3Code,
                        status: .teamWork,
                        title: "Release Preflight",
                        projectName: "fizzbox",
                        orchestratedByT3: true,
                        activeSubagentCount: 2
                    )
                ]),
                preferences: prefs(indicator: .cloud),
                forceFlipSide: nil,
                phaseOverride: 0.25
            ),
            RenderCase(
                filename: "30_cloud_ink.png",
                label: "30 cloud ink",
                snapshot: snap([onItSession, yourTurnSession, allSetSession]),
                preferences: prefs(indicator: .cloud, cloudPalette: .ink),
                forceFlipSide: nil,
                phaseOverride: 0.25
            ),
            RenderCase(
                filename: "31_cloud_coral.png",
                label: "31 cloud coral",
                snapshot: snap([onItSession, yourTurnSession, allSetSession]),
                preferences: prefs(indicator: .cloud, cloudPalette: .coral),
                forceFlipSide: nil,
                phaseOverride: 0.25
            ),
            RenderCase(
                filename: "32_cloud_team_coral.png",
                label: "32 cloud team coral",
                snapshot: snap([
                    AgentSession(
                        id: "s-team-work",
                        agent: .codex,
                        source: .t3Code,
                        status: .teamWork,
                        title: "Release Preflight",
                        projectName: "fizzbox",
                        orchestratedByT3: true,
                        activeSubagentCount: 2
                    )
                ]),
                preferences: prefs(indicator: .cloud, cloudPalette: .coral),
                forceFlipSide: nil,
                phaseOverride: 0.25
            ),
            RenderCase(
                filename: "33_native_glass_light_wallpaper.png",
                label: "33 glass light wallpaper",
                snapshot: snap([onItSession, yourTurnSession, allSetSession]),
                preferences: prefs(bezel: .nativeGlass, indicator: .octopus, octopusPalette: .cream),
                forceFlipSide: nil,
                phaseOverride: 0.25,
                forceShowHoverDock: true,
                backdrop: .lightWallpaper
            ),
            RenderCase(
                filename: "34_native_glass_your_turn_orange.png",
                label: "34 glass your turn orange",
                snapshot: snap(multiSessions, selected: yourTurnSession.id),
                preferences: prefs(bezel: .nativeGlass, alert: .fullOrange, indicator: .octopus),
                forceFlipSide: nil,
                phaseOverride: 0.5,
                backdrop: .colorfulWallpaper
            ),
            RenderCase(
                filename: "35_native_glass_your_turn_allow.png",
                label: "35 glass your turn allow",
                snapshot: snap(multiSessions, selected: yourTurnSession.id),
                preferences: prefs(bezel: .nativeGlass, alert: .darkFlip, indicator: .octopus),
                forceFlipSide: true,
                phaseOverride: 0.5,
                backdrop: .colorfulWallpaper
            ),
            RenderCase(
                filename: "36_native_glass_idle_clock.png",
                label: "36 glass idle clock",
                snapshot: snap([]),
                preferences: prefs(idle: .clock, bezel: .nativeGlass),
                forceFlipSide: nil,
                phaseOverride: nil,
                backdrop: .colorfulWallpaper
            ),
            RenderCase(
                filename: "38_cube_quota_rings_obsidian_glass.png",
                label: "38 cube quota rings",
                snapshot: snap([]),
                preferences: prefs(bezel: .nativeGlass, indicator: .octopus, overlay: .quotaRings),
                forceFlipSide: nil,
                phaseOverride: nil,
                forceShowHoverDock: true,
                backdrop: .lightWallpaper
            ),
            RenderCase(
                filename: "39_cube_token_activity_glass.png",
                label: "39 cube token activity",
                snapshot: snap(multiSessions),
                preferences: prefs(bezel: .nativeGlass, indicator: .octopus, overlay: .tokenActivity),
                forceFlipSide: nil,
                phaseOverride: nil,
                forceShowHoverDock: true,
                backdrop: .colorfulWallpaper
            )
        ]

        var renderedTiles: [(label: String, image: CGImage)] = []

        for item in cases {
            let store = FizzBoxStore(
                snapshot: item.snapshot,
                preferences: item.preferences
            )
            let cubeView = FizzBoxCubeView(
                store: store,
                isInteractive: false,
                fixedDate: fixedDate,
                forceFlipSide: item.forceFlipSide,
                phaseOverride: item.phaseOverride,
                shadowPadding: 14,
                showHoverDockSlot: item.forceShowHoverDock,
                forceShowHoverDock: item.forceShowHoverDock
            )
            .background {
                switch item.backdrop {
                case .dark:
                    Color(hex: 0x0B0C10)
                case .colorfulWallpaper:
                    LinearGradient(
                        colors: [
                            Color(red: 0.22, green: 0.36, blue: 0.72),
                            Color(red: 0.56, green: 0.28, blue: 0.62),
                            Color(red: 0.84, green: 0.44, blue: 0.32)
                        ],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                case .lightWallpaper:
                    LinearGradient(
                        colors: [
                            Color(red: 0.99, green: 0.99, blue: 1.0),
                            Color(red: 0.95, green: 0.90, blue: 0.98),
                            Color(red: 1.0, green: 0.94, blue: 0.86),
                            Color(red: 0.86, green: 0.93, blue: 1.0)
                        ],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                }
            }

            let renderer = ImageRenderer(content: cubeView)
            renderer.scale = 2.0

            let cgImage = try #require(renderer.cgImage, "Failed to render CGImage for \(item.filename)")
            let fileURL = outputDir.appendingPathComponent(item.filename)
            try writePNG(cgImage: cgImage, to: fileURL)

            let attrs = try FileManager.default.attributesOfItem(atPath: fileURL.path)
            let fileSize = (attrs[.size] as? NSNumber)?.intValue ?? 0
            #expect(FileManager.default.fileExists(atPath: fileURL.path))
            #expect(fileSize > 1024, "Expected \(item.filename) size > 1024 bytes, got \(fileSize)")

            renderedTiles.append((label: item.label, image: cgImage))
        }

        let purpleWave = PurpleWaveWallpaper()
        let brightWallpaper = LinearGradient(
            colors: [
                Color(red: 0.98, green: 0.98, blue: 1.0),
                Color(red: 0.90, green: 0.94, blue: 1.0),
                Color(red: 1.0, green: 0.93, blue: 0.88)
            ],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
        let dashboardSnapshot = snap(multiSessions, selected: yourTurnSession.id)
        let englishDashboardStore = FizzBoxStore(
            snapshot: dashboardSnapshot,
            preferences: prefs(bezel: .nativeGlass, indicator: .octopus, language: .en)
        )
        let chineseDashboardStore = FizzBoxStore(
            snapshot: dashboardSnapshot,
            preferences: prefs(bezel: .nativeGlass, indicator: .octopus, language: .zhHans)
        )

        func writeRender<V: View>(_ view: V, filename: String) throws {
            let renderer = ImageRenderer(content: view)
            renderer.scale = 2.0
            let image = try #require(renderer.cgImage, "Failed to render CGImage for \(filename)")
            let url = outputDir.appendingPathComponent(filename)
            try writePNG(cgImage: image, to: url)
            let attrs = try FileManager.default.attributesOfItem(atPath: url.path)
            let size = (attrs[.size] as? NSNumber)?.intValue ?? 0
            #expect(FileManager.default.fileExists(atPath: url.path))
            #expect(size > 1024, "Expected \(filename) size > 1024 bytes, got \(size)")
        }

        try writeRender(
            UsageDashboardView(
                store: englishDashboardStore,
                now: fixedDate,
                isLiveInteractive: false,
                showBackToControls: false
            )
            .frame(width: 436)
            .background(purpleWave),
            filename: "40_dashboard_overview_rings.png"
        )

        try writeRender(
            UsageDashboardView(
                store: englishDashboardStore,
                now: fixedDate,
                isLiveInteractive: false,
                showBackToControls: false,
                initialProvider: .codex
            )
            .frame(width: 436)
            .background(purpleWave),
            filename: "41_dashboard_codex_detail.png"
        )

        try writeRender(
            UsageDashboardView(
                store: chineseDashboardStore,
                now: fixedDate,
                isLiveInteractive: false,
                showBackToControls: false,
                initialCompactListMode: true
            )
            .frame(width: 436)
            .background(purpleWave),
            filename: "42_dashboard_clam_compact.png"
        )

        try writeRender(
            MenuBarPopoverView(
                store: chineseDashboardStore,
                isLiveInteractive: false,
                initialTab: .controls
            )
            .background(brightWallpaper),
            filename: "43_menubar_controls_clean_glass.png"
        )

        try writeRender(
            UsageDashboardView(
                store: chineseDashboardStore,
                now: fixedDate,
                isLiveInteractive: false,
                showBackToControls: false
            )
            .frame(width: 436)
            .background(purpleWave),
            filename: "44_dashboard_overview_zh.png"
        )

        try writeRender(
            MenuBarPopoverView(
                store: englishDashboardStore,
                isLiveInteractive: false,
                initialTab: .controls
            )
            .background(brightWallpaper),
            filename: "45_menubar_controls_en.png"
        )

        let popoverNow = Date()
        let popoverSessions = multiSessions.enumerated().map { index, session in
            var adjusted = session
            adjusted.startedAt = popoverNow.addingTimeInterval(-Double(135 + index * 265))
            adjusted.updatedAt = popoverNow
            return adjusted
        }
        let popoverStore = FizzBoxStore(
            snapshot: snap(popoverSessions, selected: yourTurnSession.id),
            preferences: prefs(bezel: .nativeGlass, indicator: .octopus)
        )
        let popoverView = MenuBarPopoverView(store: popoverStore, isLiveInteractive: false)
            .background(
                LinearGradient(
                    colors: [
                        Color(red: 0.22, green: 0.36, blue: 0.72),
                        Color(red: 0.56, green: 0.28, blue: 0.62),
                        Color(red: 0.84, green: 0.44, blue: 0.32)
                    ],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
            )
        let popoverRenderer = ImageRenderer(content: popoverView)
        popoverRenderer.scale = 2.0
        let popoverImage = try #require(
            popoverRenderer.cgImage,
            "Failed to render CGImage for 37_native_glass_menubar_popover.png"
        )
        let popoverURL = outputDir.appendingPathComponent("37_native_glass_menubar_popover.png")
        try writePNG(cgImage: popoverImage, to: popoverURL)
        let popoverAttrs = try FileManager.default.attributesOfItem(atPath: popoverURL.path)
        let popoverSize = (popoverAttrs[.size] as? NSNumber)?.intValue ?? 0
        #expect(FileManager.default.fileExists(atPath: popoverURL.path))
        #expect(popoverSize > 1024, "Expected 37_native_glass_menubar_popover.png size > 1024 bytes, got \(popoverSize)")

        let contactSheetURL = outputDir.appendingPathComponent("contact-sheet.png")
        try buildContactSheet(tiles: renderedTiles, to: contactSheetURL)

        let sheetAttrs = try FileManager.default.attributesOfItem(atPath: contactSheetURL.path)
        let sheetSize = (sheetAttrs[.size] as? NSNumber)?.intValue ?? 0
        #expect(FileManager.default.fileExists(atPath: contactSheetURL.path))
        #expect(sheetSize > 1024)
    }

    @Test func octopusMotionLibraryLoadsAllClipsAndExpressions() {
        let lib = OctopusMotionLibrary.shared
        #expect(lib.clipCount == 28)
        #expect(lib.expressionCount == 9)
        #expect(lib.ringCount == 17)
        #expect(Set(OctopusMotionLibrary.easterEggClipNames).count == OctopusMotionLibrary.easterEggClipNames.count)
        #expect(OctopusMotionLibrary.easterEggClipNames.count >= 12)
        #expect(OctopusMotionLibrary.easterEggClipNames.allSatisfy { lib.duration(named: $0) != nil })

        let dockSize = FizzBoxCubeView.panelSize(for: .classic, shadowPadding: 18, includeDock: true)
        let compactDockSize = FizzBoxCubeView.panelSize(for: .classic, shadowPadding: 18, includeDock: false)
        #expect(dockSize.width == compactDockSize.width)
        #expect(dockSize.height > compactDockSize.height)
    }

    @Test func octopusUrgentMotionsSettleAfterOnePass() {
        let lib = OctopusMotionLibrary.shared
        let settledStates = [
            ("notifying", 1.8),
            ("confused", 2.12),
            ("celebrate", 3.7),
            ("failed", 3.0),
            ("drowsy", 1.4)
        ]

        for (state, settleAfter) in settledStates {
            let atSettle = lib.sampleState(state, elapsed: settleAfter)
            let later = lib.sampleState(state, elapsed: settleAfter + 30)
            #expect(abs(atSettle.rotation.y - later.rotation.y) < 0.0001)
            #expect(abs(atSettle.position.y - later.position.y) < 0.0001)
            #expect(atSettle.expression == later.expression)
        }
    }

    @Test func officialLobeHubAgentBrandIconsLoad() {
        #expect(AgentBrandIcons.image(for: .claude) != nil)
        #expect(AgentBrandIcons.image(for: .codex) != nil)
        #expect(AgentBrandIcons.image(for: .cursor) != nil)
        #expect(AgentBrandIcons.image(for: .antigravity) != nil)
    }

    @Test func mobileMirrorHTMLContainsWakeLockAndPairing() {
        let html = MobileMirrorHTML.html
        #expect(html.contains("apple-mobile-web-app-capable"))
        #expect(html.contains("navigator.wakeLock"))
        #expect(html.contains("/api/state"))
        #expect(html.contains("/ws?code="))
        #expect(html.contains("clip-path: polygon("))
        #expect(html.contains(#""codex":"data:image/png;base64,"#))
        #expect(html.contains("M13.09 87.25"))
        #expect(html.contains("cloud-crew"))
    }

    private func writePNG(cgImage: CGImage, to url: URL) throws {
        let rep = NSBitmapImageRep(cgImage: cgImage)
        let data = try #require(rep.representation(using: .png, properties: [:]))
        try data.write(to: url, options: .atomic)
    }

    private func buildContactSheet(
        tiles: [(label: String, image: CGImage)],
        to url: URL
    ) throws {
        let columns = 5
        let rows = Int(ceil(Double(tiles.count) / Double(columns)))
        let tileWidth = 360
        let tileHeight = 360
        let labelHeight = 34
        let cellPadding = 22
        let outerMargin = 32

        let sheetWidth = outerMargin * 2 + columns * tileWidth + (columns - 1) * cellPadding
        let sheetHeight = outerMargin * 2 + rows * (tileHeight + labelHeight) + (rows - 1) * cellPadding

        let colorSpace = CGColorSpaceCreateDeviceRGB()
        let bitmapInfo = CGImageAlphaInfo.premultipliedLast.rawValue
        let ctx = try #require(
            CGContext(
                data: nil,
                width: sheetWidth,
                height: sheetHeight,
                bitsPerComponent: 8,
                bytesPerRow: 0,
                space: colorSpace,
                bitmapInfo: bitmapInfo
            )
        )

        ctx.setFillColor(CGColor(red: 0.043, green: 0.047, blue: 0.063, alpha: 1.0))
        ctx.fill(CGRect(x: 0, y: 0, width: sheetWidth, height: sheetHeight))

        let font = CTFontCreateWithName("SFProRounded-Semibold" as CFString, 20, nil)
        let textColor = CGColor(red: 0.953, green: 0.933, blue: 0.886, alpha: 0.92)

        for (index, tile) in tiles.enumerated() {
            let col = index % columns
            let row = index / columns

            let x = outerMargin + col * (tileWidth + cellPadding)
            let topY = sheetHeight - outerMargin - row * (tileHeight + labelHeight + cellPadding)
            let imgW = CGFloat(tile.image.width)
            let imgH = CGFloat(tile.image.height)
            let fitScale = min(CGFloat(tileWidth) / max(1, imgW), CGFloat(tileHeight) / max(1, imgH))
            let drawW = imgW * fitScale
            let drawH = imgH * fitScale
            let drawX = CGFloat(x) + (CGFloat(tileWidth) - drawW) * 0.5
            let drawY = CGFloat(topY - tileHeight) + (CGFloat(tileHeight) - drawH) * 0.5
            let imageRect = CGRect(x: drawX, y: drawY, width: drawW, height: drawH)
            ctx.draw(tile.image, in: imageRect)

            let attrStr = CFAttributedStringCreate(
                kCFAllocatorDefault,
                tile.label as CFString,
                [
                    kCTFontAttributeName: font,
                    kCTForegroundColorAttributeName: textColor
                ] as CFDictionary
            )
            if let attrStr {
                let line = CTLineCreateWithAttributedString(attrStr)
                let bounds = CTLineGetBoundsWithOptions(line, .useOpticalBounds)
                let textX = CGFloat(x) + (CGFloat(tileWidth) - bounds.width) * 0.5
                let textY = CGFloat(topY - tileHeight - 24)
                ctx.textPosition = CGPoint(x: textX, y: textY)
                CTLineDraw(line, ctx)
            }
        }

        let sheetImage = try #require(ctx.makeImage())
        try writePNG(cgImage: sheetImage, to: url)
    }
}

private struct PurpleWaveWallpaper: View {
    var body: some View {
        ZStack {
            LinearGradient(
                colors: [
                    Color(hex: 0x1A0F33),
                    Color(hex: 0x2C1A57),
                    Color(hex: 0x120C24),
                    Color(hex: 0x07090E)
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )

            Canvas { context, size in
                for index in 0..<5 {
                    let y = size.height * CGFloat(0.54 + Double(index) * 0.086)
                    var path = Path()
                    path.move(to: CGPoint(x: -70, y: y + 58))
                    path.addCurve(
                        to: CGPoint(x: size.width + 70, y: y - 86),
                        control1: CGPoint(x: size.width * 0.24, y: y + 22),
                        control2: CGPoint(x: size.width * 0.74, y: y - 54)
                    )
                    let width = CGFloat(24 - index * 2)
                    let highlight = index == 1 ? 0.62 : 0.36
                    context.stroke(
                        path,
                        with: .linearGradient(
                            Gradient(colors: [
                                Color(red: 0.94, green: 0.92, blue: 1.0).opacity(highlight),
                                Color(red: 0.72, green: 0.64, blue: 1.0).opacity(0.20),
                                Color(red: 0.94, green: 0.92, blue: 1.0).opacity(highlight * 0.62)
                            ]),
                            startPoint: CGPoint(x: 0, y: y),
                            endPoint: CGPoint(x: size.width, y: y - 70)
                        ),
                        lineWidth: width
                    )
                }
            }

            LinearGradient(
                colors: [
                    Color.white.opacity(0.02),
                    .clear,
                    Color.black.opacity(0.12)
                ],
                startPoint: .top,
                endPoint: .bottom
            )
        }
    }
}
