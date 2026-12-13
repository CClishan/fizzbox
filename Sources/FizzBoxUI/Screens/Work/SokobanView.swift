import FizzBoxCore
import SwiftUI

public struct SokobanView: View {
    public let session: AgentSession
    public let allSessions: [AgentSession]
    public let preferences: FizzBoxPreferences
    public let now: Date
    public var isLiveAnimated: Bool

    public init(
        session: AgentSession,
        allSessions: [AgentSession],
        preferences: FizzBoxPreferences,
        now: Date,
        isLiveAnimated: Bool = true
    ) {
        self.session = session
        self.allSessions = allSessions
        self.preferences = preferences
        self.now = now
        self.isLiveAnimated = isLiveAnimated
    }

    private var needsAttentionCount: Int {
        allSessions.filter { $0.status.isUrgent }.count
    }

    private var pushingCount: Int {
        max(1, allSessions.filter { $0.status.isActiveWork }.count)
    }

    public var body: some View {
        GeometryReader { proxy in
            let side = min(proxy.size.width, proxy.size.height)
            let s = GlancePalette.scale(for: side)

            ZStack {
                if preferences.bezelStyle == .nativeGlass {
                    Color.clear
                } else {
                    GlancePalette.oledBlack
                }

                if isLiveAnimated {
                    TimelineView(.animation(minimumInterval: 1.0 / 30.0)) { context in
                        sokobanBody(
                            scale: s,
                            phase: context.date.timeIntervalSinceReferenceDate,
                            date: context.date
                        )
                    }
                } else {
                    sokobanBody(scale: s, phase: now.timeIntervalSinceReferenceDate, date: now)
                }
            }
        }
    }

    @ViewBuilder
    private func sokobanBody(scale s: CGFloat, phase: Double, date: Date) -> some View {
        let pad = 14 * s
        let trackSessions = buildTrackSessions()
        let isGlass = preferences.bezelStyle == .nativeGlass

        VStack(alignment: .leading, spacing: 0) {
            HStack {
                Text(GlancePalette.formattedClock(date))
                    .font(GlancePalette.monoFont(size: 11.5 * s, weight: .semibold))
                    .monospacedDigit()
                    .foregroundStyle(GlancePalette.creamInk.opacity(0.9))
                    .padding(.horizontal, isGlass ? 6 * s : 0)
                    .padding(.vertical, isGlass ? 2 * s : 0)
                    .background {
                        if isGlass {
                            Capsule()
                                .fill(Color.white.opacity(0.10))
                                .overlay(
                                    Capsule()
                                        .stroke(
                                            LinearGradient(
                                                colors: [Color.white.opacity(0.30), .clear],
                                                startPoint: .top,
                                                endPoint: .bottom
                                            ),
                                            lineWidth: 0.5
                                        )
                                )
                        }
                    }
                    .shadow(
                        color: .black.opacity(isGlass ? 0.55 : 0),
                        radius: 2 * s,
                        x: 0,
                        y: 0.5 * s
                    )

                Spacer()

                Text("\(pushingCount) pushing")
                    .font(GlancePalette.uiFont(size: 11 * s, weight: .semibold))
                    .foregroundStyle(GlancePalette.onItLavender)
                    .padding(.horizontal, isGlass ? 6 * s : 0)
                    .padding(.vertical, isGlass ? 2 * s : 0)
                    .background {
                        if isGlass {
                            Capsule()
                                .fill(Color.white.opacity(0.10))
                                .overlay(
                                    Capsule()
                                        .stroke(
                                            LinearGradient(
                                                colors: [Color.white.opacity(0.30), .clear],
                                                startPoint: .top,
                                                endPoint: .bottom
                                            ),
                                            lineWidth: 0.5
                                        )
                                )
                        }
                    }
                    .shadow(
                        color: .black.opacity(isGlass ? 0.55 : 0),
                        radius: 2 * s,
                        x: 0,
                        y: 0.5 * s
                    )
            }

            Spacer(minLength: 6 * s)

            Canvas { context, size in
                drawTracks(in: &context, size: size, scale: s, phase: phase, tracks: trackSessions)
            }

            Spacer(minLength: 6 * s)

            if needsAttentionCount > 0 {
                Text("\(needsAttentionCount) asks you")
                    .font(GlancePalette.uiFont(size: 11.5 * s, weight: .bold))
                    .foregroundStyle(GlancePalette.yourTurnCoral)
                    .shadow(
                        color: .black.opacity(isGlass ? 0.55 : 0),
                        radius: 2 * s,
                        x: 0,
                        y: 0.5 * s
                    )
            } else {
                Text(session.title)
                    .font(GlancePalette.uiFont(size: 11 * s, weight: .medium))
                    .foregroundStyle(GlancePalette.mutedCreamInk.opacity(0.78))
                    .lineLimit(1)
                    .truncationMode(.tail)
                    .shadow(
                        color: .black.opacity(isGlass ? 0.50 : 0),
                        radius: 2 * s,
                        x: 0,
                        y: 0.5 * s
                    )
            }
        }
        .padding(pad)
    }

