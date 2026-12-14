import AppKit
import FizzBoxCore
import SwiftUI

public enum PopoverTab: String, CaseIterable, Identifiable, Sendable {
    case usage
    case controls

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .usage: return "额度 & 用量"
        case .controls: return "方屏控制"
        }
    }

    public func title(in language: AppLanguage) -> String {
        let strings = AppStrings(language)
        switch self {
        case .usage: return strings.usageTabTitle
        case .controls: return strings.controlsTabTitle
        }
    }
}

public struct MenuBarPopoverView: View {
    @Environment(\.appFontStyle) private var appFontStyle

    @Bindable public var store: FizzBoxStore
    public var onToggleCube: (() -> Void)?
    public var onSnapToBottomCenter: (() -> Void)?
    public var isLiveInteractive: Bool = true
    public var usesOwnBackdrop: Bool = true
    public var initialTab: PopoverTab = .usage
    public var onTabChange: ((PopoverTab) -> Void)?

    @State private var copiedURL: Bool = false
    @State private var copyResetTask: Task<Void, Never>?
    @State private var selectedTab: PopoverTab
    @State private var isSessionsExpanded: Bool = true
    @State private var isPresetsExpanded: Bool = false

    public init(
        store: FizzBoxStore,
        onToggleCube: (() -> Void)? = nil,
        onSnapToBottomCenter: (() -> Void)? = nil,
        isLiveInteractive: Bool = true,
        usesOwnBackdrop: Bool = true,
        initialTab: PopoverTab = .usage,
        onTabChange: ((PopoverTab) -> Void)? = nil
    ) {
        self.store = store
        self.onToggleCube = onToggleCube
        self.onSnapToBottomCenter = onSnapToBottomCenter
        self.isLiveInteractive = isLiveInteractive
        self.usesOwnBackdrop = usesOwnBackdrop
        self.initialTab = initialTab
        self.onTabChange = onTabChange
        _selectedTab = State(initialValue: initialTab)
    }

    private var strings: AppStrings {
        AppStrings(store.preferences.language)
    }

    private var language: AppLanguage {
        store.preferences.language
    }

    public var body: some View {
        VStack(spacing: 0) {
            topHeaderSection
                .padding(.horizontal, 14)
                .padding(.top, 14)
                .padding(.bottom, 10)

            Divider().overlay(Color.white.opacity(0.08))

            tabContent
        }
        .frame(width: 432)
        .background {
            if usesOwnBackdrop {
                NativeGlassPopoverBackdrop(
                    statusAccent: headerStatus.accentColor,
                    isLiveInteractive: isLiveInteractive,
                    translucentGradient: selectedTab == .usage,
                    glassStyle: store.preferences.panelGlassStyle
                )
            }
        }
        .foregroundStyle(GlancePalette.creamInk)
        .environment(\.appFontStyle, store.preferences.fontStyle)
        .preferredColorScheme(.dark)
        .onDisappear {
            copyResetTask?.cancel()
            copyResetTask = nil
        }
    }

    @ViewBuilder
    private var tabContent: some View {
        switch selectedTab {
        case .usage:
            PopoverUsageDashboard(
                store: store,
                isLiveInteractive: isLiveInteractive,
                onOpenControls: { selectTab(.controls) }
            )
        case .controls:
            if isLiveInteractive {
                ScrollView(.vertical, showsIndicators: false) {
                    controlsBody
                }
                .frame(height: 540)
            } else {
                controlsBody
            }
        }
    }

    private var controlsBody: some View {
        VStack(spacing: 12) {
            demoSection
            sessionsSection
            visualStudioSection
            connectionsSection
            lanMirrorSection
        }
        .padding(14)
    }

