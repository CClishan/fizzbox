import AppKit
import FizzBoxCore
import FizzBoxUI
import SwiftUI

@MainActor
final class AppRuntime {
    let store: FizzBoxStore
    let panelController: FloatingPanelController

    init() {
        let store = FizzBoxStore()
        self.store = store
        self.panelController = FloatingPanelController(store: store)
    }

    func start() {
        store.configureHTMLProvider {
            MobileMirrorHTML.html
        }
        store.start()
        panelController.show()
    }

    func stop() {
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

    private var runtime: AppRuntime {
        FizzBoxAppDelegate.sharedRuntime
    }

    var body: some Scene {
        MenuBarExtra {
            VStack(spacing: 0) {
                MenuBarPopoverView(
                    store: runtime.store,
                    onToggleCube: { runtime.panelController.toggle() },
                    onSnapToBottomCenter: { runtime.panelController.snapToBottomCenter() }
                )

                Divider().overlay(Color.white.opacity(0.08))

                HStack {
                    Text("端口 \(runtime.store.snapshot.serverPort)")
                        .font(.system(size: 10.5, weight: .medium, design: .monospaced))
                        .foregroundStyle(GlancePalette.slateTimePhrase)

                    Spacer()

                    Button("退出 FizzBox") {
                        NSApp.terminate(nil)
                    }
                    .buttonStyle(.plain)
                    .font(.system(size: 11, weight: .semibold, design: .rounded))
                    .foregroundStyle(GlancePalette.mutedCreamInk)
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 9)
                .background(Color(hex: 0x0D0E12))
            }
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
        let urgent = store.snapshot.needsAttentionCount
        let working = store.snapshot.workingCount

        HStack(spacing: 4) {
            Image(nsImage: urgent > 0 ? Self.attentionOctopus : Self.octopus)
                .accessibilityHidden(true)
            if urgent > 0 || working > 0 {
                Text("\(urgent > 0 ? urgent : working)")
                    .font(.system(size: 11, weight: urgent > 0 ? .bold : .semibold, design: .rounded))
                    .monospacedDigit()
            }
        }
        .accessibilityLabel(urgent > 0 ? "FizzBox，\(urgent) 项需要关注" : "FizzBox，\(working) 项运行中")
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
