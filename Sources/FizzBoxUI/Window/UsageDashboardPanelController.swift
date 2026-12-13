import AppKit
import FizzBoxCore
import Observation
import SwiftUI

@MainActor
@Observable
private final class UsagePanelPinState {
    var isPinned = false
}

private struct UsageDashboardPanelRootView: View {
    let store: FizzBoxStore
    let pinState: UsagePanelPinState
    let panelSize: NSSize
    let onTogglePin: () -> Void
    let onClose: () -> Void

    private static let cornerRadius: CGFloat = 20

    private var shape: RoundedRectangle {
        RoundedRectangle(cornerRadius: Self.cornerRadius, style: .continuous)
    }

    var body: some View {
        ZStack {
            NativeGlassPopoverBackdrop(
                isLiveInteractive: true,
                translucentGradient: true
            )

            UsageDashboardView(
                store: store,
                now: Date(),
                isLiveInteractive: true,
                showBackToControls: false,
                isPinned: pinState.isPinned,
                onTogglePin: onTogglePin,
                onClose: onClose
            )
        }
        .frame(width: panelSize.width, height: panelSize.height)
        .clipShape(shape)
        .overlay(
            shape.stroke(
                LinearGradient(
                    colors: [
                        Color.white.opacity(0.24),
                        Color.white.opacity(0.08),
                        Color.white.opacity(0.18)
                    ],
                    startPoint: .top,
                    endPoint: .bottom
                ),
                lineWidth: 1.0
            )
        )
    }
}

@MainActor
public final class UsageDashboardPanelController {
    private let store: FizzBoxStore
    private var panel: UsagePanel?
    private var hostingView: NSHostingView<AnyView>?
    private let pinState = UsagePanelPinState()
    nonisolated private let cleanupToken = UsagePanelCleanupToken()

    private static let panelSize = NSSize(width: 436, height: 676)

    public init(store: FizzBoxStore) {
        self.store = store
    }

    deinit {
        cleanupToken.cleanup()
    }

    public var isVisible: Bool {
        panel?.isVisible == true
    }

    public func toggle(relativeTo anchorFrame: NSRect?) {
        if panel?.isVisible == true {
            hide()
        } else {
            show(relativeTo: anchorFrame)
        }
    }

    public func show(relativeTo anchorFrame: NSRect?) {
        setupPanelIfNeeded()
        guard let panel else { return }
        panel.setFrameOrigin(
            clampedOrigin(
                for: origin(relativeTo: anchorFrame),
                anchorFrame: anchorFrame
            )
        )
        panel.orderFrontRegardless()
        installMonitors()
    }

    public func hide() {
        panel?.orderOut(nil)
        removeMonitors()
    }

    public func tearDown() {
        removeMonitors()
        cleanupToken.cleanup()
        panel?.close()
        panel = nil
        hostingView = nil
    }