    private var topHeaderSection: some View {
        let s = strings
        return HStack(spacing: 8) {
            NativeGlassChip(
                cornerRadius: 7,
                isSelected: true,
                accent: headerStatus.accentColor,
                isLiveInteractive: isLiveInteractive
            ) {
                Group {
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
                .frame(width: 26, height: 26)
            }

            HStack(spacing: 6) {
                Text("FizzBox")
                    .font(AppFontRegistry.font(size: 14, weight: .bold, style: appFontStyle))
                    .foregroundStyle(GlancePalette.creamInk)

                statusPill
            }

            Spacer(minLength: 4)

            tabSwitcher

            LanguageTogglePill(language: language) {
                store.toggleLanguage()
            }
            .help(s.languageHelp)

            Button {
                if let onToggleCube {
                    onToggleCube()
                } else {
                    store.isCubeVisible.toggle()
                }
            } label: {
                Image(systemName: store.isCubeVisible ? "eye.fill" : "eye.slash")
                    .font(.system(size: 11.5, weight: .semibold))
                    .foregroundStyle(store.isCubeVisible ? GlancePalette.creamInk : GlancePalette.stillThereMist)
                    .frame(width: 26, height: 26)
                    .nativeGlassInteractiveCircle(
                        accent: GlancePalette.creamInk,
                        isHighlighted: store.isCubeVisible,
                        isLiveInteractive: isLiveInteractive
                    )
            }
            .buttonStyle(.plain)
            .help(store.isCubeVisible ? s.hideCubeHelp : s.showCubeHelp)
        }
    }

    private var tabSwitcher: some View {
        HStack(spacing: 2) {
            ForEach(PopoverTab.allCases) { tab in
                Button {
                    selectTab(tab)
                } label: {
                    Text(tab.title(in: language))
                        .font(AppFontRegistry.font(size: 9.5, weight: .semibold, style: appFontStyle))
                        .foregroundStyle(
                            selectedTab == tab
                                ? GlancePalette.creamInk
                                : GlancePalette.creamInk.opacity(0.52)
                        )
                        .padding(.horizontal, 7)
                        .padding(.vertical, 4)
                        .background(
                            Capsule()
                                .fill(Color.white.opacity(selectedTab == tab ? 0.16 : 0.01))
                        )
                }
                .buttonStyle(.plain)
            }
        }
        .padding(2)
        .background(
            Capsule()
                .fill(Color.white.opacity(0.045))
                .overlay(Capsule().stroke(Color.white.opacity(0.08), lineWidth: 0.5))
        )
    }

    private func selectTab(_ tab: PopoverTab) {
        selectedTab = tab
        onTabChange?(tab)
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
        let s = strings
        let attention = store.snapshot.needsAttentionCount
        let working = store.snapshot.workingCount
        let text: String
        let color: Color

        if attention > 0 {
            text = s.waiting(attention)
            color = GlancePalette.yourTurnCoral
        } else if let count = store.snapshot.activeSession?.activeSubagentCount, count > 0 {
            text = s.subagentsRunning(count)
            color = GlancePalette.onItLavender
        } else if working > 0 {
            text = s.working(working)
            color = GlancePalette.onItLavender
        } else if !store.snapshot.isIdle {
            text = s.ready
            color = GlancePalette.allSetLime
        } else {
            text = s.idle
            color = GlancePalette.slateTimePhrase
        }

        return Text(text)
            .font(AppFontRegistry.font(size: 10, weight: .bold, style: appFontStyle))
            .foregroundStyle(color)
            .padding(.horizontal, 6)
            .padding(.vertical, 2)
            .background(
                Capsule()
                    .fill(
                        LinearGradient(
                            colors: [Color.white.opacity(0.14), color.opacity(0.18)],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                    .overlay(
                        Capsule()
                            .stroke(
                                LinearGradient(
                                    colors: [Color.white.opacity(0.36), .clear],
                                    startPoint: .top,
                                    endPoint: .bottom
                                ),
                                lineWidth: 0.5
                            )
                    )
            )
    }

    private var demoSection: some View {
        let s = strings
        return sectionCard(title: s.quickPreviewTitle, icon: "sparkles") {
            let columns = [
                GridItem(.flexible(), spacing: 6),
                GridItem(.flexible(), spacing: 6),
                GridItem(.flexible(), spacing: 6),
                GridItem(.flexible(), spacing: 6)
            ]

            VStack(spacing: 8) {
                HStack(spacing: 8) {
                    Button {
                        onSnapToBottomCenter?()
                    } label: {
                        NativeGlassChip(
                            cornerRadius: 7,
                            isLiveInteractive: isLiveInteractive
                        ) {
                            Label(s.snapToBottom, systemImage: "dock.rectangle")
                                .font(.system(size: 10.5, weight: .semibold))
                                .foregroundStyle(GlancePalette.creamInk.opacity(0.92))
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 6)
                        }
                    }
                    .buttonStyle(.plain)

                    Button {
                        store.toggleDemoMode()
                    } label: {
                        NativeGlassChip(
                            cornerRadius: 7,
                            isSelected: store.isDemoMode,
                            accent: GlancePalette.allSetLime,
                            isLiveInteractive: isLiveInteractive
                        ) {
                            HStack(spacing: 5) {
                                Circle()
                                    .fill(store.isDemoMode ? GlancePalette.allSetLime : Color.white.opacity(0.28))
                                    .frame(width: 6, height: 6)
                                Text(s.demoMode)
                                    .font(.system(size: 10.5, weight: .semibold))
                            }
                            .foregroundStyle(store.isDemoMode ? GlancePalette.allSetLime : GlancePalette.creamInk.opacity(0.85))
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 6)
                        }
                    }
                    .buttonStyle(.plain)
                }

                HStack(spacing: 6) {
                    Text(s.bezelLabel)
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundStyle(GlancePalette.slateTimePhrase)
                        .frame(width: 36, alignment: .leading)

                    ForEach(BezelStyle.allCases) { bezel in
                        chipButton(
                            title: bezel.title(in: language),
                            isSelected: store.preferences.bezelStyle == bezel
                        ) {
                            store.preferences.bezelStyle = bezel
                        }
                    }
                }

                Button {
                    withAnimation(.easeInOut(duration: 0.18)) {
                        isPresetsExpanded.toggle()
                    }
                } label: {
                    HStack(spacing: 4) {
                        chipRowLabel(s.statusPresetsLabel)

                        Spacer(minLength: 0)

                        Text(isPresetsExpanded ? s.collapse : s.expandAll)
                            .font(.system(size: 8.5, weight: .semibold, design: .rounded))
                            .foregroundStyle(GlancePalette.slateTimePhrase)

                        Image(systemName: isPresetsExpanded ? "chevron.down" : "chevron.right")
                            .font(.system(size: 8, weight: .bold))
                            .foregroundStyle(GlancePalette.slateTimePhrase)
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)

                LazyVGrid(columns: columns, spacing: 6) {
                    ForEach(visiblePresets) { preset in
                        let isSelected = store.isDemoMode && store.activeDemoPreset == preset
                        Button {
                            store.setDemoPreset(preset)
                        } label: {
                            NativeGlassChip(
                                cornerRadius: 6,
                                isSelected: isSelected,
                                accent: GlancePalette.creamInk,
                                isLiveInteractive: isLiveInteractive
                            ) {
                                Text(shortTitle(for: preset, s: s))
                                    .font(.system(size: 10.5, weight: .semibold, design: .rounded))
                                    .lineLimit(1)
                                    .minimumScaleFactor(0.8)
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 5)
                                    .padding(.horizontal, 4)
                                    .foregroundStyle(isSelected ? GlancePalette.creamInk : GlancePalette.creamInk.opacity(0.86))
                            }
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        }
    }

    private var visiblePresets: [DemoPreset] {
        if isPresetsExpanded {
            return DemoPreset.allCases
        }
        return Array(DemoPreset.allCases.prefix(4))
    }

    private func shortTitle(for preset: DemoPreset, s: AppStrings) -> String {
        switch preset {
        case .multiSession: return s.multiSessionShort
        case .idle: return s.idleShort
        default: return preset.title(in: language)
        }
    }

    private var sessionsSection: some View {
        let s = strings
        return NativeGlassSectionCard(cornerRadius: 12) {
            VStack(alignment: .leading, spacing: 8) {
                Button {
                    withAnimation(.easeInOut(duration: 0.18)) {
                        isSessionsExpanded.toggle()
                    }
                } label: {
                    HStack(spacing: 5) {
                        Image(systemName: "square.stack.3d.up.fill")
                            .font(.system(size: 10.5, weight: .semibold))
                            .foregroundStyle(GlancePalette.slateTimePhrase)

                        Text(s.activeSessionsTitle(store.snapshot.sessions.count))
                            .font(AppFontRegistry.font(size: 11, weight: .bold, style: appFontStyle))
                            .foregroundStyle(GlancePalette.mutedCreamInk)

                        if !isSessionsExpanded {
                            collapsedSessionSummary
                        }

                        Spacer(minLength: 0)

                        Image(systemName: isSessionsExpanded ? "chevron.down" : "chevron.right")
                            .font(.system(size: 8.5, weight: .bold))
                            .foregroundStyle(GlancePalette.slateTimePhrase)
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)

                if isSessionsExpanded {
                    sessionsContent(s)
                        .transition(.opacity.combined(with: .move(edge: .top)))
                }
            }
            .padding(10)
        }
    }

    private var collapsedSessionSummary: some View {
        HStack(spacing: 4) {
            ForEach(AgentStatus.allCases, id: \.self) { status in
                let count = store.snapshot.sessions.filter { $0.status == status }.count
                if count > 0 {
                    HStack(spacing: 2) {
                        Circle()
                            .fill(status.accentColor)
                            .frame(width: 4, height: 4)
                        Text("\(count)")
                            .font(.system(size: 8, weight: .bold, design: .rounded))
                            .monospacedDigit()
                            .foregroundStyle(GlancePalette.slateTimePhrase)
                    }
                }
            }
        }
    }

    @ViewBuilder
    private func sessionsContent(_ s: AppStrings) -> some View {
            if store.snapshot.sessions.isEmpty {
                HStack(spacing: 8) {
                    Image(systemName: "moon.stars")
                        .font(.system(size: 12))
                        .foregroundStyle(GlancePalette.slateTimePhrase)
                    Text(s.noActiveSessions)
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

                                        Text(session.status.label(in: language))
                                            .font(AppFontRegistry.font(size: 10.5, weight: .bold, style: appFontStyle))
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
                                                .font(GlancePalette.monoFont(size: 10, weight: .medium, style: appFontStyle))
                                                .foregroundStyle(GlancePalette.slateTimePhrase)
                                                .lineLimit(1)
                                        }

                                        Spacer()

                                        Text(session.formattedDuration())
                                            .font(GlancePalette.monoFont(size: 10, weight: .semibold, style: appFontStyle))
                                            .monospacedDigit()
                                            .foregroundStyle(GlancePalette.mutedCreamInk)
                                    }

                                    Text(session.title)
                                        .font(AppFontRegistry.font(size: 11.5, weight: .medium, style: appFontStyle))
                                        .foregroundStyle(GlancePalette.creamInk)
                                        .lineLimit(1)
                                        .truncationMode(.tail)
                                }
                            }
                            .padding(8)
                            .background(
                                RoundedRectangle(cornerRadius: 8, style: .continuous)
                                    .fill(
                                        LinearGradient(
                                            colors: [
                                                Color.white.opacity(isSelected ? 0.15 : 0.06),
                                                Color(hex: 0x0A0D15).opacity(isSelected ? 0.34 : 0.20)
                                            ],
                                            startPoint: .topLeading,
                                            endPoint: .bottomTrailing
                                        )
                                    )
                                    .overlay(alignment: .leading) {
                                        Capsule()
                                            .fill(
                                                LinearGradient(
                                                    colors: [
                                                        session.status.accentColor.opacity(0.95),
                                                        session.status.accentColor.opacity(0.30)
                                                    ],
                                                    startPoint: .top,
                                                    endPoint: .bottom
                                                )
                                            )
                                            .frame(width: 2.5)
                                            .padding(.vertical, 7)
                                            .shadow(
                                                color: session.status.accentColor.opacity(0.55),
                                                radius: 4
                                            )
                                    }
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 8, style: .continuous)
                                            .stroke(
                                                isSelected
                                                    ? session.status.accentColor.opacity(0.55)
                                                    : Color.white.opacity(0.10),
                                                lineWidth: isSelected ? 1.0 : 0.75
                                            )
                                    )
                            )
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
    }


    private var visualStudioSection: some View {
        let s = strings
        return sectionCard(title: s.appearanceTitle, icon: "cube.fill") {
            VStack(alignment: .leading, spacing: 10) {
                chipRowLabel(s.usageOverlayLabel)
                HStack(spacing: 6) {
                    ForEach(CubeUsageOverlayMode.allCases) { mode in
                        chipButton(
                            title: mode.title(in: language),
                            isSelected: store.preferences.cubeUsageOverlay == mode
                        ) {
                            store.setCubeUsageOverlay(mode)
                        }
                    }
                }

                chipRowLabel(s.workScreenLabel)
                LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 6) {
                    ForEach(WorkScreenTheme.allCases) { theme in
                        chipButton(
                            title: theme.title(in: language),
                            isSelected: store.preferences.pinnedIdleTheme == nil && store.preferences.workTheme == theme
                        ) {
                            store.selectWorkTheme(theme)
                        }
                    }
                }

                chipRowLabel(s.indicatorLabel)
                HStack(spacing: 6) {
                    ForEach(HeroIndicatorStyle.allCases) { style in
                        chipButton(
                            title: style.title(in: language),
                            isSelected: store.preferences.heroIndicatorStyle == style
                        ) {
                            store.preferences.heroIndicatorStyle = style
                        }
                    }
                }

                if store.preferences.heroIndicatorStyle == .octopus {
                    chipRowLabel(s.octopusPaletteLabel)
                    LazyVGrid(
                        columns: [GridItem(.flexible()), GridItem(.flexible()), GridItem(.flexible())],
                        spacing: 6
                    ) {
                        ForEach(OctopusColorPalette.allCases) { palette in
                            chipButton(
                                title: palette.title(in: language),
                                isSelected: store.preferences.octopusPalette == palette
                            ) {
                                store.preferences.octopusPalette = palette
                            }
                        }
                    }

                }

                if store.preferences.heroIndicatorStyle == .cloud {
                    chipRowLabel(s.cloudPaletteLabel)
                    LazyVGrid(
                        columns: [GridItem(.flexible()), GridItem(.flexible()), GridItem(.flexible())],
                        spacing: 6
                    ) {
                        ForEach(CloudColorPalette.allCases) { palette in
                            chipButton(
                                title: palette.title(in: language),
                                isSelected: store.preferences.cloudPalette == palette
                            ) {
                                store.preferences.cloudPalette = palette
                            }
                        }
                    }
                }

                chipRowLabel(s.idleScreenLabel)
                LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible()), GridItem(.flexible())], spacing: 6) {
                    ForEach(IdleScreenTheme.allCases) { theme in
                        let isIdleActive = (store.snapshot.isIdle && store.preferences.idleTheme == theme)
                            || store.preferences.pinnedIdleTheme == theme
                        chipButton(
                            title: theme.title(in: language),
                            isSelected: isIdleActive
                        ) {
                            store.selectIdleTheme(theme)
                        }
                    }
                }

                chipRowLabel(s.sizeLabel)
                HStack(spacing: 6) {
                    ForEach(CubeSizePreset.allCases) { size in
                        chipButton(
                            title: size.title(in: language),
                            isSelected: store.preferences.sizePreset == size
                        ) {
                            store.preferences.sizePreset = size
                        }
                    }
                }

                chipRowLabel(s.windowLevelLabel)
                HStack(spacing: 6) {
                    ForEach(WindowLevelMode.allCases) { level in
                        chipButton(
                            title: level.title(in: language),
                            isSelected: store.preferences.windowLevel == level
                        ) {
                            store.preferences.windowLevel = level
                        }
                    }
                }

                chipRowLabel(s.fontStyleLabel)
                HStack(spacing: 6) {
                    ForEach(AppFontStyle.allCases) { style in
                        chipButton(
                            title: style.title(in: language),
                            isSelected: store.preferences.fontStyle == style
                        ) {
                            store.preferences.fontStyle = style
                        }
                    }
                }

                chipRowLabel(s.panelGlassLabel)
                HStack(spacing: 6) {
                    ForEach(PanelGlassStyle.allCases) { glassStyle in
                        chipButton(
                            title: glassStyle.title(in: language),
                            isSelected: store.preferences.panelGlassStyle == glassStyle
                        ) {
                            store.preferences.panelGlassStyle = glassStyle
                        }
                    }
                }

                chipRowLabel(s.alertStyleLabel)
                HStack(spacing: 6) {
                    ForEach(AlertCardStyle.allCases) { alertStyle in
                        chipButton(
                            title: alertStyle.title(in: language),
                            isSelected: store.preferences.alertCardStyle == alertStyle
                        ) {
                            store.preferences.alertCardStyle = alertStyle
                        }
                    }
                }

                Divider().overlay(Color.white.opacity(0.06))

                glassToggleRow(
                    title: s.autoRotateLabel,
                    isOn: store.preferences.autoRotateSessions
                ) {
                    store.preferences.autoRotateSessions.toggle()
                }

                glassToggleRow(
                    title: s.snapEdgesLabel,
                    isOn: store.preferences.snapToScreenEdges
                ) {
                    store.preferences.snapToScreenEdges.toggle()
                }

                glassToggleRow(
                    title: s.pixelGridLabel,
                    isOn: store.preferences.showPixelGridOverlay
                ) {
                    store.preferences.showPixelGridOverlay.toggle()
                }
            }
        }
    }


    private var connectionsSection: some View {
        let s = strings
        return sectionCard(title: s.connectionsTitle, icon: "cable.connector") {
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
                .font(AppFontRegistry.font(size: 10.5, weight: .semibold, style: appFontStyle))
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
        .overlay(
            RoundedRectangle(cornerRadius: 6, style: .continuous)
                .stroke(
                    LinearGradient(
                        colors: [Color.white.opacity(0.22), .clear],
                        startPoint: .top,
                        endPoint: .bottom
                    ),
                    lineWidth: 0.5
                )
        )
    }

    private func hookActionRow(
        title: String,
        installed: Bool,
        installAction: @escaping () -> Void,
        uninstallAction: @escaping () -> Void
    ) -> some View {
        let s = strings
        return HStack {
            HStack(spacing: 6) {
                Circle()
                    .fill(installed ? GlancePalette.allSetLime : GlancePalette.stillThereMist.opacity(0.5))
                    .frame(width: 6, height: 6)
                Text(title)
                    .font(AppFontRegistry.font(size: 11.5, weight: .medium, style: appFontStyle))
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
                NativeGlassChip(
                    cornerRadius: 6,
                    isSelected: !installed,
                    accent: installed ? GlancePalette.checkInCrimson : GlancePalette.creamInk,
                    isLiveInteractive: isLiveInteractive
                ) {
                    Text(installed ? s.uninstall : s.install)
                        .font(.system(size: 10.5, weight: .semibold))
                        .foregroundStyle(installed ? GlancePalette.checkInCrimson : GlancePalette.creamInk)
                        .padding(.horizontal, 9)
                        .padding(.vertical, 4)
                }
            }
            .buttonStyle(.plain)
        }
    }

    private var lanMirrorSection: some View {
        let s = strings
        let baseURL = store.snapshot.lanURL ?? "http://localhost:\(store.snapshot.serverPort)"
        let fullURL = "\(baseURL)?code=\(store.snapshot.pairingCode)"

        return sectionCard(title: s.phoneMirrorTitle, icon: "iphone.gen3") {
            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 6) {
                    if let url = URL(string: fullURL) {
                        Button {
                            NSWorkspace.shared.open(url)
                        } label: {
                            Text(baseURL)
                                .font(GlancePalette.monoFont(size: 11, weight: .semibold, style: appFontStyle))
                                .foregroundStyle(GlancePalette.onItLavender)
                                .lineLimit(1)
                                .truncationMode(.middle)
                        }
                        .buttonStyle(.plain)
                        .help(s.openPhoneMirrorHelp)
                    } else {
                        Text(baseURL)
                            .font(GlancePalette.monoFont(size: 11, weight: .semibold, style: appFontStyle))
                            .foregroundStyle(GlancePalette.onItLavender)
                    }

                    Spacer()

                    Button {
                        copyResetTask?.cancel()
                        copyToPasteboard(fullURL)
                        copiedURL = true
                        copyResetTask = Task { @MainActor in
                            try? await Task.sleep(for: .seconds(1.5))
                            guard !Task.isCancelled else { return }
                            copiedURL = false
                        }
                    } label: {
                        NativeGlassChip(
                            cornerRadius: 6,
                            isSelected: copiedURL,
                            accent: GlancePalette.allSetLime,
                            isLiveInteractive: isLiveInteractive
                        ) {
                            Text(copiedURL ? s.copied : s.copyLink)
                                .font(.system(size: 10, weight: .semibold))
                                .foregroundStyle(copiedURL ? GlancePalette.allSetLime : GlancePalette.creamInk)
                                .padding(.horizontal, 8)
                                .padding(.vertical, 4)
                        }
                    }
                    .buttonStyle(.plain)
                }

                HStack(spacing: 8) {
                    Text(s.pairingCodeLabel)
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(GlancePalette.slateTimePhrase)

                    Text(store.snapshot.pairingCode)
                        .font(GlancePalette.monoFont(size: 13, weight: .bold, style: appFontStyle))
                        .tracking(1.6)
                        .foregroundStyle(GlancePalette.creamInk)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 3)
                        .background(
                            RoundedRectangle(cornerRadius: 6, style: .continuous)
                                .fill(Color(hex: 0x05070C).opacity(0.42))
                                .overlay(
                                    LinearGradient(
                                        colors: [Color.black.opacity(0.30), .clear],
                                        startPoint: .top,
                                        endPoint: .bottom
                                    )
                                    .frame(height: 7)
                                    .frame(maxHeight: .infinity, alignment: .top)
                                    .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
                                )
                                .overlay(
                                    RoundedRectangle(cornerRadius: 6, style: .continuous)
                                        .stroke(
                                            LinearGradient(
                                                colors: [
                                                    Color.black.opacity(0.55),
                                                    Color.white.opacity(0.04),
                                                    Color.white.opacity(0.14)
                                                ],
                                                startPoint: .top,
                                                endPoint: .bottom
                                            ),
                                            lineWidth: 0.75
                                        )
                                )
                        )

                    Spacer()

                    Button {
                        store.regeneratePairingCode()
                    } label: {
                        NativeGlassChip(
                            cornerRadius: 6,
                            isLiveInteractive: isLiveInteractive
                        ) {
                            Label(s.newPairingCode, systemImage: "arrow.clockwise")
                                .font(.system(size: 10, weight: .semibold))
                                .foregroundStyle(GlancePalette.creamInk.opacity(0.85))
                                .padding(.horizontal, 8)
                                .padding(.vertical, 4)
                        }
                    }
                    .buttonStyle(.plain)
                }

                Text(s.phoneHint)
                    .font(.system(size: 10, weight: .medium))
                    .foregroundStyle(GlancePalette.slateTimePhrase)
            }
        }
    }

    private func sectionCard<Content: View>(
        title: String,
        icon: String,
        @ViewBuilder content: () -> Content
    ) -> some View {
        NativeGlassSectionCard(cornerRadius: 12) {
            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 5) {
                    Image(systemName: icon)
                        .font(.system(size: 10.5, weight: .semibold))
                        .foregroundStyle(GlancePalette.slateTimePhrase)
                    Text(title)
                        .font(AppFontRegistry.font(size: 11, weight: .bold, style: appFontStyle))
                        .foregroundStyle(GlancePalette.mutedCreamInk)
                }

                content()
            }
            .padding(10)
        }
    }

    private func chipRowLabel(_ title: String) -> some View {
        Text(title)
            .font(AppFontRegistry.font(size: 10, weight: .semibold, style: appFontStyle))
            .foregroundStyle(GlancePalette.slateTimePhrase)
    }

    private func glassToggleRow(
        title: String,
        isOn: Bool,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            HStack {
                Text(title)
                    .font(.system(size: 11.5, weight: .medium))
                    .foregroundStyle(GlancePalette.creamInk)

                Spacer()

                Capsule()
                    .fill(
                        isOn
                            ? GlancePalette.allSetLime.opacity(0.82)
                            : Color.white.opacity(0.14)
                    )
                    .frame(width: 27, height: 15)
                    .overlay(alignment: isOn ? .trailing : .leading) {
                        Circle()
                            .fill(isOn ? GlancePalette.oledBlack.opacity(0.88) : Color.white.opacity(0.72))
                            .frame(width: 11, height: 11)
                            .padding(.horizontal, 2)
                    }
                    .overlay(
                        Capsule()
                            .stroke(
                                LinearGradient(
                                    colors: [Color.white.opacity(0.35), .clear],
                                    startPoint: .top,
                                    endPoint: .bottom
                                ),
                                lineWidth: 0.5
                            )
                    )
            }
            .contentShape(Rectangle())
            .padding(.vertical, 1)
        }
        .buttonStyle(.plain)
        .accessibilityValue(isOn ? strings.onAccessibility : strings.offAccessibility)
    }

    private func chipButton(
        title: String,
        isSelected: Bool,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            NativeGlassChip(
                cornerRadius: 6,
                isSelected: isSelected,
                accent: GlancePalette.creamInk,
                isLiveInteractive: isLiveInteractive
            ) {
                HStack(spacing: 4) {
                    if isSelected {
                        Circle()
                            .fill(GlancePalette.creamInk)
                            .frame(width: 3.5, height: 3.5)
                    }
                    Text(title)
                        .lineLimit(1)
                        .minimumScaleFactor(0.78)
                }
                .font(AppFontRegistry.font(size: 10.5, weight: .semibold, style: appFontStyle))
                .frame(maxWidth: .infinity)
                .padding(.vertical, 5)
                .padding(.horizontal, 6)
                .foregroundStyle(isSelected ? GlancePalette.creamInk : GlancePalette.creamInk.opacity(0.86))
            }
        }
        .buttonStyle(.plain)
    }

    private func copyToPasteboard(_ text: String) {
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(text, forType: .string)
    }
}

private struct PopoverUsageDashboard: View {
    let store: FizzBoxStore
    let isLiveInteractive: Bool
    let onOpenControls: () -> Void

    @State private var contentHeight: CGFloat = 0

    var body: some View {
        Group {
            if isLiveInteractive, contentHeight > 660 {
                ScrollView(.vertical, showsIndicators: false) {
                    dashboard
                }
                .frame(height: 660)
            } else {
                dashboard
            }
        }
    }

    private var dashboard: some View {
        UsageDashboardView(
            store: store,
            now: Date(),
            isLiveInteractive: isLiveInteractive,
            showBackToControls: false,
            showsLanguageToggle: false,
            onOpenControls: onOpenControls,
            usesScrollView: false
        )
        .fixedSize(horizontal: false, vertical: true)
        .onGeometryChange(for: CGFloat.self) { proxy in
            proxy.size.height
        } action: { height in
            if abs(contentHeight - height) > 0.5 {
                contentHeight = height
            }
        }
    }
}
