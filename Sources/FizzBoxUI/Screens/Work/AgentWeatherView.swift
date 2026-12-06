import FizzBoxCore
import SwiftUI

/// Dot-matrix pixel rain work screen with layered cobalt/indigo streaks, cyan sparkles,
/// bottom pool ripples, bold tabular clock, and top status summary.
public struct AgentWeatherView: View {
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

    private var workingCount: Int {
        allSessions.filter { $0.status == .onIt }.count
    }

    public var body: some View {
        let isGlass = preferences.bezelStyle == .nativeGlass
        GeometryReader { proxy in
            let side = min(proxy.size.width, proxy.size.height)
            let s = GlancePalette.scale(for: side)

            ZStack {
                if isGlass {
                    Color.clear
                } else {
                    GlancePalette.oledBlack
                }

                if isLiveAnimated {
                    TimelineView(.animation(minimumInterval: 1.0 / 30.0)) { context in
                        weatherContent(scale: s, phase: context.date.timeIntervalSinceReferenceDate, isGlass: isGlass)
                    }
                } else {
                    weatherContent(scale: s, phase: now.timeIntervalSinceReferenceDate, isGlass: isGlass)
                }
            }
        }
    }

    @ViewBuilder
    private func weatherContent(scale s: CGFloat, phase: Double, isGlass: Bool) -> some View {
        let pad = 13 * s
        let urgent = needsAttentionCount > 0
        let statusColor = urgent ? GlancePalette.yourTurnCoral : GlancePalette.onItLavender
        let headerStatus: AgentStatus = urgent ? .yourTurn : .onIt
        let headerLabel: String = {
            if needsAttentionCount > 0 {
                return "\(needsAttentionCount) ask you"
            } else if workingCount > 0 {
                return "\(workingCount) working"
            } else {
                return "\(max(1, allSessions.count)) active"
            }
        }()

        ZStack {
            DotMatrixCanvas(columns: 22, rows: 20, dotShape: .circle, dotFillRatio: 0.62) { col, row in
                sampleRainDot(col: col, row: row, phase: phase, urgent: urgent)
            }
            .padding(6 * s)

            // Subtle top & bottom OLED contrast scrims so typography pops cleanly
            VStack {
                LinearGradient(
                    colors: [Color.black.opacity(isGlass ? 0.34 : 0.88), Color.black.opacity(0.0)],
                    startPoint: .top,
                    endPoint: .bottom
                )
                .frame(height: 36 * s)
                Spacer()
                LinearGradient(
                    colors: [Color.black.opacity(0.0), Color.black.opacity(isGlass ? 0.38 : 0.9)],
                    startPoint: .top,
                    endPoint: .bottom
                )
                .frame(height: 44 * s)
            }
            .allowsHitTesting(false)

            VStack(alignment: .leading, spacing: 0) {
                HStack(spacing: 8 * s) {
                    AsteriskSpinner(
                        status: headerStatus,
                        size: 12.5 * s,
                        phaseOverride: isLiveAnimated ? nil : 0.7,
                        isLiveAnimated: isLiveAnimated
                    )
                    .padding(.leading, 2 * s)

                    Text(headerLabel)
                        .font(GlancePalette.uiFont(size: 11.5 * s, weight: .bold))
                        .foregroundStyle(statusColor)

                    Spacer()
                }

                Spacer()

                HStack(alignment: .bottom) {
                    Text(GlancePalette.formattedClock(now))
                        .font(GlancePalette.monoFont(size: 22 * s, weight: .bold))
                        .monospacedDigit()
                        .foregroundStyle(GlancePalette.creamInk)
                        .shadow(color: GlancePalette.oledBlack.opacity(0.95), radius: 4 * s, x: 0, y: 1)

                    Spacer()

                    // Subtle status indicator ring
                    ZStack {
                        Circle()
                            .stroke(session.status.accentColor.opacity(0.35), lineWidth: 1.8 * s)
                            .frame(width: 14 * s, height: 14 * s)
                        Circle()
                            .trim(from: 0.0, to: session.status == .allSet ? 1.0 : 0.72)
                            .stroke(
                                session.status.accentColor,
                                style: StrokeStyle(lineWidth: 1.8 * s, lineCap: .round)
                            )
                            .frame(width: 14 * s, height: 14 * s)
                            .rotationEffect(.radians(phase * (session.status == .onIt ? 1.8 : 0.3)))
                        Circle()
                            .fill(session.status.accentColor)
                            .frame(width: 4 * s, height: 4 * s)
                    }
                    .padding(.bottom, 3 * s)
                }
            }
            .padding(pad)
        }
    }

