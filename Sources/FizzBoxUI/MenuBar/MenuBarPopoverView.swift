import AppKit
import FizzBoxCore
import SwiftUI

/// Dark-native macOS MenuBarExtra popover (`width: 356pt`) for controlling FizzBox cube visuals,
/// active agent sessions, demo presets, hook integrations, and LAN mobile OLED mirror.
public struct MenuBarPopoverView: View {
    @Bindable public var store: FizzBoxStore
    public var onToggleCube: (() -> Void)?
    public var onSnapToBottomCenter: (() -> Void)?

    @State private var copiedURL: Bool = false

    public init(
        store: FizzBoxStore,
        onToggleCube: (() -> Void)? = nil,
        onSnapToBottomCenter: (() -> Void)? = nil
    ) {
        self.store = store
        self.onToggleCube = onToggleCube
        self.onSnapToBottomCenter = onSnapToBottomCenter
    }

    public var body: some View {
        VStack(spacing: 0) {
            topHeaderSection
                .padding(.horizontal, 14)
                .padding(.top, 14)
                .padding(.bottom, 10)

            Divider().overlay(Color.white.opacity(0.08))

            ScrollView(.vertical, showsIndicators: false) {
                VStack(spacing: 12) {
                    demoSection
                    sessionsSection
                    visualStudioSection
                    connectionsSection
                    lanMirrorSection
                }
                .padding(14)
            }
            .frame(height: 540)
        }
        .frame(width: 356)
        .background(Color(hex: 0x0D0E12))
        .foregroundStyle(GlancePalette.creamInk)
        .preferredColorScheme(.dark)
    }

    // MARK: - Top Status Header

    private var topHeaderSection: some View {
        VStack(spacing: 10) {
            HStack(spacing: 8) {
                ZStack {
                    RoundedRectangle(cornerRadius: 7, style: .continuous)
                        .fill(GlancePalette.oledBlack)
                        .frame(width: 26, height: 26)
                        .overlay(
                            RoundedRectangle(cornerRadius: 7, style: .continuous)
                                .stroke(Color.white.opacity(0.14), lineWidth: 0.75)
                        )
                    switch store.preferences.heroIndicatorStyle {
                    case .octopus:
                        OctopusMascotView(
                            status: headerStatus,
                            palette: store.preferences.octopusPalette,
                            size: 17,
                            isLiveAnimated: false
                        )
                    case .asterisk:
                        AsteriskSpinner(
                            status: headerStatus,
                            size: 14,
                            isLiveAnimated: false
                        )
                    case .cloud:
                        CloudIndicator(
                            status: headerStatus,
                            size: 23,
                            palette: store.preferences.cloudPalette,
                            isLiveAnimated: false
                        )
                    }
                }

                VStack(alignment: .leading, spacing: 1) {
                    HStack(spacing: 6) {
                        Text("FizzBox")
                            .font(.system(size: 14, weight: .bold, design: .rounded))
                            .foregroundStyle(GlancePalette.creamInk)

                        statusPill
                    }

                    Text("Glance Box 1 · 桌面 Agent 方屏")
                        .font(.system(size: 10.5, weight: .medium))
                        .foregroundStyle(GlancePalette.slateTimePhrase)
                }

                Spacer()

                Button {
                    if let onToggleCube {
                        onToggleCube()
                    } else {
                        store.isCubeVisible.toggle()
                    }
                } label: {
                    Image(systemName: store.isCubeVisible ? "eye.fill" : "eye.slash")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(store.isCubeVisible ? GlancePalette.creamInk : GlancePalette.stillThereMist)
                        .frame(width: 28, height: 28)
                        .background(
                            RoundedRectangle(cornerRadius: 7, style: .continuous)
                                .fill(Color.white.opacity(0.07))
                        )
                }
                .buttonStyle(.plain)
                .help(store.isCubeVisible ? "隐藏桌面方屏" : "显示桌面方屏")
            }

            HStack(spacing: 8) {
                Button {
                    onSnapToBottomCenter?()
                } label: {
                    Label("吸回显示器底部", systemImage: "dock.rectangle")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(GlancePalette.creamInk.opacity(0.92))
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 6)
                        .background(
                            RoundedRectangle(cornerRadius: 7, style: .continuous)
                                .fill(Color.white.opacity(0.07))
                                .overlay(
                                    RoundedRectangle(cornerRadius: 7, style: .continuous)
                                        .stroke(Color.white.opacity(0.08), lineWidth: 0.75)
                                )
                        )
                }
                .buttonStyle(.plain)

                Button {
                    store.toggleDemoMode()
                } label: {
                    HStack(spacing: 5) {
                        Circle()
                            .fill(store.isDemoMode ? GlancePalette.allSetLime : Color.white.opacity(0.28))
                            .frame(width: 6, height: 6)
                        Text("Demo 模式")
                            .font(.system(size: 11, weight: .semibold))
                    }
                    .foregroundStyle(store.isDemoMode ? GlancePalette.allSetLime : GlancePalette.creamInk.opacity(0.85))
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 6)
                    .background(
                        RoundedRectangle(cornerRadius: 7, style: .continuous)
                            .fill(store.isDemoMode ? GlancePalette.allSetLime.opacity(0.14) : Color.white.opacity(0.07))
                            .overlay(
                                RoundedRectangle(cornerRadius: 7, style: .continuous)
                                    .stroke(
                                        store.isDemoMode ? GlancePalette.allSetLime.opacity(0.35) : Color.white.opacity(0.08),
                                        lineWidth: 0.75
                                    )
                            )
                    )
                }
                .buttonStyle(.plain)
            }