    private func buildTrackSessions() -> [AgentSession] {
        if allSessions.isEmpty {
            return [session]
        }
        return Array(allSessions.prefix(3))
    }

    private func drawTracks(
        in context: inout GraphicsContext,
        size: CGSize,
        scale s: CGFloat,
        phase: Double,
        tracks: [AgentSession]
    ) {
        let laneCount = 3
        let laneHeight = size.height / CGFloat(laneCount)
        let startX = 12 * s
        let targetX = size.width - 14 * s
        let trackSpan = max(40 * s, targetX - startX)
        let crateSize = 15 * s
        let agentSize = 13 * s

        var floorPath = Path()
        var targetRingPath = Path()
        var targetCorePath = Path()

        for lane in 0..<laneCount {
            let cy = laneHeight * (CGFloat(lane) + 0.5)
            let dotCount = 13
            for d in 0..<dotCount {
                let dx = startX + (trackSpan * CGFloat(d) / CGFloat(dotCount - 1))
                floorPath.addEllipse(in: CGRect(x: dx - 1.2 * s, y: cy - 1.2 * s, width: 2.4 * s, height: 2.4 * s))
            }
            targetRingPath.addEllipse(in: CGRect(x: targetX - 7 * s, y: cy - 7 * s, width: 14 * s, height: 14 * s))
            targetCorePath.addEllipse(in: CGRect(x: targetX - 3 * s, y: cy - 3 * s, width: 6 * s, height: 6 * s))
        }
        context.fill(floorPath, with: .color(Color.white.opacity(0.11)))
        context.stroke(targetRingPath, with: .color(GlancePalette.allSetLime.opacity(0.62)), lineWidth: 1.5 * s)
        context.fill(targetCorePath, with: .color(GlancePalette.allSetLime.opacity(0.85)))

        for lane in 0..<laneCount {
            let cy = laneHeight * (CGFloat(lane) + 0.5)
            guard lane < tracks.count else { continue }
            let trackSession = tracks[lane]

            let progress: CGFloat
            switch trackSession.status {
            case .allSet:
                progress = 1.0
            case .yourTurn, .overToYou, .checkIn:
                progress = 0.54 + 0.02 * CGFloat(sin(phase * 3.0 + Double(lane)))
            case .stillThere:
                progress = 0.36
            case .onIt, .teamWork:
                let cycle = (phase * 0.24 + Double(lane) * 0.31).truncatingRemainder(dividingBy: 1.0)
                progress = 0.14 + 0.72 * CGFloat(cycle)
            case .idle:
                progress = 0.2
            }

            let crateCenterX = startX + (targetX - startX - 6 * s) * progress
            let crateRect = CGRect(
                x: crateCenterX - crateSize * 0.5,
                y: cy - crateSize * 0.5,
                width: crateSize,
                height: crateSize
            )
            let crateColor = trackSession.status.accentColor

            context.fill(
                Path(roundedRect: crateRect.insetBy(dx: -5 * s, dy: -5 * s), cornerRadius: 5 * s),
                with: .color(crateColor.opacity(0.18))
            )
            context.fill(
                Path(roundedRect: crateRect, cornerRadius: 3 * s),
                with: .color(crateColor.opacity(0.26))
            )
            context.stroke(
                Path(roundedRect: crateRect, cornerRadius: 3 * s),
                with: .color(crateColor),
                lineWidth: 1.6 * s
            )
            var brace = Path()
            brace.move(to: CGPoint(x: crateRect.minX + 2.5 * s, y: crateRect.minY + 2.5 * s))
            brace.addLine(to: CGPoint(x: crateRect.maxX - 2.5 * s, y: crateRect.maxY - 2.5 * s))
            context.stroke(brace, with: .color(crateColor.opacity(0.7)), lineWidth: 1.2 * s)

            let agentX = max(startX - 4 * s, crateRect.minX - agentSize - 2 * s)
            let isBobbing = trackSession.status == .onIt || trackSession.status == .teamWork
            let bobY = isBobbing ? CGFloat(abs(sin(phase * 6.0 + Double(lane)))) * (-1.8 * s) : 0
            drawPushBot(
                in: &context,
                origin: CGPoint(x: agentX, y: cy - agentSize * 0.5 + bobY),
                size: agentSize,
                color: GlancePalette.creamInk
            )
        }
    }

    private func drawPushBot(in context: inout GraphicsContext, origin: CGPoint, size: CGFloat, color: Color) {
        let px = size / 4.0
        let pixels: [(Int, Int)] = [
            (1, 0), (2, 0),
            (0, 1), (1, 1), (2, 1), (3, 1),
            (1, 2), (2, 2), (3, 2),
            (0, 3), (2, 3)
        ]
        var path = Path()
        for (c, r) in pixels {
            path.addRect(CGRect(
                x: origin.x + CGFloat(c) * px,
                y: origin.y + CGFloat(r) * px,
                width: px * 0.9,
                height: px * 0.9
            ))
        }
        context.fill(path, with: .color(color))
    }
}