    private func sampleRainDot(col: Int, row: Int, phase: Double, urgent: Bool) -> DotMatrixSample? {
        // Reserve clean breathing space behind top label
        if row <= 2 && col <= 12 {
            return nil
        }

        // Bottom pool ripple in rows 18-19
        if row >= 18 {
            let rippleWave = 0.5 + 0.5 * sin(Double(col) * 0.85 - phase * 4.2 + Double(row) * 1.4)
            let shimmer = (col + row) % 3 == 0 ? 0.25 : 0.08
            let poolIntensity = shimmer + 0.42 * rippleWave
            let poolColor = (row == 19 && rippleWave > 0.72)
                ? Color(hex: 0x67E8F9)
                : Color(hex: 0x3B5BFF)
            return DotMatrixSample(color: poolColor, intensity: poolIntensity, glow: 0.55)
        }

        // Multi-layered deterministic rain streaks per column
        let speed = 5.2 + Double((col * 7) % 5) * 1.35
        let offset = Double((col * 13 + 5) % 19) * 1.1
        let cycle = 22.0
        let headY = (phase * speed + offset).truncatingRemainder(dividingBy: cycle) - 2.0
        let tailLen = 3.2 + Double((col * 3) % 3) * 1.3

        let distBehindHead = headY - Double(row)
        var bestIntensity = 0.0
        var isHeadSparkle = false

        if distBehindHead >= 0 && distBehindHead <= tailLen {
            let norm = 1.0 - (distBehindHead / tailLen)
            bestIntensity = pow(norm, 1.35)
            isHeadSparkle = distBehindHead < 0.95
        }

        // Secondary background slower streak for depth
        let speed2 = 3.4 + Double((col * 11 + 2) % 4) * 1.1
        let offset2 = Double((col * 17 + 9) % 23) * 1.3
        let headY2 = (phase * speed2 + offset2).truncatingRemainder(dividingBy: 25.0) - 3.0
        let dist2 = headY2 - Double(row)
        if dist2 >= 0 && dist2 <= 3.0 {
            let norm2 = (1.0 - dist2 / 3.0) * 0.55
            if norm2 > bestIntensity {
                bestIntensity = norm2
                isHeadSparkle = false
            }
        }

        guard bestIntensity > 0.04 else { return nil }

        // Keep bottom-left clock area subtly dimmed so HH:mm stays ultra crisp
        let clockZoneFade: Double = (row >= 15 && col <= 9) ? 0.28 : 1.0
        let finalIntensity = bestIntensity * clockZoneFade

        let color: Color
        if isHeadSparkle && col % 4 == 1 {
            color = Color(hex: 0xE0F7FF) // crisp white-cyan sparkle droplet
        } else if isHeadSparkle {
            color = (urgent && col % 5 == 0) ? Color(hex: 0xFFA26B) : Color(hex: 0x6BE4FF)
        } else if finalIntensity > 0.55 {
            color = Color(hex: 0x627BFF) // cobalt
        } else {
            color = Color(hex: 0x353E9C) // deep indigo
        }

        return DotMatrixSample(
            color: color,
            intensity: finalIntensity,
            glow: isHeadSparkle ? 0.95 : 0.45
        )
    }
}
