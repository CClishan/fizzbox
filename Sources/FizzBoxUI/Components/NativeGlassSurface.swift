import AppKit
import SwiftUI

public enum NativeGlassStyle: Sendable {
    case regular
    case clear
}

public struct NativeGlassSurface: View {
    public let cornerRadius: CGFloat
    public var statusAccent: Color?
    public var isLiveInteractive: Bool
    public var tintOpacity: Double
    public var style: NativeGlassStyle
    public var isHovered: Bool

    public init(
        cornerRadius: CGFloat,
        statusAccent: Color? = nil,
        isLiveInteractive: Bool = true,
        tintOpacity: Double = 0.20,
        style: NativeGlassStyle = .clear,
        isHovered: Bool = false
    ) {
        self.cornerRadius = cornerRadius
        self.statusAccent = statusAccent
        self.isLiveInteractive = isLiveInteractive
        self.tintOpacity = tintOpacity
        self.style = style
        self.isHovered = isHovered
    }

    private var resolvedTintOpacity: Double {
        min(0.30, max(0.10, tintOpacity))
    }

    public var body: some View {
        let shape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)

        ZStack {
            if isLiveInteractive {
                shape
                    .fill(Color.black.opacity(0.001))
                    .shadow(color: Color.black.opacity(0.26), radius: 18, x: 0, y: 9)
                    .shadow(color: Color.black.opacity(0.18), radius: 3, x: 0, y: 1.5)
                    .shadow(
                        color: statusAccent?.opacity(0.30) ?? .clear,
                        radius: statusAccent == nil ? 0 : 14,
                        x: 0,
                        y: 0
                    )

                LiveGlassBackdrop(
                    cornerRadius: cornerRadius,
                    style: style,
                    tintColor: OpticalTint.nsColor(accent: statusAccent, alpha: resolvedTintOpacity)
                )
                .clipShape(shape)

                shape.fill(
                    LinearGradient(
                        stops: [
                            .init(color: Color(hex: 0x0A0E18).opacity(0.12), location: 0.0),
                            .init(color: Color(hex: 0x0A0E18).opacity(0.19), location: 0.55),
                            .init(color: Color(hex: 0x060810).opacity(0.26), location: 1.0)
                        ],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
                .clipShape(shape)
            } else {
                previewFill(shape: shape)
                    .shadow(color: Color.black.opacity(0.26), radius: 18, x: 0, y: 9)
                    .shadow(color: Color.black.opacity(0.18), radius: 3, x: 0, y: 1.5)
                    .shadow(
                        color: statusAccent?.opacity(0.30) ?? .clear,
                        radius: statusAccent == nil ? 0 : 14,
                        x: 0,
                        y: 0
                    )
            }

            if let statusAccent {
                RadialGradient(
                    colors: [
                        statusAccent.opacity(0.16),
                        statusAccent.opacity(0.06),
                        .clear
                    ],
                    center: UnitPoint(x: 0.74, y: 0.28),
                    startRadius: 1,
                    endRadius: max(60, cornerRadius * 6)
                )
                .clipShape(shape)
                .allowsHitTesting(false)
            }

            meniscus(shape: shape)
            fresnelRim(shape: shape)

            shape
                .inset(by: 1.5)
                .stroke(
                    LinearGradient(
                        colors: [
                            Color.black.opacity(0.26),
                            Color.black.opacity(0.04),
                            Color.white.opacity(0.20)
                        ],
                        startPoint: .top,
                        endPoint: .bottom
                    ),
                    lineWidth: 0.75
                )
                .allowsHitTesting(false)

            shape
                .stroke(Color.black.opacity(0.36), lineWidth: 0.6)
                .allowsHitTesting(false)
        }
    }

    @ViewBuilder
    private func previewFill(shape: RoundedRectangle) -> some View {
        shape
            .fill(
                LinearGradient(
                    colors: [
                        Color(hex: 0x111624).opacity(0.32),
                        Color(hex: 0x0A0E18).opacity(0.46)
                    ],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
            )
            .overlay(
                shape.fill(
                    LinearGradient(
                        stops: [
                            .init(color: .clear, location: 0.0),
                            .init(color: .clear, location: 0.34),
                            .init(color: Color.white.opacity(0.13), location: 0.47),
                            .init(color: Color.white.opacity(0.04), location: 0.54),
                            .init(color: .clear, location: 0.66),
                            .init(color: .clear, location: 1.0)
                        ],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
            )
    }

    @ViewBuilder
    private func meniscus(shape: RoundedRectangle) -> some View {
        LinearGradient(
            colors: [
                Color.white.opacity(0.24),
                Color.white.opacity(0.06),
                .clear
            ],
            startPoint: .top,
            endPoint: .bottom
        )
        .frame(height: max(28, cornerRadius * 1.3))
        .frame(maxHeight: .infinity, alignment: .top)
        .clipShape(shape)
        .allowsHitTesting(false)
    }

    @ViewBuilder
    private func fresnelRim(shape: RoundedRectangle) -> some View {
        shape
            .stroke(
                LinearGradient(
                    colors: [
                        Color.white.opacity(isHovered ? 0.90 : 0.78),
                        Color(hex: 0xBAE6FD).opacity(0.32),
                        Color(hex: 0xC4B5FD).opacity(0.18),
                        statusAccent?.opacity(0.52) ?? Color.white.opacity(0.42)
                    ],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                ),
                lineWidth: 1.35
            )
            .allowsHitTesting(false)
    }
}

public struct NativeGlassCapsuleBackground: View {
    public var statusAccent: Color?
    public var isLiveInteractive: Bool

    public init(statusAccent: Color? = nil, isLiveInteractive: Bool = true) {
        self.statusAccent = statusAccent
        self.isLiveInteractive = isLiveInteractive
    }

    public var body: some View {
        ZStack {
            if isLiveInteractive {
                if #available(macOS 26.0, *) {
                    Capsule()
                        .fill(Color.black.opacity(0.001))
                        .shadow(color: .black.opacity(0.28), radius: 10, x: 0, y: 3)

                    Capsule()
                        .fill(.clear)
                        .glassEffect(
                            .regular
                                .tint(capsuleTint)
                                .interactive(),
                            in: Capsule()
                        )
                } else {
                    LiveGlassBackdrop(
                        cornerRadius: 999,
                        style: .clear,
                        tintColor: OpticalTint.nsColor(accent: statusAccent, alpha: 0.16)
                    )
                    .clipShape(Capsule())
                    .shadow(color: .black.opacity(0.28), radius: 10, x: 0, y: 3)

                    Capsule()
                        .fill(
                            LinearGradient(
                                colors: [
                                    Color(hex: 0x0A0E18).opacity(0.16),
                                    Color(hex: 0x060810).opacity(0.24)
                                ],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                        )
                }
            } else {
                Capsule()
                    .fill(
                        LinearGradient(
                            colors: [
                                Color(hex: 0x181C26).opacity(0.38),
                                Color(hex: 0x0D1018).opacity(0.50)
                            ],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    )
                    .shadow(color: .black.opacity(0.28), radius: 10, x: 0, y: 3)
            }

            LinearGradient(
                colors: [
                    Color.white.opacity(0.22),
                    Color.white.opacity(0.05),
                    .clear
                ],
                startPoint: .top,
                endPoint: .bottom
            )
            .frame(height: 13)
            .frame(maxHeight: .infinity, alignment: .top)
            .clipShape(Capsule())
            .allowsHitTesting(false)

            Capsule()
                .stroke(
                    LinearGradient(
                        colors: [
                            Color.white.opacity(0.74),
                            Color(hex: 0xBAE6FD).opacity(0.28),
                            Color(hex: 0xC4B5FD).opacity(0.16),
                            statusAccent?.opacity(0.48) ?? Color.white.opacity(0.34)
                        ],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    ),
                    lineWidth: 1.0
                )
                .allowsHitTesting(false)
        }
    }

    private var capsuleTint: Color {
        if let statusAccent {
            return statusAccent.opacity(0.26)
        }
        return Color.white.opacity(0.08)
    }
}

public struct NativeGlassContainer<Content: View>: View {
    public var spacing: CGFloat
    private let content: Content

    public init(spacing: CGFloat = 12, @ViewBuilder content: () -> Content) {
        self.spacing = spacing
        self.content = content()
    }

    public var body: some View {
        if #available(macOS 26.0, *) {
            GlassEffectContainer(spacing: spacing) {
                content
            }
        } else {
            content
        }
    }
}

public struct NativeGlassChip<Content: View>: View {
    public var cornerRadius: CGFloat
    public var isSelected: Bool
    public var accent: Color
    public var isLiveInteractive: Bool
    private let content: Content

    public init(
        cornerRadius: CGFloat = 8,
        isSelected: Bool = false,
        accent: Color = GlancePalette.creamInk,
        isLiveInteractive: Bool = true,
        @ViewBuilder content: () -> Content
    ) {
        self.cornerRadius = cornerRadius
        self.isSelected = isSelected
        self.accent = accent
        self.isLiveInteractive = isLiveInteractive
        self.content = content()
    }

    public var body: some View {
        let shape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)

        content
            .background {
                if isLiveInteractive, #available(macOS 26.0, *) {
                    shape
                        .fill(.clear)
                        .glassEffect(
                            (
                                isSelected
                                    ? Glass.regular.tint(accent.opacity(0.30))
                                    : Glass.clear.tint(Color.white.opacity(0.06))
                            )
                            .interactive(),
                            in: shape
                        )
                } else {
                    shape
                        .fill(
                            LinearGradient(
                                colors: [
                                    Color(hex: 0x141824).opacity(isSelected ? 0.56 : 0.36),
                                    Color(hex: 0x0A0D15).opacity(isSelected ? 0.62 : 0.44)
                                ],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                        )
                        .overlay(
                            LinearGradient(
                                colors: [Color.white.opacity(0.16), .clear],
                                startPoint: .top,
                                endPoint: .bottom
                            )
                            .frame(height: max(8, cornerRadius))
                            .frame(maxHeight: .infinity, alignment: .top)
                            .clipShape(shape)
                        )
                        .overlay(
                            shape.stroke(
                                LinearGradient(
                                    colors: [
                                        Color.white.opacity(0.30),
                                        Color.white.opacity(0.06),
                                        accent.opacity(isSelected ? 0.40 : 0.10)
                                    ],
                                    startPoint: .topLeading,
                                    endPoint: .bottomTrailing
                                ),
                                lineWidth: 0.75
                            )
                        )
                }
            }
    }
}

public struct NativeGlassSectionCard<Content: View>: View {
    public var cornerRadius: CGFloat
    private let content: Content

    public init(cornerRadius: CGFloat = 12, @ViewBuilder content: () -> Content) {
        self.cornerRadius = cornerRadius
        self.content = content()
    }

    public var body: some View {
        let shape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)

        content
            .background(
                shape.fill(
                    LinearGradient(
                        colors: [
                            Color(hex: 0x121722).opacity(0.40),
                            Color(hex: 0x090C13).opacity(0.50)
                        ],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
            )
            .background(
                LinearGradient(
                    colors: [Color.white.opacity(0.10), .clear],
                    startPoint: .top,
                    endPoint: .bottom
                )
                .frame(height: 1.0)
                .frame(maxHeight: .infinity, alignment: .top)
                .clipShape(shape)
            )
            .overlay(
                shape.stroke(
                    LinearGradient(
                        colors: [
                            Color.white.opacity(0.28),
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
}

public struct NativeGlassPopoverBackdrop: View {
    public var statusAccent: Color?
    public var isLiveInteractive: Bool

    public init(statusAccent: Color? = nil, isLiveInteractive: Bool = true) {
        self.statusAccent = statusAccent
        self.isLiveInteractive = isLiveInteractive
    }

    public var body: some View {
        Group {
            if isLiveInteractive {
                PopoverGlassHost(tintColor: OpticalTint.nsColor(accent: statusAccent, alpha: 0.18))
            } else {
                LinearGradient(
                    colors: [
                        Color(hex: 0x111624).opacity(0.62),
                        Color(hex: 0x0A0E18).opacity(0.74)
                    ],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
                .overlay(
                    RadialGradient(
                        colors: [
                            (statusAccent ?? Color(hex: 0xBAE6FD)).opacity(0.14),
                            .clear
                        ],
                        center: .top,
                        startRadius: 1,
                        endRadius: 320
                    )
                )
            }
        }
    }
}

public extension View {
    @ViewBuilder
    func nativeGlassInteractiveCircle(
        accent: Color? = nil,
        isHighlighted: Bool = false,
        isLiveInteractive: Bool = true
    ) -> some View {
        if isLiveInteractive, #available(macOS 26.0, *) {
            self.glassEffect(
                .clear
                    .tint((accent ?? Color.white).opacity(isHighlighted ? 0.32 : 0.10))
                    .interactive(),
                in: Circle()
            )
        } else {
            self.background(
                Circle()
                    .fill(
                        LinearGradient(
                            colors: [
                                Color.white.opacity(isHighlighted ? 0.24 : 0.12),
                                Color.black.opacity(0.30)
                            ],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    )
                    .overlay(
                        Circle()
                            .stroke(
                                LinearGradient(
                                    colors: [
                                        Color.white.opacity(isHighlighted ? 0.72 : 0.34),
                                        (accent ?? Color.white).opacity(isHighlighted ? 0.42 : 0.08)
                                    ],
                                    startPoint: .topLeading,
                                    endPoint: .bottomTrailing
                                ),
                                lineWidth: 0.75
                            )
                    )
            )
        }
    }
}

private enum OpticalTint {
    static func nsColor(accent: Color?, alpha: Double) -> NSColor {
        let base = NSColor(srgbRed: 0.03, green: 0.04, blue: 0.08, alpha: alpha)
        guard let accent else { return base }
        let resolved = NSColor(accent).usingColorSpace(.sRGB) ?? .white
        let mix = 0.16
        return NSColor(
            srgbRed: base.redComponent + (resolved.redComponent - base.redComponent) * mix,
            green: base.greenComponent + (resolved.greenComponent - base.greenComponent) * mix,
            blue: base.blueComponent + (resolved.blueComponent - base.blueComponent) * mix,
            alpha: alpha
        )
    }
}

private struct LiveGlassBackdrop: View {
    let cornerRadius: CGFloat
    let style: NativeGlassStyle
    let tintColor: NSColor

    var body: some View {
        if #available(macOS 26.0, *) {
            LiquidGlassHost(
                cornerRadius: cornerRadius,
                style: style,
                tintColor: tintColor
            )
        } else {
            HUDGlassHost(cornerRadius: cornerRadius)
        }
    }
}

@available(macOS 26.0, *)
private struct LiquidGlassHost: NSViewRepresentable {
    let cornerRadius: CGFloat
    let style: NativeGlassStyle
    let tintColor: NSColor

    func makeNSView(context: Context) -> NSGlassEffectView {
        let view = NSGlassEffectView()
        configure(view)
        return view
    }

    func updateNSView(_ nsView: NSGlassEffectView, context: Context) {
        configure(nsView)
    }

    private func configure(_ view: NSGlassEffectView) {
        view.style = style == .clear ? .clear : .regular
        view.appearance = NSAppearance(named: .darkAqua)
        view.cornerRadius = cornerRadius
        view.tintColor = tintColor
        if #available(macOS 27.0, *) {
            view.effectIsInteractive = true
        }
    }
}

private struct HUDGlassHost: NSViewRepresentable {
    let cornerRadius: CGFloat

    func makeNSView(context: Context) -> NSVisualEffectView {
        let view = NSVisualEffectView()
        view.appearance = NSAppearance(named: .darkAqua)
        view.material = .hudWindow
        view.blendingMode = .behindWindow
        view.state = .active
        view.wantsLayer = true
        view.layer?.cornerRadius = cornerRadius
        view.layer?.cornerCurve = .continuous
        view.layer?.masksToBounds = true
        return view
    }

    func updateNSView(_ nsView: NSVisualEffectView, context: Context) {
        nsView.layer?.cornerRadius = cornerRadius
        nsView.layer?.cornerCurve = .continuous
    }
}

private struct PopoverGlassHost: View {
    let tintColor: NSColor

    var body: some View {
        if #available(macOS 26.0, *) {
            PopoverGlassNSView(tintColor: tintColor)
        } else {
            PopoverVisualEffectNSView(tintColor: tintColor)
        }
    }
}

@available(macOS 26.0, *)
private struct PopoverGlassNSView: NSViewRepresentable {
    let tintColor: NSColor

    func makeNSView(context: Context) -> NSGlassEffectView {
        let view = NSGlassEffectView()
        configure(view)
        return view
    }

    func updateNSView(_ nsView: NSGlassEffectView, context: Context) {
        configure(nsView)
    }

    private func configure(_ view: NSGlassEffectView) {
        view.style = .regular
        view.appearance = NSAppearance(named: .darkAqua)
        view.tintColor = tintColor
        if #available(macOS 27.0, *) {
            view.effectIsInteractive = false
        }
    }
}

private struct PopoverVisualEffectNSView: NSViewRepresentable {
    let tintColor: NSColor

    func makeNSView(context: Context) -> NSVisualEffectView {
        let view = NSVisualEffectView()
        view.appearance = NSAppearance(named: .darkAqua)
        view.material = .popover
        view.blendingMode = .behindWindow
        view.state = .active
        view.wantsLayer = true
        view.layer?.backgroundColor = tintColor.withAlphaComponent(0.5).cgColor
        return view
    }

    func updateNSView(_ nsView: NSVisualEffectView, context: Context) {
        nsView.layer?.backgroundColor = tintColor.withAlphaComponent(0.5).cgColor
    }
}
