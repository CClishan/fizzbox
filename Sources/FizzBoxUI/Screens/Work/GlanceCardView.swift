import FizzBoxCore
import SwiftUI

public struct GlanceCardView: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    public let session: AgentSession
    public let allSessions: [AgentSession]
    public let preferences: FizzBoxPreferences
    public let now: Date
    public var isLiveAnimated: Bool
    public var forceFlipSide: Bool?
    public var phaseOverride: Double?
    public var gaze: CGPoint?
    public var gazeSource: HoverGazeController?
    public var octopusActionTrigger: OctopusActionTrigger?
    public var onPokeOctopus: (() -> Void)?

    public init(
        session: AgentSession,
        allSessions: [AgentSession],
        preferences: FizzBoxPreferences,
        now: Date,
        isLiveAnimated: Bool = true,
        forceFlipSide: Bool? = nil,
        phaseOverride: Double? = nil,
        gaze: CGPoint? = nil,
        gazeSource: HoverGazeController? = nil,
        octopusActionTrigger: OctopusActionTrigger? = nil,
        onPokeOctopus: (() -> Void)? = nil
    ) {
        self.session = session
        self.allSessions = allSessions
        self.preferences = preferences
        self.now = now
        self.isLiveAnimated = isLiveAnimated
        self.forceFlipSide = forceFlipSide
        self.phaseOverride = phaseOverride
        self.gaze = gaze
        self.gazeSource = gazeSource
        self.octopusActionTrigger = octopusActionTrigger
        self.onPokeOctopus = onPokeOctopus
    }

    private var hasPromptSummary: Bool {
        guard let summary = session.promptSummary else { return false }
        return !summary.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    private var canAutoFlip: Bool {
        session.status == .yourTurn && preferences.alertCardStyle == .darkFlip && hasPromptSummary
    }

    private var isFullOrange: Bool {
        session.status == .yourTurn && preferences.alertCardStyle == .fullOrange
    }

    public var body: some View {
        GeometryReader { proxy in
            let side = min(proxy.size.width, proxy.size.height)
            let s = GlancePalette.scale(for: side)

            if isFullOrange {
                fullOrangeBody(side: side, scale: s)
            } else if canAutoFlip {
                if let forceFlipSide {
                    darkCardBody(side: side, scale: s, showBackAllow: forceFlipSide, cursorPhase: 0.4)
                } else if isLiveAnimated {
                    TimelineView(.periodic(from: now, by: 3.5)) { context in
                        let t = context.date.timeIntervalSinceReferenceDate
                        let showBack = Int(floor(t / 3.5)) % 2 == 1
                        darkCardBody(side: side, scale: s, showBackAllow: showBack, cursorPhase: t)
                            .animation(reduceMotion ? nil : .easeInOut(duration: 0.35), value: showBack)
                    }
                } else {
                    let t = now.timeIntervalSinceReferenceDate
                    let showBack = Int(floor(t / 3.5)) % 2 == 1
                    darkCardBody(side: side, scale: s, showBackAllow: showBack, cursorPhase: t)
                }
            } else {
                darkCardBody(side: side, scale: s, showBackAllow: false, cursorPhase: now.timeIntervalSinceReferenceDate)
            }
        }
    }

    @ViewBuilder
    private func fullOrangeBody(side: CGFloat, scale s: CGFloat) -> some View {
        let pad = 14 * s
        let contentWidth = max(40, side - pad * 2)
        let isGlass = preferences.bezelStyle == .nativeGlass
        let tagText = (session.projectName.flatMap { $0.isEmpty ? nil : $0 } ?? session.agent.shortTag)
            .uppercased()

        ZStack {
            LinearGradient(
                colors: [
                    Color(hex: 0xF57230).opacity(isGlass ? 0.68 : 1.0),
                    GlancePalette.fullOrangeBackground.opacity(isGlass ? 0.73 : 1.0),
                    Color(hex: 0xE6601F).opacity(isGlass ? 0.78 : 1.0)
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )

            if isGlass {
                LinearGradient(
                    colors: [
                        Color.white.opacity(0.14),
                        Color(hex: 0xFFD9B8).opacity(0.06),
                        .clear
                    ],
                    startPoint: .top,
                    endPoint: .bottom
                )
                .frame(height: 52)
                .frame(maxHeight: .infinity, alignment: .top)
                .allowsHitTesting(false)

                RadialGradient(
                    colors: [
                        Color(hex: 0xFFE7CC).opacity(0.18),
                        .clear
                    ],
                    center: UnitPoint(x: 0.5, y: 0.18),
                    startRadius: 1,
                    endRadius: max(80, side * 0.72)
                )
                    .allowsHitTesting(false)
            }

            VStack(alignment: .leading, spacing: 0) {
                HStack(spacing: 6 * s) {
                    AgentIconView(
                        agent: session.agent,
                        orchestratedByT3: session.orchestratedByT3,
                        size: 14 * s,
                        monochromeInk: GlancePalette.fullOrangeInk,
                        isGlassBackdrop: isGlass
                    )

                    Text(tagText)
                        .font(GlancePalette.uiFont(size: 10.5 * s, weight: .bold, style: preferences.fontStyle))
                        .tracking(0.5 * s)
                        .foregroundStyle(GlancePalette.fullOrangeInk.opacity(0.9))
                        .lineLimit(1)

                    Spacer(minLength: 4 * s)

                    if isLiveAnimated {
                        TimelineView(.everyMinute) { context in
                            Text(GlancePalette.formattedClock(context.date))
                                .font(GlancePalette.monoFont(size: 10.5 * s, weight: .bold, style: preferences.fontStyle))
                                .monospacedDigit()
                                .foregroundStyle(GlancePalette.fullOrangeInk.opacity(0.84))
                        }
                    } else {
                        Text(GlancePalette.formattedClock(now))
                            .font(GlancePalette.monoFont(size: 10.5 * s, weight: .bold, style: preferences.fontStyle))
                            .monospacedDigit()
                            .foregroundStyle(GlancePalette.fullOrangeInk.opacity(0.84))
                    }
                }

                Spacer(minLength: 2 * s)

                VStack(alignment: .leading, spacing: -10 * s) {
                    Text(session.status.headlineTop)
                        .font(GlancePalette.heroFont(size: 45 * s, style: preferences.fontStyle))
                        .tracking(-1.8 * s)
                        .foregroundStyle(GlancePalette.fullOrangeInk)
                        .lineLimit(1)
                    Text(session.status.headlineBottom)
                        .font(GlancePalette.heroFont(size: 45 * s, style: preferences.fontStyle))
                        .tracking(-1.8 * s)
                        .foregroundStyle(GlancePalette.fullOrangeInk)
                        .lineLimit(1)
                }

                Spacer(minLength: 2 * s)

                HStack(alignment: .bottom, spacing: 4 * s) {
                    Text(session.title)
                        .font(GlancePalette.uiFont(size: 13 * s, weight: .semibold, style: preferences.fontStyle))
                        .foregroundStyle(GlancePalette.fullOrangeInk.opacity(0.95))
                        .lineLimit(2)
                        .multilineTextAlignment(.leading)

                    BlinkingCaret(
                        color: GlancePalette.fullOrangeInk,
                        width: max(2, 2.3 * s),
                        height: 13.5 * s,
                        isLiveAnimated: isLiveAnimated && !reduceMotion
                    )
                    .padding(.bottom, 1.5 * s)
                }
            }
            .frame(width: contentWidth, alignment: .leading)
            .padding(pad)
        }
        .frame(width: side, height: side)
    }

    @ViewBuilder
    private func darkCardBody(side: CGFloat, scale s: CGFloat, showBackAllow: Bool, cursorPhase: Double) -> some View {
        let pad = 14 * s
        let contentWidth = max(40, side - pad * 2)
        let isGlass = preferences.bezelStyle == .nativeGlass

        ZStack {
            if isGlass {
                Color.clear
            } else {
                GlancePalette.oledBlack
            }

            RadialGradient(
                colors: [
                    session.status.accentColor.opacity(showBackAllow ? 0.16 : (isGlass ? 0.22 : 0.11)),
                    session.status.glowColor.opacity(isGlass ? 0.09 : 0.04),
                    .clear
                ],
                center: UnitPoint(x: 0.78, y: 0.45),
                startRadius: 2 * s,
                endRadius: 96 * s
            )

            if isGlass {
                LinearGradient(
                    stops: [
                        .init(color: Color(hex: 0x060810).opacity(0.10), location: 0.0),
                        .init(color: Color(hex: 0x060810).opacity(0.16), location: 0.52),
                        .init(color: Color(hex: 0x060810).opacity(0.20), location: 1.0)
                    ],
                    startPoint: .top,
                    endPoint: .bottom
                )
                .allowsHitTesting(false)
            }

            VStack(alignment: .leading, spacing: 0) {
                topBar(scale: s)

                Spacer(minLength: 2 * s)

                if showBackAllow {
                    allowBackContent(scale: s, contentWidth: contentWidth)
                        .transition(.opacity.combined(with: .scale(scale: 0.97)))
                } else {
                    heroFrontContent(scale: s)
                        .transition(.opacity.combined(with: .scale(scale: 0.97)))
                }

                Spacer(minLength: 2 * s)

                if !showBackAllow {
                    footerContent(scale: s, contentWidth: contentWidth)
                }
            }
            .shadow(color: .black.opacity(isGlass ? 0.28 : 0.0), radius: 1.5, x: 0, y: 1)
            .frame(width: contentWidth, alignment: .leading)
            .padding(pad)
        }
        .frame(width: side, height: side)
    }

    @ViewBuilder
    private func topBar(scale s: CGFloat) -> some View {
        let isGlass = preferences.bezelStyle == .nativeGlass
        HStack(spacing: 6 * s) {
            AgentIconView(
                agent: session.agent,
                orchestratedByT3: session.orchestratedByT3,
                size: 14.5 * s,
                isGlassBackdrop: isGlass
            )

            statusPhraseView(scale: s)
                .lineLimit(1)
                .minimumScaleFactor(0.8)

            Spacer(minLength: 4 * s)

            if allSessions.count > 1 {
                pagerDots(scale: s)
            }
        }
    }

    @ViewBuilder
    private func statusPhraseView(scale s: CGFloat) -> some View {
        switch (session.status, session.activeSubagentSummary) {
        case (.teamWork, let summary?):
            Text(summary)
                .font(GlancePalette.uiFont(size: 11 * s, weight: .semibold, style: preferences.fontStyle))
                .foregroundStyle(GlancePalette.creamInk.opacity(0.92))
                .monospacedDigit()
        case (.allSet, _), (.checkIn, _):
            durationPhrase(scale: s, isTook: true)
        default:
            durationPhrase(scale: s, isTook: false)
        }
    }

    @ViewBuilder
    private func durationPhrase(scale s: CGFloat, isTook: Bool) -> some View {
        if isLiveAnimated {
            TimelineView(.everyMinute) { context in
                durationPhraseText(date: context.date, scale: s, isTook: isTook)
            }
        } else {
            durationPhraseText(date: now, scale: s, isTook: isTook)
        }
    }

    @ViewBuilder
    private func durationPhraseText(date: Date, scale s: CGFloat, isTook: Bool) -> some View {
        let dur = session.formattedDuration(at: date)
        HStack(spacing: 3 * s) {
            if isTook {
                Text("took")
                    .foregroundStyle(GlancePalette.slateTimePhrase)
                Text(dur)
                    .foregroundStyle(GlancePalette.creamInk.opacity(0.9))
            } else {
                Text(dur)
                    .foregroundStyle(GlancePalette.creamInk.opacity(0.92))
                Text("so far")
                    .foregroundStyle(GlancePalette.slateTimePhrase)
            }
        }
        .font(GlancePalette.uiFont(size: 11 * s, weight: .semibold, style: preferences.fontStyle))
        .monospacedDigit()
    }

    public static func visiblePagerSlice(
        sessions: [AgentSession],
        activeID: String?,
        maxVisible: Int = 5
    ) -> [AgentSession] {
        guard !sessions.isEmpty else { return [] }
        let limit = max(1, min(maxVisible, sessions.count))
        if sessions.count <= limit { return sessions }
        let activeIndex = sessions.firstIndex { $0.id == activeID } ?? 0
        let start = max(0, min(activeIndex - limit / 2, sessions.count - limit))
        return Array(sessions[start..<(start + limit)])
    }

    @ViewBuilder
    private func pagerDots(scale s: CGFloat) -> some View {
        let visibleSessions = Self.visiblePagerSlice(sessions: allSessions, activeID: session.id)
        let isGlass = preferences.bezelStyle == .nativeGlass
        HStack(spacing: 4 * s) {
            ForEach(visibleSessions) { item in
                let isCurrent = item.id == session.id
                let isOtherUrgent = !isCurrent && item.status.isUrgent
                Circle()
                    .fill(
                        isCurrent
                            ? GlancePalette.creamInk
                            : (isOtherUrgent ? GlancePalette.yourTurnCoral : Color.white.opacity(0.24))
                    )
                    .frame(width: (isCurrent ? 5.2 : 4.2) * s, height: (isCurrent ? 5.2 : 4.2) * s)
                    .shadow(
                        color: isOtherUrgent ? GlancePalette.yourTurnCoral.opacity(0.85) : .clear,
                        radius: isOtherUrgent ? 3 * s : 0
                    )
            }
        }
        .padding(.horizontal, isGlass ? 4.5 * s : 0)
        .padding(.vertical, isGlass ? 3 * s : 0)
        .background {
            if isGlass {
                Capsule()
                    .fill(Color.white.opacity(0.08))
                    .overlay(
                        Capsule()
                            .stroke(Color.white.opacity(0.14), lineWidth: 0.5)
                    )
            }
        }
    }

    @ViewBuilder
    private func heroFrontContent(scale s: CGFloat) -> some View {
        let isLongBottom = session.status == .overToYou || session.status == .stillThere || session.status == .teamWork
        let heroSize = (isLongBottom ? 34.0 : 41.5) * s
        let verticalSpacing = (isLongBottom ? -7.0 : -9.0) * s
        let asteriskSize = (isLongBottom ? 30.0 : 35.0) * s

        HStack(alignment: .center, spacing: 6 * s) {
            VStack(alignment: .leading, spacing: verticalSpacing) {
                Text(session.status.headlineTop)
                    .font(GlancePalette.heroFont(size: heroSize, style: preferences.fontStyle))
                    .tracking(-1.4 * s)
                    .foregroundStyle(GlancePalette.creamInk)
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)

                Text(session.status.headlineBottom)
                    .font(GlancePalette.heroFont(size: heroSize, style: preferences.fontStyle))
                    .tracking(-1.4 * s)
                    .foregroundStyle(session.status.accentColor)
                    .lineLimit(1)
                    .minimumScaleFactor(0.72)
            }

            Spacer(minLength: 2 * s)

            switch preferences.heroIndicatorStyle {
            case .octopus:
                octopusCompanion(scale: s, compact: isLongBottom)
                    .padding(.trailing, 1 * s)
            case .asterisk:
                AsteriskSpinner(
                    status: session.status,
                    size: asteriskSize,
                    phaseOverride: phaseOverride,
                    isLiveAnimated: isLiveAnimated
                )
                .padding(.trailing, 2 * s)
            case .cloud:
                cloudCompanion(scale: s, compact: isLongBottom)
            }
        }
    }

    private func octopusCompanion(scale: CGFloat, compact: Bool) -> some View {
        let count = max(0, session.activeSubagentCount ?? 0)
        let visibleCount = min(count, 4)
        return VStack(spacing: 0) {
            OctopusMascotView(
                status: session.status,
                palette: preferences.octopusPalette,
                size: (compact ? 44.0 : 52.0) * scale,
                gaze: count > 0 ? CGPoint(x: 0, y: 1) : gaze,
                gazeSource: gazeSource,
                actionTrigger: octopusActionTrigger,
                phaseOverride: phaseOverride,
                isLiveAnimated: isLiveAnimated && !reduceMotion,
                onPoke: onPokeOctopus
            )

            HStack(spacing: 2 * scale) {
                ForEach(0..<visibleCount, id: \.self) { index in
                    OctopusMascotView(
                        status: .onIt,
                        palette: .violet,
                        size: 14 * scale,
                        phaseOverride: 0.18 * Double(index),
                        isLiveAnimated: false
                    )
                    .transition(.scale(scale: 0.15, anchor: .top).combined(with: .opacity))
                }
                if count > visibleCount {
                    Text("+\(count - visibleCount)")
                        .font(GlancePalette.monoFont(size: 8 * scale, style: preferences.fontStyle))
                        .foregroundStyle(session.status.accentColor)
                }
            }
            .accessibilityHidden(true)
        }
        .animation(isLiveAnimated && !reduceMotion ? .spring(response: 0.4, dampingFraction: 0.7) : nil, value: count)
    }

    private func cloudCompanion(scale: CGFloat, compact: Bool) -> some View {
        let count = max(0, session.activeSubagentCount ?? 0)
        let visibleCount = min(count, 4)
        return VStack(spacing: 0) {
            CloudIndicator(
                status: session.status,
                size: (compact ? 62.0 : 74.0) * scale,
                palette: preferences.cloudPalette,
                phaseOverride: phaseOverride,
                isLiveAnimated: isLiveAnimated && !reduceMotion,
                actionTrigger: octopusActionTrigger,
                onPoke: onPokeOctopus
            )

            if visibleCount > 0 {
                HStack(spacing: 2 * scale) {
                    ForEach(0..<visibleCount, id: \.self) { index in
                        CloudIndicator(
                            status: .onIt,
                            size: 15 * scale,
                            palette: preferences.cloudPalette,
                            phaseOverride: 0.18 * Double(index),
                            isLiveAnimated: false
                        )
                    }
                    if count > visibleCount {
                        Text("+\(count - visibleCount)")
                            .font(GlancePalette.monoFont(size: 8 * scale, style: preferences.fontStyle))
                            .foregroundStyle(GlancePalette.creamInk.opacity(0.8))
                    }
                }
                .offset(y: -5 * scale)
            }
        }
        .padding(.trailing, 1 * scale)
        .animation(isLiveAnimated && !reduceMotion ? .spring(response: 0.4, dampingFraction: 0.7) : nil, value: count)
    }

    @ViewBuilder
    private func allowBackContent(scale s: CGFloat, contentWidth: CGFloat) -> some View {
        let isGlass = preferences.bezelStyle == .nativeGlass
        VStack(alignment: .leading, spacing: 8 * s) {
            HStack(alignment: .center, spacing: 6 * s) {
                Text("allow.")
                    .font(GlancePalette.heroFont(size: 26 * s, style: preferences.fontStyle))
                    .tracking(-0.9 * s)
                    .foregroundStyle(GlancePalette.yourTurnCoral)
                    .lineLimit(1)

                Spacer(minLength: 4 * s)

                switch preferences.heroIndicatorStyle {
                case .octopus:
                    OctopusMascotView(
                        status: .yourTurn,
                        palette: preferences.octopusPalette,
                        size: 26 * s,
                        isAllowSide: true,
                        gaze: gaze,
                        gazeSource: gazeSource,
                        actionTrigger: octopusActionTrigger,
                        phaseOverride: phaseOverride,
                        isLiveAnimated: isLiveAnimated && !reduceMotion,
                        onPoke: onPokeOctopus
                    )
                    .padding(.trailing, 2 * s)
                case .asterisk:
                    AsteriskSpinner(
                        status: .yourTurn,
                        size: 19 * s,
                        phaseOverride: phaseOverride,
                        isLiveAnimated: isLiveAnimated
                    )
                    .padding(.trailing, 4 * s)
                case .cloud:
                    CloudIndicator(
                        status: .yourTurn,
                        size: 36 * s,
                        palette: preferences.cloudPalette,
                        phaseOverride: phaseOverride,
                        isLiveAnimated: isLiveAnimated && !reduceMotion,
                        actionTrigger: octopusActionTrigger,
                        onPoke: onPokeOctopus
                    )
                    .padding(.trailing, 4 * s)
                }
            }
            .frame(width: contentWidth, alignment: .leading)

            if let summary = session.promptSummary?.trimmingCharacters(in: .whitespacesAndNewlines),
               !summary.isEmpty {
                let summaryText = Text(summary)
                    .font(GlancePalette.uiFont(size: 13 * s, weight: .semibold, style: preferences.fontStyle))
                    .foregroundStyle(GlancePalette.creamInk)
                    .lineSpacing(2.5 * s)
                    .lineLimit(3)
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)

                if isGlass {
                    summaryText
                        .frame(width: max(20, contentWidth - 14 * s), alignment: .leading)
                        .padding(.horizontal, 7 * s)
                        .padding(.vertical, 6 * s)
                        .background {
                            RoundedRectangle(cornerRadius: 10, style: .continuous)
                                .fill(Color(hex: 0x070A12).opacity(0.28))
                                .overlay(
                                    LinearGradient(
                                        colors: [Color.white.opacity(0.12), .clear],
                                        startPoint: .top,
                                        endPoint: .bottom
                                    )
                                    .frame(height: 12)
                                    .frame(maxHeight: .infinity, alignment: .top)
                                    .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                                )
                                .overlay(
                                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                                        .stroke(
                                            LinearGradient(
                                                colors: [
                                                    Color.white.opacity(0.26),
                                                    Color(hex: 0xBAE6FD).opacity(0.10),
                                                    Color.white.opacity(0.04)
                                                ],
                                                startPoint: .topLeading,
                                                endPoint: .bottomTrailing
                                            ),
                                            lineWidth: 0.75
                                        )
                                )
                        }
                        .frame(width: contentWidth, alignment: .leading)
                } else {
                    summaryText
                        .frame(width: contentWidth, alignment: .leading)
                }
            }

            Spacer(minLength: 4 * s)

            Text(session.title)
                .font(GlancePalette.uiFont(size: 11 * s, weight: .medium, style: preferences.fontStyle))
                .foregroundStyle(
                    isGlass
                        ? GlancePalette.creamInk.opacity(0.78)
                        : GlancePalette.mutedCreamInk.opacity(0.74)
                )
                .lineLimit(1)
                .truncationMode(.tail)
                .frame(width: contentWidth, alignment: .leading)
        }
        .frame(width: contentWidth, alignment: .leading)
        .padding(.top, 4 * s)
    }

    @ViewBuilder
    private func footerContent(scale s: CGFloat, contentWidth: CGFloat) -> some View {
        VStack(alignment: .leading, spacing: 2.5 * s) {
            if let projectName = session.projectName?.trimmingCharacters(in: .whitespacesAndNewlines),
               !projectName.isEmpty {
                Text(projectName)
                    .font(GlancePalette.monoFont(size: 9.5 * s, weight: .medium, style: preferences.fontStyle))
                    .foregroundStyle(
                        preferences.bezelStyle == .nativeGlass
                            ? GlancePalette.creamInk.opacity(0.72)
                            : GlancePalette.slateTimePhrase.opacity(0.9)
                    )
                    .lineLimit(1)
                    .truncationMode(.tail)
                    .frame(width: contentWidth, alignment: .leading)
            }

            Text(session.title)
                .font(GlancePalette.uiFont(size: 13 * s, weight: .semibold, style: preferences.fontStyle))
                .foregroundStyle(GlancePalette.creamInk.opacity(0.95))
                .lineSpacing(1.5 * s)
                .lineLimit(2)
                .multilineTextAlignment(.leading)
                .frame(width: contentWidth, alignment: .leading)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(width: contentWidth, alignment: .leading)
    }
}
private struct BlinkingCaret: View {
    let color: Color
    let width: CGFloat
    let height: CGFloat
    let isLiveAnimated: Bool

    var body: some View {
        if isLiveAnimated {
            TimelineView(.periodic(from: .now, by: 0.55)) { context in
                let visible = Int(floor(context.date.timeIntervalSinceReferenceDate * 1.8)) % 2 == 0
                RoundedRectangle(cornerRadius: width * 0.4)
                    .fill(color)
                    .frame(width: width, height: height)
                    .opacity(visible ? 0.92 : 0.15)
            }
        } else {
            RoundedRectangle(cornerRadius: width * 0.4)
                .fill(color.opacity(0.92))
                .frame(width: width, height: height)
        }
    }
}
