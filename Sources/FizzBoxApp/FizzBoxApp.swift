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

    var body: some View {
        let urgent = store.snapshot.needsAttentionCount
        let working = store.snapshot.workingCount

        HStack(spacing: 4) {
            if urgent > 0 {
                Image(systemName: "exclamationmark.circle.fill")
                    .symbolRenderingMode(.palette)
                    .foregroundStyle(.white, Color(hex: 0xFF6A2B))
                Text("\(urgent)")
                    .font(.system(size: 11, weight: .bold, design: .rounded))
                    .monospacedDigit()
            } else if working > 0 {
                Image(systemName: "sparkle")
                Text("\(working)")
                    .font(.system(size: 11, weight: .semibold, design: .rounded))
                    .monospacedDigit()
            } else if !store.snapshot.isIdle {
                Image(systemName: "checkmark.circle.fill")
            } else {
                Image(systemName: "square.grid.2x2")
            }
        }
    }
}
