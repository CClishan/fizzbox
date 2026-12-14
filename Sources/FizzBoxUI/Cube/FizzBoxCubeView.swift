import FizzBoxCore
import SwiftUI

public struct FizzBoxCubeView: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    public var store: FizzBoxStore
    public var isInteractive: Bool
    public var fixedDate: Date?
    public var forceFlipSide: Bool?
    public var phaseOverride: Double?
    public var shadowPadding: CGFloat
    public var showHoverDockSlot: Bool
    public var forceShowHoverDock: Bool
    public var onFocusSession: ((AgentSession) -> Void)?
    public var onToggleUsageDashboard: (() -> Void)?

    @State private var isHoveringCube: Bool = false
    @State private var isHoveringDock: Bool = false
    @State private var isHoverHUDVisible: Bool = false
    @State private var hoverHideTask: Task<Void, Never>?
    @State private var gazeController = HoverGazeController()
    @State private var cloudPokeIndex: Int = 0

    public init(
        store: FizzBoxStore,
        isInteractive: Bool = true,
        fixedDate: Date? = nil,
        forceFlipSide: Bool? = nil,
        phaseOverride: Double? = nil,
        shadowPadding: CGFloat = 18,
        showHoverDockSlot: Bool? = nil,
        forceShowHoverDock: Bool = false,
        onFocusSession: ((AgentSession) -> Void)? = nil,
        onToggleUsageDashboard: (() -> Void)? = nil
    ) {
        self.store = store
        self.isInteractive = isInteractive
        self.fixedDate = fixedDate
        self.forceFlipSide = forceFlipSide
        self.phaseOverride = phaseOverride
        self.shadowPadding = shadowPadding
        self.showHoverDockSlot = showHoverDockSlot ?? (isInteractive || forceShowHoverDock)
        self.forceShowHoverDock = forceShowHoverDock
        self.onFocusSession = onFocusSession
        self.onToggleUsageDashboard = onToggleUsageDashboard
    }

    public static func dockBottomPadding(
        for preset: CubeSizePreset,
        shadowPadding: CGFloat = 18
    ) -> CGFloat {
        let s = max(0.84, GlancePalette.scale(for: preset.sideLength))
        return max(shadowPadding, (44 * s).rounded())
    }

    public static func panelSize(
        for preset: CubeSizePreset,
        shadowPadding: CGFloat = 18,
        includeDock: Bool = true
    ) -> CGSize {
        let bottomPad = includeDock ? dockBottomPadding(for: preset, shadowPadding: shadowPadding) : shadowPadding
        return CGSize(
            width: preset.sideLength + shadowPadding * 2,
            height: preset.sideLength + shadowPadding + bottomPad
        )
    }

    public static func totalSideLength(
        for preset: CubeSizePreset,
        shadowPadding: CGFloat = 18
    ) -> CGFloat {
        preset.sideLength + shadowPadding * 2
    }

    nonisolated public static func showsSessionSwitchControls(sessionCount: Int) -> Bool {
        sessionCount > 1
    }

    public var body: some View {
        let side = store.preferences.sizePreset.sideLength
        let bezelStyle = store.preferences.bezelStyle
        let bezel = bezelThickness(for: bezelStyle, side: side)
        let screenSide = max(80, side - bezel * 2)
        let outerCorner = (bezelStyle == .nativeGlass) ? side * 0.165 : side * 0.132
        let screenCorner = max(10, outerCorner - bezel * 0.85)
        let renderDate = fixedDate ?? Date()
        let scale = GlancePalette.scale(for: side)
        let hasDockSlot = showHoverDockSlot || forceShowHoverDock
        let bottomPad = hasDockSlot ? Self.dockBottomPadding(for: store.preferences.sizePreset, shadowPadding: shadowPadding) : shadowPadding
        let showDockNow = forceShowHoverDock || (isInteractive && isHoverHUDVisible)

        cubeStack(
            side: side,
            outerCorner: outerCorner,
            screenCorner: screenCorner,
            screenSide: screenSide,
            bezelStyle: bezelStyle,
            bottomPad: bottomPad,
            hasDockSlot: hasDockSlot,
            showDockNow: showDockNow,
            renderDate: renderDate,
            scale: scale
        )
        .background(Color.clear)
        .environment(\.appFontStyle, store.preferences.fontStyle)
    }

    @ViewBuilder
    private func cubeStack(
        side: CGFloat,
        outerCorner: CGFloat,
        screenCorner: CGFloat,
        screenSide: CGFloat,
        bezelStyle: BezelStyle,
        bottomPad: CGFloat,
        hasDockSlot: Bool,
        showDockNow: Bool,
        renderDate: Date,
        scale: CGFloat
    ) -> some View {
        VStack(spacing: 0) {
            ZStack {
                hardwareChassis(side: side, outerCorner: outerCorner, bezelStyle: bezelStyle)

                if bezelStyle != .framelessGlass && bezelStyle != .nativeGlass {
                    RoundedRectangle(cornerRadius: screenCorner + 2.5, style: .continuous)
                        .fill(GlancePalette.pureBlack)
                        .frame(width: screenSide + 4, height: screenSide + 4)
                        .overlay(
                            RoundedRectangle(cornerRadius: screenCorner + 2.5, style: .continuous)
                                .stroke(
                                    LinearGradient(
                                        colors: bezelStyle == .ceramicWhite
                                            ? [Color.black.opacity(0.32), Color.black.opacity(0.14), Color.white.opacity(0.45)]
                                            : [Color.black.opacity(0.92), Color.black.opacity(0.65), Color.white.opacity(0.08)],
                                        startPoint: .topLeading,
                                        endPoint: .bottomTrailing
                                    ),
                                    lineWidth: 1.6
                                )
                        )
                }

                activeScreen(now: renderDate, screenSide: screenSide)
                    .frame(width: screenSide, height: screenSide)
                    .overlay {
                        if store.preferences.showPixelGridOverlay && bezelStyle != .nativeGlass {
                            OLEDMicroGridOverlay()
                                .drawingGroup()
                                .allowsHitTesting(false)
                        }
                    }
                    .overlay {
                        if bezelStyle != .nativeGlass {
                            RoundedRectangle(cornerRadius: screenCorner, style: .continuous)
                                .stroke(
                                    LinearGradient(
                                        colors: [Color.white.opacity(0.11), .clear, .clear],
                                        startPoint: .topLeading,
                                        endPoint: .bottomTrailing
                                    ),
                                    lineWidth: 0.75
                                )
                                .allowsHitTesting(false)
                        }
                    }
                    .clipShape(RoundedRectangle(cornerRadius: screenCorner, style: .continuous))
                    .contentShape(RoundedRectangle(cornerRadius: screenCorner, style: .continuous))
                    .onTapGesture {
                        guard isInteractive else { return }
                        if store.preferences.cubeUsageOverlay != .none {
                            onToggleUsageDashboard?()
                            return
                        }
                        if let active = store.snapshot.activeSession {
                            if let onFocusSession {
                                onFocusSession(active)
                            } else {
                                store.focusSession(active)
                            }
                        }
                    }

                if store.preferences.bezelStyle == .framelessGlass {
                    RoundedRectangle(cornerRadius: screenCorner, style: .continuous)
                        .stroke(Color.white.opacity(0.16), lineWidth: 0.75)
                        .frame(width: screenSide, height: screenSide)
                        .allowsHitTesting(false)
                }
            }
            .frame(width: side, height: side)
            .padding(.top, shadowPadding)
            .padding(.horizontal, shadowPadding)
            .onHover { hovering in
                guard isInteractive else { return }
                isHoveringCube = hovering
                if !hovering {
                    gazeController.gaze = nil
                }
                updateHoverVisibility()
            }
            .onContinuousHover { phase in
                guard isInteractive, isOctopusGazeActive else { return }
                switch phase {
                case .active(let location):
                    let nx = max(-1.0, min(1.0, (location.x / side) * 2.0 - 1.0))
                    let ny = max(-1.0, min(1.0, (location.y / side) * 2.0 - 1.0))
                    gazeController.gaze = CGPoint(x: nx, y: ny)
                case .ended:
                    gazeController.gaze = nil
                }
            }

            if hasDockSlot {
                ZStack(alignment: .top) {
                    if showDockNow {
                        VStack(spacing: 0) {
                            Spacer(minLength: max(4, 7 * scale))
                            hoverHUD(scale: scale)
                            Spacer(minLength: 2)
                        }
                        .frame(width: side + shadowPadding, height: bottomPad)
                        .contentShape(Rectangle())
                        .onHover { hovering in
                            guard isInteractive else { return }
                            isHoveringDock = hovering
                            updateHoverVisibility()
                        }
                        .transition(.opacity.combined(with: .move(edge: .top)))
                    }
                }
                .frame(width: side + shadowPadding * 2, height: bottomPad)
                .allowsHitTesting(showDockNow && isInteractive)
                .animation(
                    reduceMotion
                        ? nil
                        : (bezelStyle == .nativeGlass
                            ? .spring(response: 0.28, dampingFraction: 0.82)
                            : .easeOut(duration: 0.16)),
                    value: showDockNow
                )
            } else {
                Spacer()
                    .frame(height: shadowPadding)
            }
        }
    }

    private var isOctopusGazeActive: Bool {
        store.preferences.heroIndicatorStyle == .octopus
            && store.preferences.workTheme == .glanceCard
            && !store.snapshot.isIdle
            && store.preferences.pinnedIdleTheme == nil
            && store.isCubeVisible
            && store.isDisplayAwake
    }

    private var activeStatusAccent: Color? {
        guard !store.snapshot.isIdle, store.preferences.pinnedIdleTheme == nil else { return nil }
        return store.snapshot.activeSession?.status.accentColor
    }

    private func updateHoverVisibility() {
        if isHoveringCube || isHoveringDock {
            hoverHideTask?.cancel()
            hoverHideTask = nil
            if !isHoverHUDVisible {
                isHoverHUDVisible = true
            }
        } else {
            hoverHideTask?.cancel()
            hoverHideTask = Task { @MainActor in
                try? await Task.sleep(for: .milliseconds(160))
                guard !Task.isCancelled else { return }
                if !isHoveringCube && !isHoveringDock {
                    isHoverHUDVisible = false
                }
            }
        }
    }

    private func cycleOctopusPoke() {
        store.triggerOctopusAction(.easterEgg)
    }

    private func cycleCloudPoke() {
        let actions: [OctopusPokeAction] = [.bounce, .blink, .nod, .spin]
        store.triggerOctopusAction(actions[cloudPokeIndex % actions.count])
        cloudPokeIndex += 1
    }

    private func cycleHeroPoke() {
        if store.preferences.heroIndicatorStyle == .cloud {
            cycleCloudPoke()
        } else {
            cycleOctopusPoke()
        }
    }

    private func bezelThickness(for style: BezelStyle, side: CGFloat) -> CGFloat {
        switch style {
        case .obsidianBlack, .ceramicWhite:
            return (side * 0.052).rounded()
        case .framelessGlass:
            return 1.5
        case .nativeGlass:
            return 2.5
        }
    }

    @ViewBuilder
    private func hardwareChassis(side: CGFloat, outerCorner: CGFloat, bezelStyle: BezelStyle) -> some View {
        let shape = RoundedRectangle(cornerRadius: outerCorner, style: .continuous)

        switch bezelStyle {
        case .obsidianBlack:
            shape
                .fill(
                    LinearGradient(
                        colors: [GlancePalette.obsidianTop, GlancePalette.obsidianBottom],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
                .overlay(
                    shape.stroke(
                        LinearGradient(
                            colors: [Color.white.opacity(0.16), Color.white.opacity(0.03), .clear],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        ),
                        lineWidth: 1.0
                    )
                )
                .overlay(
                    shape.stroke(Color.black.opacity(0.65), lineWidth: 0.75)
                )
                .shadow(color: Color.black.opacity(0.42), radius: 12, x: 0, y: 7)
                .shadow(color: Color.black.opacity(0.24), radius: 3, x: 0, y: 2)

        case .ceramicWhite:
            shape
                .fill(
                    LinearGradient(
                        colors: [GlancePalette.ceramicTop, GlancePalette.ceramicBottom],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
                .overlay(
                    shape.stroke(
                        LinearGradient(
                            colors: [Color.white.opacity(0.85), Color.black.opacity(0.08)],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        ),
                        lineWidth: 1.1
                    )
                )
                .shadow(color: Color.black.opacity(0.28), radius: 12, x: 0, y: 7)
                .shadow(color: Color.black.opacity(0.14), radius: 3, x: 0, y: 2)

        case .framelessGlass:
            shape
                .fill(GlancePalette.oledBlack)
                .shadow(color: Color.black.opacity(0.45), radius: 12, x: 0, y: 7)
                .shadow(color: Color.black.opacity(0.22), radius: 3, x: 0, y: 2)

        case .nativeGlass:
            NativeGlassSurface(
                cornerRadius: outerCorner,
                statusAccent: activeStatusAccent,
                isLiveInteractive: isInteractive && fixedDate == nil,
                tintOpacity: 0.20,
                style: .clear,
                isHovered: isHoveringCube
            )
        }
    }

    @ViewBuilder
    private func activeScreen(now: Date, screenSide: CGFloat) -> some View {
        let isLive = isInteractive && fixedDate == nil && store.isCubeVisible && store.isDisplayAwake
        let isGlass = store.preferences.bezelStyle == .nativeGlass
        let usage = store.snapshot.usage ?? (store.isDemoMode ? UsageDashboardSnapshot.demo(now: now) : nil)

        if store.preferences.cubeUsageOverlay == .quotaRings {
            QuotaRingsCubeView(
                usage: usage,
                now: now,
                isGlassBackdrop: isGlass,
                language: store.preferences.language
            )
        } else if store.preferences.cubeUsageOverlay == .tokenActivity {
            TokenActivityCubeView(
                usage: usage,
                now: now,
                isGlassBackdrop: isGlass,
                language: store.preferences.language
            )
        } else if store.snapshot.isIdle || store.preferences.pinnedIdleTheme != nil {
            let idleChoice = store.snapshot.isIdle
                ? store.preferences.idleTheme
                : (store.preferences.pinnedIdleTheme ?? store.preferences.idleTheme)
            switch idleChoice {
            case .clock:
                ClockStandbyView(stats: store.snapshot.stats, now: now, isLiveAnimated: isLive, isGlassBackdrop: isGlass)
            case .aquarium:
                AquariumStandbyView(stats: store.snapshot.stats, now: now, isLiveAnimated: isLive, isGlassBackdrop: isGlass)
            case .garden:
                GardenStandbyView(stats: store.snapshot.stats, now: now, isLiveAnimated: isLive, isGlassBackdrop: isGlass)
            case .lavaLamp:
                LavaLampStandbyView(stats: store.snapshot.stats, now: now, isLiveAnimated: isLive, isGlassBackdrop: isGlass)
            case .matrixRain:
                MatrixRainStandbyView(stats: store.snapshot.stats, now: now, isLiveAnimated: isLive, isGlassBackdrop: isGlass)
            case .sky:
                SkyStandbyView(stats: store.snapshot.stats, now: now, isLiveAnimated: isLive, isGlassBackdrop: isGlass)
            }
        } else if let session = store.snapshot.activeSession {
            switch store.preferences.workTheme {
            case .glanceCard:
                GlanceCardView(
                    session: session,
                    allSessions: store.snapshot.sessions,
                    preferences: store.preferences,
                    now: now,
                    isLiveAnimated: isLive,
                    forceFlipSide: forceFlipSide,
                    phaseOverride: phaseOverride,
                    gazeSource: isInteractive ? gazeController : nil,
                    octopusActionTrigger: isInteractive ? store.octopusActionTrigger : nil,
                    onPokeOctopus: isInteractive ? { cycleHeroPoke() } : nil
                )
            case .agentWeather:
                AgentWeatherView(
                    session: session,
                    allSessions: store.snapshot.sessions,
                    preferences: store.preferences,
                    now: now,
                    isLiveAnimated: isLive
                )
            case .fireflies:
                FirefliesView(
                    session: session,
                    allSessions: store.snapshot.sessions,
                    preferences: store.preferences,
                    now: now,
                    isLiveAnimated: isLive
                )
            case .sokoban:
                SokobanView(
                    session: session,
                    allSessions: store.snapshot.sessions,
                    preferences: store.preferences,
                    now: now,
                    isLiveAnimated: isLive
                )
            }
        }
    }

    @ViewBuilder
    private func hoverHUD(scale s: CGFloat) -> some View {
        let strings = AppStrings(store.preferences.language)
        let hasUsageActions = onToggleUsageDashboard != nil || forceShowHoverDock
        let showSessionNudge = Self.showsSessionSwitchControls(sessionCount: store.snapshot.sessions.count)
        let iconSize = showSessionNudge ? max(9.0, 10.2 * s) : max(9.5, 11.0 * s)
        let btnSide = showSessionNudge ? max(17, 19.0 * s) : max(18, 20.5 * s)
        let spacing = showSessionNudge ? max(1.5, 2.0 * s) : 3 * s
        let horizontalPadding = showSessionNudge ? max(5, 5.5 * s) : 6 * s
        let isGlass = store.preferences.bezelStyle == .nativeGlass
        let isOctopusOnCard = store.preferences.heroIndicatorStyle == .octopus
            && store.preferences.workTheme == .glanceCard
            && store.preferences.pinnedIdleTheme == nil

        HStack(spacing: spacing) {
            if showSessionNudge {
                hudButton(symbol: "chevron.left", side: btnSide, iconSize: iconSize, helpText: strings.previousSessionHelp) {
                    store.selectPreviousSession()
                }
                hudButton(symbol: "chevron.right", side: btnSide, iconSize: iconSize, helpText: strings.nextSessionHelp) {
                    store.selectNextSession()
                }
                Capsule()
                    .fill(Color.white.opacity(0.22))
                    .frame(width: 0.6, height: 10)
            }

            hudButton(
                symbol: "sparkles.rectangle.stack",
                side: btnSide,
                iconSize: iconSize,
                helpText: strings.cycleDisplayHelp
            ) {
                store.cycleDisplayScreen()
            }

            hudButton(
                symbol: "chart.bar.fill",
                side: btnSide,
                iconSize: iconSize,
                isHighlighted: store.preferences.cubeUsageOverlay != .none,
                helpText: strings.toggleUsageViewHelp
            ) {
                store.cycleCubeUsageOverlay()
            }

            if hasUsageActions {
                hudButton(
                    symbol: "square.grid.2x2",
                    side: btnSide,
                    iconSize: iconSize,
                    helpText: strings.openUsageDashboardHelp
                ) {
                    onToggleUsageDashboard?()
                }
            }

            if !store.snapshot.isIdle {
                let indicatorSymbol = switch store.preferences.heroIndicatorStyle {
                case .octopus: "face.smiling"
                case .asterisk: "asterisk"
                case .cloud: "cloud"
                }
                hudButton(
                    symbol: indicatorSymbol,
                    side: btnSide,
                    iconSize: iconSize,
                    isHighlighted: isOctopusOnCard,
                    helpText: strings.cycleIndicatorHelp
                ) {
                    store.toggleHeroIndicatorStyle()
                }
            }

            if let active = store.snapshot.activeSession {
                hudButton(symbol: "arrow.up.right", side: btnSide, iconSize: iconSize, helpText: strings.focusAppHelp) {
                    if let onFocusSession {
                        onFocusSession(active)
                    } else {
                        store.focusSession(active)
                    }
                }
            }
        }
        .padding(.horizontal, horizontalPadding)
        .padding(.vertical, 3 * s)
        .background {
            if isGlass {
                NativeGlassCapsuleBackground(
                    statusAccent: activeStatusAccent,
                    isLiveInteractive: isInteractive && fixedDate == nil
                )
            } else {
                Capsule()
                    .fill(Color(hex: 0x131419).opacity(0.92))
                    .overlay(
                        Capsule()
                            .stroke(Color.white.opacity(0.18), lineWidth: 0.75)
                    )
                    .shadow(color: .black.opacity(0.45), radius: 6, x: 0, y: 2)
            }
        }
    }

    @ViewBuilder
    private func hudButton(
        symbol: String,
        side: CGFloat,
        iconSize: CGFloat,
        isHighlighted: Bool = false,
        helpText: String,
        action: @escaping () -> Void
    ) -> some View {
        let isGlass = store.preferences.bezelStyle == .nativeGlass
        let button = Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: iconSize, weight: .semibold))
                .foregroundStyle(isHighlighted ? GlancePalette.allSetLime : GlancePalette.creamInk.opacity(0.92))
                .shadow(color: .black.opacity(isGlass ? 0.40 : 0), radius: 1.2, x: 0, y: 0.5)
                .frame(width: side, height: side)
                .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .help(helpText)

        if isGlass {
            button.nativeGlassInteractiveCircle(
                accent: isHighlighted ? GlancePalette.allSetLime : activeStatusAccent,
                isHighlighted: isHighlighted,
                isLiveInteractive: isInteractive && fixedDate == nil
            )
        } else {
            button
        }
    }
}

private struct OLEDMicroGridOverlay: View {
    var body: some View {
        Canvas { context, size in
            let step: CGFloat = 3.0
            var grid = Path()
            var x: CGFloat = 0
            while x < size.width {
                grid.move(to: CGPoint(x: x, y: 0))
                grid.addLine(to: CGPoint(x: x, y: size.height))
                x += step
            }
            var y: CGFloat = 0
            while y < size.height {
                grid.move(to: CGPoint(x: 0, y: y))
                grid.addLine(to: CGPoint(x: size.width, y: y))
                y += step
            }
            context.stroke(grid, with: .color(Color.black.opacity(0.5)), lineWidth: 0.5)
        }
        .opacity(0.04)
    }
}