    private func setupPanelIfNeeded() {
        guard panel == nil else { return }

        let frame = NSRect(origin: .zero, size: Self.panelSize)
        let created = UsagePanel(
            contentRect: frame,
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        created.isFloatingPanel = true
        created.isOpaque = false
        created.backgroundColor = .clear
        created.hasShadow = true
        created.hidesOnDeactivate = false
        created.isReleasedWhenClosed = false
        created.becomesKeyOnlyIfNeeded = true
        created.animationBehavior = .utilityWindow
        created.level = .floating
        created.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        created.isMovableByWindowBackground = false

        let host = NSHostingView(
            rootView: AnyView(
                UsageDashboardPanelRootView(
                    store: store,
                    pinState: pinState,
                    panelSize: Self.panelSize,
                    onTogglePin: { [weak self] in self?.togglePin() },
                    onClose: { [weak self] in self?.hide() }
                )
            )
        )
        host.frame = NSRect(origin: .zero, size: Self.panelSize)
        host.autoresizingMask = [.width, .height]
        created.contentView = host

        self.panel = created
        self.hostingView = host
    }

    private func togglePin() {
        pinState.isPinned.toggle()
        if pinState.isPinned {
            removeMonitors()
        } else {
            installMonitors()
        }
    }

    private func origin(relativeTo anchorFrame: NSRect?) -> NSPoint {
        let visible = visibleFrame(for: anchorFrame)
        guard let anchor = anchorFrame else {
            return NSPoint(
                x: visible.midX - Self.panelSize.width * 0.5,
                y: visible.midY - Self.panelSize.height * 0.5
            )
        }

        let gap: CGFloat = 12
        let above = NSPoint(
            x: anchor.midX - Self.panelSize.width * 0.5,
            y: anchor.maxY + gap
        )
        if above.y + Self.panelSize.height <= visible.maxY {
            return above
        }

        let below = NSPoint(
            x: anchor.midX - Self.panelSize.width * 0.5,
            y: anchor.minY - Self.panelSize.height - gap
        )
        if below.y >= visible.minY {
            return below
        }

        let right = NSPoint(
            x: anchor.maxX + gap,
            y: anchor.midY - Self.panelSize.height * 0.5
        )
        if right.x + Self.panelSize.width <= visible.maxX {
            return right
        }

        return NSPoint(
            x: anchor.minX - Self.panelSize.width - gap,
            y: anchor.midY - Self.panelSize.height * 0.5
        )
    }

    private func visibleFrame(for anchorFrame: NSRect?) -> NSRect {
        if let anchorFrame,
           let screen = NSScreen.screens.first(where: { $0.frame.intersects(anchorFrame) }) {
            return screen.visibleFrame
        }
        return (NSScreen.main ?? NSScreen.screens.first)?.visibleFrame
            ?? NSRect(x: 0, y: 0, width: 1440, height: 900)
    }

    private func clampedOrigin(for origin: NSPoint, anchorFrame: NSRect?) -> NSPoint {
        let visible = visibleFrame(for: anchorFrame)
        let margin: CGFloat = 10
        let minX = visible.minX + margin
        let maxX = max(minX, visible.maxX - Self.panelSize.width - margin)
        let minY = visible.minY + margin
        let maxY = max(minY, visible.maxY - Self.panelSize.height - margin)
        return NSPoint(
            x: min(max(origin.x, minX), maxX),
            y: min(max(origin.y, minY), maxY)
        )
    }

    private func installMonitors() {
        guard panel != nil, !pinState.isPinned else {
            removeMonitors()
            return
        }
        removeMonitors()

        let local = NSEvent.addLocalMonitorForEvents(
            matching: [.leftMouseDown, .rightMouseDown]
        ) { [weak self] event in
            guard let self else { return event }
            if event.window !== self.panel {
                if self.panel?.frame.contains(NSEvent.mouseLocation) == true {
                    return event
                }
                self.hide()
            }
            return event
        }

        let global = NSEvent.addGlobalMonitorForEvents(
            matching: [.leftMouseDown, .rightMouseDown]
        ) { [weak self] _ in
            Task { @MainActor in
                self?.hide()
            }
        }

        cleanupToken.setLocalMonitor(local)
        cleanupToken.setGlobalMonitor(global)
    }

    private func removeMonitors() {
        cleanupToken.setLocalMonitor(nil)
        cleanupToken.setGlobalMonitor(nil)
    }
}

private final class UsagePanel: NSPanel {
    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { false }
}

private final class UsagePanelCleanupToken: @unchecked Sendable {
    private let lock = NSLock()
    nonisolated(unsafe) private var localMonitor: Any?
    nonisolated(unsafe) private var globalMonitor: Any?

    func setLocalMonitor(_ monitor: Any?) {
        lock.lock()
        let previous = localMonitor
        localMonitor = monitor
        lock.unlock()
        Self.remove(previous)
    }

    func setGlobalMonitor(_ monitor: Any?) {
        lock.lock()
        let previous = globalMonitor
        globalMonitor = monitor
        lock.unlock()
        Self.remove(previous)
    }

    func cleanup() {
        lock.lock()
        let local = localMonitor
        let global = globalMonitor
        localMonitor = nil
        globalMonitor = nil
        lock.unlock()
        Self.remove(local)
        Self.remove(global)
    }

    private static func remove(_ monitor: Any?) {
        guard let monitor else { return }
        if Thread.isMainThread {
            NSEvent.removeMonitor(monitor)
        } else {
            let reference = UsageMonitorReference(monitor)
            DispatchQueue.main.async {
                NSEvent.removeMonitor(reference.monitor)
            }
        }
    }
}

private final class UsageMonitorReference: @unchecked Sendable {
    let monitor: Any

    init(_ monitor: Any) {
        self.monitor = monitor
    }
}
