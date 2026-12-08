import AppKit
import SwiftUI

/// True native macOS hardware glass surface (`NSGlassEffectView` on macOS 26+ Liquid Glass,
/// with `NSVisualEffectView` HUD frost fallback on macOS 15, and an optical translucent
/// preview fallback for offscreen `ImageRenderer` snapshot tests).
public struct NativeGlassSurface: View {
    public let cornerRadius: CGFloat
    public var isLiveInteractive: Bool = true
    public var tintOpacity: Double = 0.26

    public init(
        cornerRadius: CGFloat,
        isLiveInteractive: Bool = true,
        tintOpacity: Double = 0.26
    ) {
        self.cornerRadius = cornerRadius
        self.isLiveInteractive = isLiveInteractive
        self.tintOpacity = tintOpacity
    }

    public var body: some View {
        let shape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)

        ZStack {
            if isLiveInteractive {
                LiveBackdropGlass(
                    cornerRadius: cornerRadius,
                    tintOpacity: tintOpacity
                )
                // Liquid Glass alone follows the wallpaper luminance and washes out
                // light content on bright desktops, so smoke the glass toward dark.
                shape.fill(
                    LinearGradient(
                        colors: [
                            Color(hex: 0x181C26).opacity(0.48),
                            Color(hex: 0x0D1018).opacity(0.60)
                        ],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
            } else {
                // Translucent frosted optical glass approximation for deterministic ImageRenderer checks
                shape
                    .fill(
                        LinearGradient(
                            colors: [
                                Color(hex: 0x181C26).opacity(0.46),
                                Color(hex: 0x0D1018).opacity(0.56)
                            ],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                    .overlay(
                        shape.fill(
                            LinearGradient(
                                colors: [
                                    Color.white.opacity(0.22),
                                    Color.white.opacity(0.06),
                                    Color.clear,
                                    Color.white.opacity(0.08)
                                ],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                        )
                    )
            }

            // Soft top liquid specular sheen
            VStack(spacing: 0) {
                LinearGradient(
                    colors: [
                        Color.white.opacity(0.12),
                        Color.white.opacity(0.03),
                        .clear
                    ],
                    startPoint: .top,
                    endPoint: .bottom
                )
                .frame(height: max(24, cornerRadius * 1.15))
                Spacer(minLength: 0)
            }
            .clipShape(shape)
            .allowsHitTesting(false)

            // Precision chamfered glass rim (bright top-left catchlight + subtle cool bottom highlight)
            shape
                .stroke(
                    LinearGradient(
                        colors: [
                            Color.white.opacity(0.62),
                            Color.white.opacity(0.16),
                            Color.white.opacity(0.10),
                            Color.white.opacity(0.36)
                        ],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    ),
                    lineWidth: 1.25
                )
                .allowsHitTesting(false)

            // Hairline outer depth stroke
            shape
                .stroke(Color.black.opacity(0.28), lineWidth: 0.65)
                .allowsHitTesting(false)
        }
        .shadow(color: Color.black.opacity(0.24), radius: 16, x: 0, y: 8)
    }
}

/// Matching floating Liquid Glass capsule background for the below-cube hover controls.
public struct NativeGlassCapsuleBackground: View {
    public var isLiveInteractive: Bool = true

    public init(isLiveInteractive: Bool = true) {
        self.isLiveInteractive = isLiveInteractive
    }

    public var body: some View {
        ZStack {
            if isLiveInteractive {
                LiveBackdropGlass(cornerRadius: 999, tintOpacity: 0.34)
                    .clipShape(Capsule())
                Capsule()
                    .fill(
                        LinearGradient(
                            colors: [
                                Color(hex: 0x181C26).opacity(0.48),
                                Color(hex: 0x0D1018).opacity(0.60)
                            ],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
            } else {
                Capsule()
                    .fill(
                        LinearGradient(
                            colors: [
                                Color(hex: 0x1A1E29).opacity(0.68),
                                Color(hex: 0x0F1219).opacity(0.76)
                            ],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    )
            }

            Capsule()
                .stroke(
                    LinearGradient(
                        colors: [Color.white.opacity(0.45), Color.white.opacity(0.14)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    ),
                    lineWidth: 0.9
                )
        }
        .shadow(color: .black.opacity(0.28), radius: 10, x: 0, y: 3)
    }
}

// MARK: - AppKit Backdrop Glass Host

private struct LiveBackdropGlass: View {
    let cornerRadius: CGFloat
    let tintOpacity: Double

    var body: some View {
        if #available(macOS 26.0, *) {
            LiquidGlassNSView(cornerRadius: cornerRadius, tintOpacity: tintOpacity)
                .clipShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
        } else {
            HUDVisualEffectNSView(cornerRadius: cornerRadius, tintOpacity: tintOpacity)
                .clipShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
        }
    }
}

@available(macOS 26.0, *)
private struct LiquidGlassNSView: NSViewRepresentable {
    let cornerRadius: CGFloat
    let tintOpacity: Double

    func makeNSView(context: Context) -> NSGlassEffectView {
        let view = NSGlassEffectView()
        view.style = .regular
        view.appearance = NSAppearance(named: .darkAqua)
        view.cornerRadius = cornerRadius
        view.tintColor = NSColor(srgbRed: 0.04, green: 0.05, blue: 0.09, alpha: tintOpacity)
        return view
    }

    func updateNSView(_ nsView: NSGlassEffectView, context: Context) {
        nsView.style = .regular
        nsView.appearance = NSAppearance(named: .darkAqua)
        nsView.cornerRadius = cornerRadius
        nsView.tintColor = NSColor(srgbRed: 0.04, green: 0.05, blue: 0.09, alpha: tintOpacity)
    }
}

private struct HUDVisualEffectNSView: NSViewRepresentable {
    let cornerRadius: CGFloat
    let tintOpacity: Double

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
        view.layer?.backgroundColor = NSColor(srgbRed: 0.04, green: 0.05, blue: 0.09, alpha: tintOpacity * 0.5).cgColor
        return view
    }

    func updateNSView(_ nsView: NSVisualEffectView, context: Context) {
        nsView.layer?.cornerRadius = cornerRadius
    }
}
