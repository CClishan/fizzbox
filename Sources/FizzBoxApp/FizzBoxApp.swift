import AppKit
import FizzBoxCore
import FizzBoxUI
import SwiftUI

@MainActor
final class AppRuntime {
    let store: FizzBoxStore
    let panelController: FloatingPanelController
    let usageDashboardController: UsageDashboardPanelController
    let menuBarController: MenuBarPanelController

    init() {
        let store = FizzBoxStore()
        let panelController = FloatingPanelController(store: store)
        let usageDashboardController = UsageDashboardPanelController(store: store)
        let menuBarController = MenuBarPanelController(store: store)
        self.store = store
        self.panelController = panelController
        self.usageDashboardController = usageDashboardController
        self.menuBarController = menuBarController
        panelController.onToggleUsageDashboard = { [weak panelController, weak usageDashboardController] in
            usageDashboardController?.toggle(relativeTo: panelController?.currentPanelFrame)
        }
        menuBarController.onToggleCube = { [weak panelController] in
            panelController?.toggle()
        }
        menuBarController.onSnapToBottomCenter = { [weak panelController] in
            panelController?.snapToBottomCenter()
        }
    }

    func start() {
        store.configureHTMLProvider {
            MobileMirrorHTML.html
        }
        store.start()
        panelController.show()
        menuBarController.start()
    }

    func stop() {
        menuBarController.tearDown()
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

    var body: some Scene {
        Settings {
            EmptyView()
        }
    }
}
