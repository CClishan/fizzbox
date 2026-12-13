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

    public var body: some View {
        let shape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)

        ZStack {
            if isLiveInteractive {
                shape
                    .fill(Color.black.opacity(0.001))
                    .shadow(color: .black.opacity(0.36), radius: 18, x: 0, y: 8)

                LiveGlassBackdrop(
                    cornerRadius: cornerRadius,
                    style: .regular,
                    tintColor: OpticalTint.obsidianNSColor(alpha: 0.50)
                )
                .clipShape(shape)

                shape
                    .fill(
                        LinearGradient(
                            colors: [
                                Color(hex: 0x0B0D14).opacity(0.62),
                                Color(hex: 0x07090F).opacity(0.74)
                            ],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                    .clipShape(shape)
            } else {
                previewFill(shape: shape)
                    .shadow(color: .black.opacity(0.36), radius: 18, x: 0, y: 8)
            }

            if let statusAccent {
                RadialGradient(
                    colors: [
                        statusAccent.opacity(0.08),
                        .clear
                    ],
                    center: UnitPoint(x: 0.74, y: 0.26),
                    startRadius: 1,
                    endRadius: max(60, cornerRadius * 6)
                )
                .clipShape(shape)
                .allowsHitTesting(false)
            }

            LinearGradient(
                colors: [
                    Color.white.opacity(0.08),
                    .clear
                ],
                startPoint: .top,
                endPoint: .bottom
            )
            .frame(height: 12)
            .frame(maxHeight: .infinity, alignment: .top)
            .clipShape(shape)
            .allowsHitTesting(false)

            shape
                .stroke(
                    LinearGradient(
                        colors: [
                            Color.white.opacity(isHovered ? 0.24 : 0.16),
                            Color.white.opacity(0.06),
                            Color.white.opacity(0.10)
                        ],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    ),
                    lineWidth: 1.0
                )
                .allowsHitTesting(false)
        }
    }

    @ViewBuilder
    private func previewFill(shape: RoundedRectangle) -> some View {
        shape
            .fill(
                LinearGradient(
                    colors: [
                        Color(hex: 0x0D1018).opacity(0.80),
                        Color(hex: 0x080A10).opacity(0.88)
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
                            .init(color: .clear, location: 0.38),
                            .init(color: Color.white.opacity(0.05), location: 0.50),
                            .init(color: .clear, location: 0.62),
                            .init(color: .clear, location: 1.0)
                        ],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
            )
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
                        .shadow(color: .black.opacity(0.30), radius: 10, x: 0, y: 3)

                    Capsule()
                        .fill(.clear)
                        .glassEffect(
                            .regular
                                .tint(Color(hex: 0x0B0D14).opacity(0.58))
                                .interactive(),
                            in: Capsule()
                        )
                } else {
                    Capsule()
                        .fill(obsidianCapsuleFill)
                        .shadow(color: .black.opacity(0.30), radius: 10, x: 0, y: 3)
                }
            } else {
                Capsule()
                    .fill(obsidianCapsuleFill)
                    .shadow(color: .black.opacity(0.30), radius: 10, x: 0, y: 3)
            }

            Capsule()
                .stroke(
                    LinearGradient(
                        colors: [
                            Color.white.opacity(0.16),
                            Color.white.opacity(0.08)
                        ],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    ),
                    lineWidth: 0.85
                )
                .allowsHitTesting(false)
        }
    }

    private var obsidianCapsuleFill: LinearGradient {
        LinearGradient(
            colors: [
                Color(hex: 0x10131C).opacity(0.82),
                Color(hex: 0x0A0C12).opacity(0.88)
            ],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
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
        content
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

    private var usesNeutralAccent: Bool {
        accent == GlancePalette.creamInk
    }

    public var body: some View {
        let shape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)

        content
            .background {
                if isSelected {
                    shape
                        .fill(
                            usesNeutralAccent
                                ? Color.white.opacity(0.16)
                                : accent.opacity(0.20)
                        )
                        .overlay(
                            shape.stroke(
                                usesNeutralAccent
                                    ? Color.white.opacity(0.28)
                                    : accent.opacity(0.55),
                                lineWidth: 0.9
                            )
                        )
                } else {
                    shape
                        .fill(Color.white.opacity(0.05))
                        .overlay(
                            shape.stroke(Color.white.opacity(0.085), lineWidth: 0.75)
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
            .background(shape.fill(Color.black.opacity(0.26)))
            .overlay(shape.stroke(Color.white.opacity(0.11), lineWidth: 0.75))
            .overlay(alignment: .top) {
                LinearGradient(
                    colors: [
                        Color.white.opacity(0.06),
                        .clear
                    ],
                    startPoint: .top,
                    endPoint: .bottom
                )
                .frame(height: 10)
                .clipShape(shape)
                .allowsHitTesting(false)
            }
    }
}

public struct NativeGlassPopoverBackdrop: View {
    public var statusAccent: Color?
    public var isLiveInteractive: Bool
    public var translucentGradient: Bool
    public var cornerRadius: CGFloat
    public var contentWidth: CGFloat
    public var contentHeight: CGFloat?
    public var anchorsToMenuBar: Bool

    public init(
        statusAccent: Color? = nil,
        isLiveInteractive: Bool = true,
        translucentGradient: Bool = true,
        cornerRadius: CGFloat = 16,
        contentWidth: CGFloat = 432,
        contentHeight: CGFloat? = nil,
        anchorsToMenuBar: Bool = false
    ) {
        self.statusAccent = statusAccent
        self.isLiveInteractive = isLiveInteractive
        self.translucentGradient = translucentGradient
        self.cornerRadius = cornerRadius
        self.contentWidth = contentWidth
        self.contentHeight = contentHeight
        self.anchorsToMenuBar = anchorsToMenuBar
    }

    public var body: some View {
        ZStack {
            if isLiveInteractive {
                WindowGlassAccessor(
                    contentWidth: contentWidth,
                    contentHeight: contentHeight,
                    anchorsToMenuBar: anchorsToMenuBar
                )
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .allowsHitTesting(false)

                PopoverGlassHost(cornerRadius: cornerRadius)

                smokeGradient

                RadialGradient(
                    colors: [
                        Color.white.opacity(0.04),
                        .clear
                    ],
                    center: .top,
                    startRadius: 1,
                    endRadius: 340
                )

                popoverShape
                    .strokeBorder(
                        LinearGradient(
                            colors: [
                                Color.white.opacity(0.24),
                                Color.white.opacity(0.08),
                                Color.white.opacity(0.16)
                            ],
                            startPoint: .top,
                            endPoint: .bottom
                        ),
                        lineWidth: 0.9
                    )
                    .allowsHitTesting(false)
            } else {
                smokeGradient

                RadialGradient(
                    colors: [
                        Color.white.opacity(0.05),
                        .clear
                    ],
                    center: .top,
                    startRadius: 1,
                    endRadius: 300
                )

                popoverShape
                    .fill(
                        LinearGradient(
                            colors: [
                                Color.white.opacity(0.10),
                                .clear
                            ],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    )
                    .frame(height: 20)
                    .frame(maxHeight: .infinity, alignment: .top)

                popoverShape
                    .fill(
                        LinearGradient(
                            colors: [
                                .clear,
                                Color.white.opacity(0.06)
                            ],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    )
                    .frame(height: 1)
                    .frame(maxHeight: .infinity, alignment: .bottom)

                popoverShape
                    .strokeBorder(
                        LinearGradient(
                            colors: [
                                Color.white.opacity(0.34),
                                Color.white.opacity(0.10),
                                Color.white.opacity(0.24)
                            ],
                            startPoint: .top,
                            endPoint: .bottom
                        ),
                        lineWidth: 1.0
                    )
            }

            if let statusAccent {
                RadialGradient(
                    colors: [
                        statusAccent.opacity(0.10),
                        .clear
                    ],
                    center: UnitPoint(x: 0.78, y: 0.18),
                    startRadius: 1,
                    endRadius: 300
                )
            }
        }
        .clipShape(popoverShape)
    }

    private var popoverShape: RoundedRectangle {
        RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
    }

    private var smokeGradient: some View {
        popoverShape
            .fill(
                LinearGradient(
                    stops: smokeStops,
                    startPoint: .top,
                    endPoint: .bottom
                )
            )
    }

    private var smokeStops: [Gradient.Stop] {
        if translucentGradient {
            if isLiveInteractive {
                return [
                    .init(color: Color.black.opacity(0.62), location: 0.00),
                    .init(color: Color.black.opacity(0.48), location: 0.38),
                    .init(color: Color.black.opacity(0.24), location: 0.64),
                    .init(color: Color.black.opacity(0.12), location: 0.84),
                    .init(color: Color.black.opacity(0.20), location: 1.00)
                ]
            }
            return [
                .init(color: Color.black.opacity(0.74), location: 0.00),
                .init(color: Color.black.opacity(0.62), location: 0.38),
                .init(color: Color.black.opacity(0.34), location: 0.64),
                .init(color: Color.black.opacity(0.18), location: 0.84),
                .init(color: Color.black.opacity(0.26), location: 1.00)
            ]
        }
        if isLiveInteractive {
            return [
                .init(color: Color.black.opacity(0.66), location: 0.00),
                .init(color: Color.black.opacity(0.48), location: 1.00)
            ]
        }
        return [
            .init(color: Color.black.opacity(0.78), location: 0.00),
            .init(color: Color.black.opacity(0.62), location: 1.00)
        ]
    }
}

public extension View {
    @ViewBuilder
    func nativeGlassInteractiveCircle(
        accent: Color? = nil,
        isHighlighted: Bool = false,
        isLiveInteractive: Bool = true
    ) -> some View {
        self.background(
            Circle()
                .fill(Color.white.opacity(isHighlighted ? 0.16 : 0.06))
                .overlay(
                    Circle()
                        .stroke(
                            Color.white.opacity(isHighlighted ? 0.28 : 0.11),
                            lineWidth: 0.75
                        )
                )
        )
    }
}

private enum OpticalTint {
    static func obsidianNSColor(alpha: Double) -> NSColor {
        NSColor(srgbRed: 0.03, green: 0.04, blue: 0.08, alpha: alpha)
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
            view.effectIsInteractive = false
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
    let cornerRadius: CGFloat

    var body: some View {
        if #available(macOS 26.0, *) {
            PopoverGlassNSView(cornerRadius: cornerRadius)
        } else {
            PopoverVisualEffectNSView(cornerRadius: cornerRadius)
        }
    }
}

@available(macOS 26.0, *)
private struct PopoverGlassNSView: NSViewRepresentable {
    let cornerRadius: CGFloat

    func makeNSView(context: Context) -> NSGlassEffectView {
        let view = NSGlassEffectView()
        configure(view)
        return view
    }

    func updateNSView(_ nsView: NSGlassEffectView, context: Context) {
        configure(nsView)
    }

    private func configure(_ view: NSGlassEffectView) {
        view.style = .clear
        view.appearance = NSAppearance(named: .darkAqua)
        view.cornerRadius = cornerRadius
        view.tintColor = nil
        if #available(macOS 27.0, *) {
            view.effectIsInteractive = false
        }
    }
}

private struct PopoverVisualEffectNSView: NSViewRepresentable {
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
        nsView.layer?.masksToBounds = true
    }
}

enum PopoverGlassFrame {
    static func target(
        current: NSRect,
        visibleFrame: NSRect,
        targetWidth: CGFloat,
        targetHeight: CGFloat?
    ) -> NSRect {
        let menuBarGap = visibleFrame.maxY - current.maxY
        let topY = menuBarGap > 10 ? visibleFrame.maxY - 6 : min(current.maxY, visibleFrame.maxY)
        let requestedHeight = ceil(targetHeight ?? current.height)
        let availableHeight = max(240, topY - visibleFrame.minY - 8)
        let clampedHeight = min(requestedHeight, availableHeight)
        return NSRect(
            x: current.origin.x,
            y: topY - clampedHeight,
            width: targetWidth,
            height: clampedHeight
        )
    }

    static func requiresUpdate(current: NSRect, target: NSRect) -> Bool {
        let deltas = [
            abs(target.origin.x - current.origin.x),
            abs(target.origin.y - current.origin.y),
            abs(target.width - current.width),
            abs(target.height - current.height)
        ]
        return deltas.contains { $0 > 0.5 }
    }
}

private final class WindowGlassHostingView: NSView {
    var targetWidth: CGFloat = 432
    var targetHeight: CGFloat?
    var anchorsToMenuBar: Bool = false
    private var isApplyingFrame: Bool = false

    override func hitTest(_ point: NSPoint) -> NSView? {
        nil
    }

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        NotificationCenter.default.removeObserver(self)
        applyWindowGlass()
        window?.invalidateShadow()
        guard let window else { return }
        let notifications: [Notification.Name] = [
            NSWindow.didBecomeKeyNotification,
            NSWindow.didResizeNotification,
            NSWindow.didMoveNotification
        ]
        for name in notifications {
            NotificationCenter.default.addObserver(
                self,
                selector: #selector(windowFrameDidChange),
                name: name,
                object: window
            )
        }
        schedulePin()
    }

    deinit {
        NotificationCenter.default.removeObserver(self)
    }

    func applyWindowGlass() {
        guard let window else { return }
        window.isOpaque = false
        window.backgroundColor = .clear
    }

    func syncTargets(width: CGFloat, height: CGFloat?) {
        targetWidth = width
        targetHeight = height
        pinToMenuBar()
        schedulePin()
    }

    func pinToMenuBar() {
        guard let window else { return }
        window.isOpaque = false
        window.backgroundColor = .clear
        guard anchorsToMenuBar else { return }
        guard let visibleFrame = window.screen?.visibleFrame ?? NSScreen.main?.visibleFrame else {
            return
        }
        let target = PopoverGlassFrame.target(
            current: window.frame,
            visibleFrame: visibleFrame,
            targetWidth: targetWidth,
            targetHeight: targetHeight
        )
        guard PopoverGlassFrame.requiresUpdate(current: window.frame, target: target) else { return }
        isApplyingFrame = true
        defer { isApplyingFrame = false }
        window.setFrame(target, display: true, animate: false)
        window.invalidateShadow()
    }

    @objc private func windowFrameDidChange() {
        guard !isApplyingFrame else { return }
        schedulePin()
    }

    private func schedulePin() {
        DispatchQueue.main.async { [weak self] in
            self?.pinToMenuBar()
        }
    }
}

private struct WindowGlassAccessor: NSViewRepresentable {
    let contentWidth: CGFloat
    let contentHeight: CGFloat?
    let anchorsToMenuBar: Bool

    func makeNSView(context: Context) -> WindowGlassHostingView {
        let view = WindowGlassHostingView()
        view.targetWidth = contentWidth
        view.targetHeight = contentHeight
        view.anchorsToMenuBar = anchorsToMenuBar
        view.applyWindowGlass()
        view.pinToMenuBar()
        return view
    }

    func updateNSView(_ nsView: WindowGlassHostingView, context: Context) {
        nsView.anchorsToMenuBar = anchorsToMenuBar
        nsView.applyWindowGlass()
        nsView.syncTargets(width: contentWidth, height: contentHeight)
    }
}