            HStack(spacing: 6) {
                Text("表壳")
                    .font(.system(size: 10.5, weight: .semibold))
                    .foregroundStyle(GlancePalette.slateTimePhrase)
                    .frame(width: 28, alignment: .leading)

                ForEach(BezelStyle.allCases) { bezel in
                    chipButton(
                        title: bezel.title,
                        isSelected: store.preferences.bezelStyle == bezel
                    ) {
                        store.preferences.bezelStyle = bezel
                    }
                }
            }
        }
    }

    private var headerStatus: AgentStatus {
        if store.snapshot.needsAttentionCount > 0 {
            return .yourTurn
        } else if store.snapshot.activeSession?.status == .teamWork {
            return .teamWork
        } else if store.snapshot.workingCount > 0 {
            return .onIt
        } else if let active = store.snapshot.activeSession {
            return active.status
        }
        return .idle
    }

    private var statusPill: some View {
        let attention = store.snapshot.needsAttentionCount
        let working = store.snapshot.workingCount
        let text: String
        let color: Color

        if attention > 0 {
            text = "等你 \(attention)"
            color = GlancePalette.yourTurnCoral
        } else if let count = store.snapshot.activeSession?.activeSubagentCount, count > 0 {
            text = "子代理在跑 \(count)"
            color = GlancePalette.onItLavender
        } else if working > 0 {
            text = "在跑 \(working)"
            color = GlancePalette.onItLavender
        } else if !store.snapshot.isIdle {
            text = "已就绪"
            color = GlancePalette.allSetLime
        } else {
            text = "待机"
            color = GlancePalette.slateTimePhrase
        }

        return Text(text)
            .font(.system(size: 10, weight: .bold, design: .rounded))
            .foregroundStyle(color)
            .padding(.horizontal, 6)
            .padding(.vertical, 2)
            .background(
                Capsule()
                    .fill(color.opacity(0.16))
            )
    }

    // MARK: - Demo Presets

    private var demoSection: some View {
        sectionCard(title: "快速预览状态", icon: "sparkles") {
            let columns = [
                GridItem(.flexible(), spacing: 6),
                GridItem(.flexible(), spacing: 6),
                GridItem(.flexible(), spacing: 6),
                GridItem(.flexible(), spacing: 6)
            ]

            LazyVGrid(columns: columns, spacing: 6) {
                ForEach(DemoPreset.allCases) { preset in
                    let isSelected = store.isDemoMode && store.activeDemoPreset == preset
                    Button {
                        store.setDemoPreset(preset)
                    } label: {
                        Text(shortTitle(for: preset))
                            .font(.system(size: 10.5, weight: .semibold, design: .rounded))
                            .lineLimit(1)
                            .minimumScaleFactor(0.8)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 5)
                            .padding(.horizontal, 4)
                            .foregroundStyle(isSelected ? GlancePalette.oledBlack : GlancePalette.creamInk.opacity(0.86))
                            .background(
                                RoundedRectangle(cornerRadius: 6, style: .continuous)
                                    .fill(isSelected ? GlancePalette.creamInk : Color.white.opacity(0.06))
                            )
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    private func shortTitle(for preset: DemoPreset) -> String {
        switch preset {
        case .multiSession: return "多会话"
        case .idle: return "待机"
        default: return preset.title
        }
    }

    // MARK: - Active Sessions

    private var sessionsSection: some View {
        sectionCard(
            title: "活跃会话 (\(store.snapshot.sessions.count))",
            icon: "square.stack.3d.up.fill"
        ) {
            if store.snapshot.sessions.isEmpty {
                HStack(spacing: 8) {
                    Image(systemName: "moon.stars")
                        .font(.system(size: 12))
                        .foregroundStyle(GlancePalette.slateTimePhrase)
                    Text("当前没有运行中的 Agent，方屏显示待机画面")
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(GlancePalette.slateTimePhrase)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.vertical, 4)
            } else {
                VStack(spacing: 6) {
                    ForEach(store.snapshot.sessions) { session in
                        let isSelected = store.snapshot.activeSession?.id == session.id
                        Button {
                            store.selectSession(id: session.id)
                            store.focusSession(session)
                        } label: {
                            HStack(spacing: 8) {
                                AgentIconView(
                                    agent: session.agent,
                                    orchestratedByT3: false,
                                    size: 18
                                )

                                VStack(alignment: .leading, spacing: 2) {
                                    HStack(spacing: 5) {
                                        Circle()
                                            .fill(session.status.accentColor)
                                            .frame(width: 6, height: 6)

                                        Text(session.status.chineseLabel)
                                            .font(.system(size: 10.5, weight: .bold))
                                            .foregroundStyle(session.status.accentColor)

                                        if session.orchestratedByT3 {
                                            Text("T3")
                                                .font(.system(size: 8.5, weight: .black, design: .rounded))
                                                .foregroundStyle(GlancePalette.oledBlack)
                                                .padding(.horizontal, 4)
                                                .padding(.vertical, 1)
                                                .background(
                                                    Capsule().fill(GlancePalette.creamInk.opacity(0.9))
                                                )
                                        }

                                        if let proj = session.projectName, !proj.isEmpty {
                                            Text(proj)
                                                .font(.system(size: 10, weight: .medium, design: .monospaced))
                                                .foregroundStyle(GlancePalette.slateTimePhrase)
                                                .lineLimit(1)
                                        }

                                        Spacer()

                                        Text(session.formattedDuration())
                                            .font(.system(size: 10, weight: .semibold, design: .monospaced))
                                            .monospacedDigit()
                                            .foregroundStyle(GlancePalette.mutedCreamInk)
                                    }

                                    Text(session.title)
                                        .font(.system(size: 11.5, weight: .medium))
                                        .foregroundStyle(GlancePalette.creamInk)
                                        .lineLimit(1)
                                        .truncationMode(.tail)
                                }
                            }
                            .padding(8)
                            .background(
                                RoundedRectangle(cornerRadius: 8, style: .continuous)
                                    .fill(isSelected ? Color.white.opacity(0.11) : Color.white.opacity(0.04))
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 8, style: .continuous)
                                            .stroke(
                                                isSelected ? session.status.accentColor.opacity(0.45) : Color.white.opacity(0.05),
                                                lineWidth: 0.75
                                            )
                                    )
                            )
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        }
    }

    // MARK: - Visual Studio

    private var visualStudioSection: some View {
        sectionCard(title: "外观与画面", icon: "cube.fill") {
            VStack(alignment: .leading, spacing: 10) {
                // Work themes
                chipRowLabel("工作画面")
                LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 6) {
                    ForEach(WorkScreenTheme.allCases) { theme in
                        chipButton(
                            title: theme.title,
                            isSelected: store.preferences.pinnedIdleTheme == nil && store.preferences.workTheme == theme
                        ) {
                            store.selectWorkTheme(theme)
                        }
                    }
                }

                // Right-side Hero Indicator
                chipRowLabel("右侧动态图标")
                HStack(spacing: 6) {
                    ForEach(HeroIndicatorStyle.allCases) { style in
                        chipButton(
                            title: style.title,
                            isSelected: store.preferences.heroIndicatorStyle == style
                        ) {
                            store.preferences.heroIndicatorStyle = style
                        }
                    }
                }

                if store.preferences.heroIndicatorStyle == .octopus {
                    chipRowLabel("小章鱼配色")
                    LazyVGrid(
                        columns: [GridItem(.flexible()), GridItem(.flexible()), GridItem(.flexible())],
                        spacing: 6
                    ) {
                        ForEach(OctopusColorPalette.allCases) { palette in
                            chipButton(
                                title: palette.title,
                                isSelected: store.preferences.octopusPalette == palette
                            ) {
                                store.preferences.octopusPalette = palette
                            }
                        }
                    }

                }

                if store.preferences.heroIndicatorStyle == .cloud {
                    chipRowLabel("云朵配色")
                    LazyVGrid(
                        columns: [GridItem(.flexible()), GridItem(.flexible()), GridItem(.flexible())],
                        spacing: 6
                    ) {
                        ForEach(CloudColorPalette.allCases) { palette in
                            chipButton(
                                title: palette.title,
                                isSelected: store.preferences.cloudPalette == palette
                            ) {
                                store.preferences.cloudPalette = palette
                            }
                        }
                    }
                }

                // Idle themes
                chipRowLabel("待机画面")
                LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible()), GridItem(.flexible())], spacing: 6) {
                    ForEach(IdleScreenTheme.allCases) { theme in
                        let isIdleActive = (store.snapshot.isIdle && store.preferences.idleTheme == theme)
                            || store.preferences.pinnedIdleTheme == theme
                        chipButton(
                            title: theme.title,
                            isSelected: isIdleActive
                        ) {
                            store.selectIdleTheme(theme)
                        }
                    }
                }

                // Size
                chipRowLabel("尺寸")
                HStack(spacing: 6) {
                    ForEach(CubeSizePreset.allCases) { size in
                        chipButton(
                            title: size.title,
                            isSelected: store.preferences.sizePreset == size
                        ) {
                            store.preferences.sizePreset = size
                        }
                    }
                }

                // Window level
                chipRowLabel("窗口层级")
                HStack(spacing: 6) {
                    ForEach(WindowLevelMode.allCases) { level in
                        chipButton(
                            title: level.title,
                            isSelected: store.preferences.windowLevel == level
                        ) {
                            store.preferences.windowLevel = level
                        }
                    }
                }

                // Alert style
                chipRowLabel("提醒风格")
                HStack(spacing: 6) {
                    ForEach(AlertCardStyle.allCases) { alertStyle in
                        chipButton(
                            title: alertStyle.title,
                            isSelected: store.preferences.alertCardStyle == alertStyle
                        ) {
                            store.preferences.alertCardStyle = alertStyle
                        }
                    }
                }

                Divider().overlay(Color.white.opacity(0.06))

                Toggle("多会话自动轮播", isOn: $store.preferences.autoRotateSessions)
                    .font(.system(size: 11.5, weight: .medium))
                    .toggleStyle(.switch)
                    .controlSize(.mini)

                Toggle("吸附屏幕边缘与底部居中", isOn: $store.preferences.snapToScreenEdges)
                    .font(.system(size: 11.5, weight: .medium))
                    .toggleStyle(.switch)
                    .controlSize(.mini)

                Toggle("OLED 像素微网格纹理", isOn: $store.preferences.showPixelGridOverlay)
                    .font(.system(size: 11.5, weight: .medium))
                    .toggleStyle(.switch)
                    .controlSize(.mini)
            }
        }
    }

    // MARK: - Connections & Hooks

    private var connectionsSection: some View {
        sectionCard(title: "Agent 接入状态", icon: "cable.connector") {
            VStack(spacing: 8) {
                HStack(spacing: 8) {
                    dbIndicator(name: "T3 Code", found: store.hookStatus.t3DatabaseFound)
                    dbIndicator(name: "Codex", found: store.hookStatus.codexDatabaseFound)
                    dbIndicator(name: "Antigravity", found: store.hookStatus.antigravityDatabaseFound)
                }

                Divider().overlay(Color.white.opacity(0.06))

                hookActionRow(
                    title: "Claude Code Hooks",
                    installed: store.hookStatus.claudeInstalled,
                    installAction: { store.installClaudeHooks() },
                    uninstallAction: { store.uninstallClaudeHooks() }
                )

                hookActionRow(
                    title: "Cursor Hooks",
                    installed: store.hookStatus.cursorInstalled,
                    installAction: { store.installCursorHooks() },
                    uninstallAction: { store.uninstallCursorHooks() }
                )

                if let msg = store.hookStatus.lastMessage, !msg.isEmpty {
                    Text(msg)
                        .font(.system(size: 10.5, weight: .medium))
                        .foregroundStyle(GlancePalette.slateTimePhrase)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .lineLimit(2)
                }
            }
        }
    }

    private func dbIndicator(name: String, found: Bool) -> some View {
        HStack(spacing: 5) {
            Circle()
                .fill(found ? GlancePalette.allSetLime : Color.white.opacity(0.24))
                .frame(width: 6, height: 6)
            Text(name)
                .font(.system(size: 10.5, weight: .semibold))
                .foregroundStyle(found ? GlancePalette.creamInk : GlancePalette.stillThereMist)
                .lineLimit(1)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 5)
        .padding(.horizontal, 6)
        .background(
            RoundedRectangle(cornerRadius: 6, style: .continuous)
                .fill(Color.white.opacity(0.05))
        )
    }

    private func hookActionRow(
        title: String,
        installed: Bool,
        installAction: @escaping () -> Void,
        uninstallAction: @escaping () -> Void
    ) -> some View {
        HStack {
            HStack(spacing: 6) {
                Circle()
                    .fill(installed ? GlancePalette.allSetLime : GlancePalette.stillThereMist.opacity(0.5))
                    .frame(width: 6, height: 6)
                Text(title)
                    .font(.system(size: 11.5, weight: .medium))
                    .foregroundStyle(GlancePalette.creamInk)
            }

            Spacer()

            Button {
                if installed {
                    uninstallAction()
                } else {
                    installAction()
                }
            } label: {
                Text(installed ? "卸载" : "一键安装")
                    .font(.system(size: 10.5, weight: .semibold))
                    .foregroundStyle(installed ? GlancePalette.checkInCrimson : GlancePalette.oledBlack)
                    .padding(.horizontal, 9)
                    .padding(.vertical, 4)
                    .background(
                        RoundedRectangle(cornerRadius: 6, style: .continuous)
                            .fill(installed ? GlancePalette.checkInCrimson.opacity(0.16) : GlancePalette.creamInk)
                    )
            }
            .buttonStyle(.plain)
        }
    }

    // MARK: - LAN Mirror

    private var lanMirrorSection: some View {
        let baseURL = store.snapshot.lanURL ?? "http://localhost:\(store.snapshot.serverPort)"
        let fullURL = "\(baseURL)?code=\(store.snapshot.pairingCode)"

        return sectionCard(title: "手机 OLED 副屏", icon: "iphone.gen3") {
            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 6) {
                    if let url = URL(string: fullURL) {
                        Link(destination: url) {
                            Text(baseURL)
                                .font(.system(size: 11, weight: .semibold, design: .monospaced))
                                .foregroundStyle(GlancePalette.onItLavender)
                                .lineLimit(1)
                                .truncationMode(.middle)
                        }
                    } else {
                        Text(baseURL)
                            .font(.system(size: 11, weight: .semibold, design: .monospaced))
                            .foregroundStyle(GlancePalette.onItLavender)
                    }

                    Spacer()

                    Button {
                        copyToPasteboard(fullURL)
                        copiedURL = true
                        Task {
                            try? await Task.sleep(for: .seconds(1.5))
                            copiedURL = false
                        }
                    } label: {
                        Text(copiedURL ? "已复制" : "复制链接")
                            .font(.system(size: 10, weight: .semibold))
                            .foregroundStyle(copiedURL ? GlancePalette.allSetLime : GlancePalette.creamInk)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 4)
                            .background(
                                RoundedRectangle(cornerRadius: 6, style: .continuous)
                                    .fill(Color.white.opacity(0.08))
                            )
                    }
                    .buttonStyle(.plain)
                }

                HStack(spacing: 8) {
                    Text("配对码")
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(GlancePalette.slateTimePhrase)

                    Text(store.snapshot.pairingCode)
                        .font(.system(size: 13, weight: .bold, design: .monospaced))
                        .tracking(1.6)
                        .foregroundStyle(GlancePalette.creamInk)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 3)
                        .background(
                            RoundedRectangle(cornerRadius: 6, style: .continuous)
                                .fill(GlancePalette.oledBlack)
                        )

                    Spacer()

                    Button {
                        store.regeneratePairingCode()
                    } label: {
                        Label("刷新配对码", systemImage: "arrow.clockwise")
                            .font(.system(size: 10, weight: .semibold))
                            .foregroundStyle(GlancePalette.creamInk.opacity(0.85))
                            .padding(.horizontal, 8)
                            .padding(.vertical, 4)
                            .background(
                                RoundedRectangle(cornerRadius: 6, style: .continuous)
                                    .fill(Color.white.opacity(0.08))
                            )
                    }
                    .buttonStyle(.plain)
                }

                Text("iPhone Safari 打开后添加到主屏幕即可常亮")
                    .font(.system(size: 10, weight: .medium))
                    .foregroundStyle(GlancePalette.slateTimePhrase)
            }
        }
    }

    // MARK: - Helpers

    private func sectionCard<Content: View>(
        title: String,
        icon: String,
        @ViewBuilder content: () -> Content
    ) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 5) {
                Image(systemName: icon)
                    .font(.system(size: 10.5, weight: .semibold))
                    .foregroundStyle(GlancePalette.slateTimePhrase)
                Text(title)
                    .font(.system(size: 11, weight: .bold, design: .rounded))
                    .foregroundStyle(GlancePalette.mutedCreamInk)
            }

            content()
        }
        .padding(10)
        .background(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .fill(Color(hex: 0x15171E))
                .overlay(
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .stroke(Color.white.opacity(0.07), lineWidth: 0.75)
                )
        )
    }

    private func chipRowLabel(_ title: String) -> some View {
        Text(title)
            .font(.system(size: 10, weight: .semibold))
            .foregroundStyle(GlancePalette.slateTimePhrase)
    }

    private func chipButton(
        title: String,
        isSelected: Bool,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            Text(title)
                .font(.system(size: 10.5, weight: .semibold, design: .rounded))
                .lineLimit(1)
                .minimumScaleFactor(0.78)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 5)
                .padding(.horizontal, 6)
                .foregroundStyle(isSelected ? GlancePalette.oledBlack : GlancePalette.creamInk.opacity(0.86))
                .background(
                    RoundedRectangle(cornerRadius: 6, style: .continuous)
                        .fill(isSelected ? GlancePalette.creamInk : Color.white.opacity(0.06))
                )
        }
        .buttonStyle(.plain)
    }

    private func copyToPasteboard(_ text: String) {
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(text, forType: .string)
    }
}
