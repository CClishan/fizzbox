import AppKit
import FizzBoxCore
import FizzBoxUI
import SwiftUI

@MainActor
final class AppRuntime {
    let store: FizzBoxStore
    let panelController: FloatingPanelController
    let usageDashboardController: UsageDashboardPanelController

    init() {
        let store = FizzBoxStore()
        let panelController = FloatingPanelController(store: store)
        let usageDashboardController = UsageDashboardPanelController(store: store)
        self.store = store
        self.panelController = panelController
        self.usageDashboardController = usageDashboardController
        panelController.onToggleUsageDashboard = { [weak panelController, weak usageDashboardController] in
            usageDashboardController?.toggle(relativeTo: panelController?.currentPanelFrame)
        }
    }

    func start() {
        store.configureHTMLProvider {
            MobileMirrorHTML.html
        }
        store.start()
        panelController.show()
    }

    func stop() {
        usageDashboardController.tearDown()
        panelController.tearDown()
        store.stop()
    }
}

@MainActor
final class FizzBoxAppDelegate: NSObject, NSApplicationDelegate {
    static let sharedRuntime = AppRuntime()

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.accessory)
        Self.sharedRuntime.start()
    }

    func applicationWillTerminate(_ notification: Notification) {
        Self.sharedRuntime.stop()
    }
}

@main
struct FizzBoxApp: App {
    @NSApplicationDelegateAdaptor(FizzBoxAppDelegate.self) private var appDelegate
    @State private var menuTab: PopoverTab = .usage
    @State private var popoverContentHeight: CGFloat = 0

    private var runtime: AppRuntime {
        FizzBoxAppDelegate.sharedRuntime
    }

    private var popoverAccent: Color? {
        if runtime.store.snapshot.needsAttentionCount > 0 {
            return GlancePalette.yourTurnCoral
        }
        return runtime.store.snapshot.activeSession?.status.accentColor
    }

    private var strings: AppStrings {
        AppStrings(runtime.store.preferences.language)
    }

    var body: some Scene {
        let s = strings
        return MenuBarExtra {
            VStack(spacing: 0) {
                MenuBarPopoverView(
                    store: runtime.store,
                    onToggleCube: { runtime.panelController.toggle() },
                    onSnapToBottomCenter: { runtime.panelController.snapToBottomCenter() },
                    usesOwnBackdrop: false,
                    initialTab: menuTab,
                    onTabChange: { menuTab = $0 }
                )

                Rectangle()
                    .fill(
                        LinearGradient(
                            colors: [
                                Color.white.opacity(0.04),
                                Color.white.opacity(0.16),
                                Color.white.opacity(0.04)
                            ],
                            startPoint: .leading,
                            endPoint: .trailing
                        )
                    )
                    .frame(height: 0.75)

                HStack {
                    Text(s.portLabel(runtime.store.snapshot.serverPort))
                        .font(.system(size: 10.5, weight: .medium, design: .monospaced))
                        .foregroundStyle(GlancePalette.slateTimePhrase)

                    Spacer()

                    Button {
                        NSApp.terminate(nil)
                    } label: {
                        NativeGlassChip(cornerRadius: 9) {
                            Text(s.quitApp)
                                .font(.system(size: 11, weight: .semibold, design: .rounded))
                                .foregroundStyle(GlancePalette.creamInk.opacity(0.9))
                                .padding(.horizontal, 11)
                                .padding(.vertical, 5)
                        }
                    }
                    .buttonStyle(.plain)
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 9)
            }
            .fixedSize(horizontal: false, vertical: true)
            .onGeometryChange(for: CGFloat.self) { proxy in
                proxy.size.height
            } action: { height in
                if abs(popoverContentHeight - height) > 0.5 {
                    popoverContentHeight = height
                }
            }
            .background {
                NativeGlassPopoverBackdrop(
                    statusAccent: popoverAccent,
                    translucentGradient: menuTab == .usage,
                    cornerRadius: 16,
                    contentWidth: 432,
                    contentHeight: popoverContentHeight > 80 ? popoverContentHeight : nil,
                    anchorsToMenuBar: true
                )
            }
            .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
            .frame(width: 432, alignment: .top)
            .frame(maxHeight: .infinity, alignment: .top)
            .containerBackground(Color.clear, for: .window)
            .preferredColorScheme(.dark)
        } label: {
            MenuBarStatusLabel(store: runtime.store)
        }
        .menuBarExtraStyle(.window)
    }
}

private struct MenuBarStatusLabel: View {
    var store: FizzBoxStore

    private static let octopus = makeIcon()
    private static let attentionOctopus = makeIcon(tint: NSColor(GlancePalette.yourTurnCoral))

    var body: some View {
        let s = AppStrings(store.preferences.language)
        let urgent = store.snapshot.needsAttentionCount
        let working = store.snapshot.workingCount

        return HStack(spacing: 4) {
            Image(nsImage: urgent > 0 ? Self.attentionOctopus : Self.octopus)
                .accessibilityHidden(true)
            if urgent > 0 || working > 0 {
                Text("\(urgent > 0 ? urgent : working)")
                    .font(.system(size: 11, weight: urgent > 0 ? .bold : .semibold, design: .rounded))
                    .monospacedDigit()
            }
        }
        .accessibilityLabel(urgent > 0 ? s.menuBarAttention(urgent) : s.menuBarRunning(working))
    }

    private static func makeIcon(tint: NSColor? = nil) -> NSImage {
        let color = (tint ?? .black).cgColor
        let image = NSImage(size: NSSize(width: 17, height: 16), flipped: false) { rect in
            guard let context = NSGraphicsContext.current?.cgContext else { return false }
            OctopusMark.draw(in: context, bounds: rect.insetBy(dx: 0.75, dy: 0.75), color: color)
            return true
        }
        image.isTemplate = tint == nil
        return image
    }
}
