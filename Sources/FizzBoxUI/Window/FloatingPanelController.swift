import AppKit
import CoreGraphics
import FizzBoxCore
import Observation
import SwiftUI

@MainActor
public final class FloatingPanelController {
    public let store: FizzBoxStore
    public var onToggleUsageDashboard: (() -> Void)?

    private let shadowPadding: CGFloat = 18
    private let originDefaultsKey = "FizzBox.CubeVisualOrigin"
    private let snapThreshold: CGFloat = 24
    private let edgeMargin: CGFloat = 10

    private var panel: CubePanel?
    private var hostingView: NSHostingView<FizzBoxCubeView>?
    private var observationTask: Task<Void, Never>?
    private var autoRotateTask: Task<Void, Never>?

    private var isPointerDownInPanel = false
    private var isDraggingPanel = false
    private var dragStartMouseLocation: NSPoint = .zero
    private var dragStartPanelOrigin: NSPoint = .zero
    private var lastSizePreset: CubeSizePreset
    private var hasInstalledNotifications = false
    nonisolated private let cleanupToken = PanelCleanupToken()

    public init(store: FizzBoxStore) {
        self.store = store
        self.lastSizePreset = store.preferences.sizePreset
        setupPanelIfNeeded()
        installNotifications()
        startObservingStore()
        startAutoRotateLoop()
    }

    deinit {
        cleanupToken.cleanup()
    }

    public func show() {
        setupPanelIfNeeded()
        installNotifications()
        if observationTask == nil {
            startObservingStore()
        }
        if autoRotateTask == nil {
            startAutoRotateLoop()
        }
        store.isCubeVisible = true
        applyPreferencesToPanel()
        panel?.orderFrontRegardless()
    }

    public func hide() {
        store.isCubeVisible = false
        panel?.orderOut(nil)
    }

    public func toggle() {
        if panel?.isVisible == true && store.isCubeVisible {
            hide()
        } else {
            show()
        }
    }

    public func snapToBottomCenter() {
        setupPanelIfNeeded()
        guard let panel else { return }
        let preset = store.preferences.sizePreset
        let bottomPad = bottomPadding(for: preset)
        let dockClearance = dockBottomClearance(for: preset)
        let screenFrame = (panel.screen ?? NSScreen.main ?? NSScreen.screens.first)?.visibleFrame
            ?? NSRect(x: 0, y: 0, width: 1440, height: 900)
        let cubeSide = preset.sideLength
        let visualOrigin = NSPoint(
            x: (screenFrame.midX - cubeSide * 0.5).rounded(),
            y: (screenFrame.minY + dockClearance).rounded()
        )
        let panelOrigin = NSPoint(
            x: visualOrigin.x - shadowPadding,
            y: visualOrigin.y - bottomPad
        )
        panel.setFrameOrigin(panelOrigin)
        saveVisualOrigin(visualOrigin)
    }

    public func tearDown() {
        observationTask?.cancel()
        observationTask = nil
        autoRotateTask?.cancel()
        autoRotateTask = nil
        cleanupToken.cleanup()
        hasInstalledNotifications = false
        panel?.close()
        panel = nil
        hostingView = nil
    }

    var currentWindowLevel: NSWindow.Level? {
        panel?.level
    }

    public var currentPanelFrame: NSRect? {
        panel?.frame
    }

    private func setupPanelIfNeeded() {
        guard panel == nil else { return }

        let preset = store.preferences.sizePreset
        let initialPanelSize = FizzBoxCubeView.panelSize(
            for: preset,
            shadowPadding: shadowPadding,
            includeDock: true
        )
        let bottomPad = bottomPadding(for: preset)
        let rawVisualOrigin = loadSavedVisualOrigin() ?? defaultBottomCenterVisualOrigin()
        let proposedOrigin = NSPoint(
            x: rawVisualOrigin.x - shadowPadding,
            y: rawVisualOrigin.y - bottomPad
        )
        let clampedOrigin = snappedPanelOrigin(
            forProposedPanelOrigin: proposedOrigin,
            preset: preset
        )
        let initialFrame = NSRect(
            origin: clampedOrigin,
            size: initialPanelSize
        )

        let createdPanel = CubePanel(
            contentRect: initialFrame,
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        createdPanel.isFloatingPanel = true
        createdPanel.isOpaque = false
        createdPanel.backgroundColor = .clear
        createdPanel.hasShadow = false
        createdPanel.hidesOnDeactivate = false
        createdPanel.isReleasedWhenClosed = false
        createdPanel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        createdPanel.isMovableByWindowBackground = false

        let rootView = FizzBoxCubeView(
            store: store,
            isInteractive: true,
            shadowPadding: shadowPadding,
            onToggleUsageDashboard: { [weak self] in
                self?.onToggleUsageDashboard?()
            }
        )
        let host = NSHostingView(rootView: rootView)
        host.frame = NSRect(origin: .zero, size: initialFrame.size)
        host.autoresizingMask = [.width, .height]
        createdPanel.contentView = host

        self.panel = createdPanel
        self.hostingView = host

        applyPreferencesToPanel()
        installDragEventMonitor()

        if store.isCubeVisible {
            createdPanel.orderFrontRegardless()
        }
    }

    private func applyPreferencesToPanel() {
        guard let panel else { return }

        switch store.preferences.windowLevel {
        case .floating:
            panel.level = .floating
        case .desktop:
            panel.level = NSWindow.Level(rawValue: Int(CGWindowLevelForKey(.desktopIconWindow)))
        }

        let targetPreset = store.preferences.sizePreset
        let targetPanelSize = FizzBoxCubeView.panelSize(
            for: targetPreset,
            shadowPadding: shadowPadding,
            includeDock: true
        )
        let oldBottomPad = bottomPadding(for: lastSizePreset)
        let newBottomPad = bottomPadding(for: targetPreset)
        let currentFrame = panel.frame
        if abs(currentFrame.width - targetPanelSize.width) > 0.5
            || abs(currentFrame.height - targetPanelSize.height) > 0.5 {
            let oldVisualCenterX = currentFrame.midX
            let oldVisualMinY = currentFrame.minY + oldBottomPad
            let newVisualWidth = targetPreset.sideLength

            var nextFrame = NSRect(
                x: (oldVisualCenterX - newVisualWidth * 0.5 - shadowPadding).rounded(),
                y: (oldVisualMinY - newBottomPad).rounded(),
                width: targetPanelSize.width,
                height: targetPanelSize.height
            )
            nextFrame.origin = snappedPanelOrigin(
                forProposedPanelOrigin: nextFrame.origin,
                preset: targetPreset
            )
            panel.setFrame(nextFrame, display: true, animate: lastSizePreset != targetPreset)
            lastSizePreset = targetPreset
            saveVisualOrigin(
                NSPoint(
                    x: nextFrame.origin.x + shadowPadding,
                    y: nextFrame.origin.y + newBottomPad
                )
            )
        }

        if store.isCubeVisible {
            if !panel.isVisible {
                panel.orderFrontRegardless()
            }
        } else {
            if panel.isVisible {
                panel.orderOut(nil)
            }
        }
    }

    private func startObservingStore() {
        observationTask?.cancel()
        observationTask = Task { [weak self] in
            while !Task.isCancelled {
                guard let self else { return }
                let gate = ObservationResumeGate()
                await withTaskCancellationHandler {
                    await withCheckedContinuation { continuation in
                        gate.install(continuation)
                        withObservationTracking {
                            _ = self.store.preferences.windowLevel
                            _ = self.store.preferences.sizePreset
                            _ = self.store.isCubeVisible
                        } onChange: {
                            gate.resume()
                        }
                    }
                } onCancel: {
                    gate.resume()
                }
                if Task.isCancelled { break }
                self.applyPreferencesToPanel()
            }
        }
        if let observationTask {
            cleanupToken.setObservationCancel { observationTask.cancel() }
        }
    }

    private func startAutoRotateLoop() {
        autoRotateTask?.cancel()
        autoRotateTask = Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(9))
                guard let self, !Task.isCancelled else { return }
                guard self.store.preferences.autoRotateSessions,
                      self.store.snapshot.sessions.count > 1,
                      !self.isDraggingPanel,
                      self.store.isCubeVisible,
                      self.store.isDisplayAwake,
                      !(self.store.snapshot.activeSession?.status.isUrgent ?? false) else {
                    continue
                }
                self.store.selectNextSession()
            }
        }
        if let autoRotateTask {
            cleanupToken.setAutoRotateCancel { autoRotateTask.cancel() }
        }
    }

    private func installDragEventMonitor() {
        let monitor = NSEvent.addLocalMonitorForEvents(
            matching: [.leftMouseDown, .leftMouseDragged, .leftMouseUp]
        ) { [weak self] event in
            guard let self, let panel = self.panel, event.window === panel else {
                return event
            }
            return self.handlePanelMouseEvent(event, panel: panel)
        }
        cleanupToken.setEventMonitor(monitor)
    }

    private func installNotifications() {
        guard !hasInstalledNotifications else { return }
        hasInstalledNotifications = true

        observe(NotificationCenter.default, name: NSApplication.didChangeScreenParametersNotification) { [weak self] in
            self?.reclampPanelToVisibleDisplay()
        }
        observe(NotificationCenter.default, name: NSApplication.didResignActiveNotification) { [weak self] in
            self?.isPointerDownInPanel = false
            self?.isDraggingPanel = false
        }
        observe(NSWorkspace.shared.notificationCenter, name: NSWorkspace.screensDidSleepNotification) { [weak self] in
            self?.store.isDisplayAwake = false
        }
        observe(NSWorkspace.shared.notificationCenter, name: NSWorkspace.screensDidWakeNotification) { [weak self] in
            self?.store.isDisplayAwake = true
            self?.reclampPanelToVisibleDisplay()
        }
    }

    private func observe(
        _ center: NotificationCenter,
        name: Notification.Name,
        handler: @escaping @MainActor () -> Void
    ) {
        let token = center.addObserver(forName: name, object: nil, queue: .main) { _ in
            Task { @MainActor in
                handler()
            }
        }
        cleanupToken.addObserver(center, token: token)
    }

    private func reclampPanelToVisibleDisplay() {
        guard let panel else { return }
        let preset = store.preferences.sizePreset
        let clamped = snappedPanelOrigin(
            forProposedPanelOrigin: panel.frame.origin,
            preset: preset
        )
        guard clamped != panel.frame.origin else { return }
        panel.setFrameOrigin(clamped)
        saveVisualOrigin(
            NSPoint(
                x: clamped.x + shadowPadding,
                y: clamped.y + bottomPadding(for: preset)
            )
        )
    }

    private func handlePanelMouseEvent(_ event: NSEvent, panel: NSPanel) -> NSEvent? {
        switch event.type {
        case .leftMouseDown:
            isPointerDownInPanel = true
            isDraggingPanel = false
            dragStartMouseLocation = NSEvent.mouseLocation
            dragStartPanelOrigin = panel.frame.origin
            return event

        case .leftMouseDragged:
            guard isPointerDownInPanel else { return event }
            let current = NSEvent.mouseLocation
            let dx = current.x - dragStartMouseLocation.x
            let dy = current.y - dragStartMouseLocation.y
            if !isDraggingPanel && hypot(dx, dy) > 4.0 {
                isDraggingPanel = true
            }
            if isDraggingPanel {
                let proposedOrigin = NSPoint(
                    x: dragStartPanelOrigin.x + dx,
                    y: dragStartPanelOrigin.y + dy
                )
                panel.setFrameOrigin(proposedOrigin)
                return nil
            }
            return event

        case .leftMouseUp:
            defer {
                isPointerDownInPanel = false
                isDraggingPanel = false
            }
            if isDraggingPanel {
                let preset = store.preferences.sizePreset
                let bottomPad = bottomPadding(for: preset)
                let snappedOrigin = snappedPanelOrigin(
                    forProposedPanelOrigin: panel.frame.origin,
                    preset: preset
                )
                NSAnimationContext.runAnimationGroup { ctx in
                    ctx.duration = 0.14
                    ctx.timingFunction = CAMediaTimingFunction(name: .easeOut)
                    panel.animator().setFrameOrigin(snappedOrigin)
                }
                saveVisualOrigin(
                    NSPoint(
                        x: snappedOrigin.x + shadowPadding,
                        y: snappedOrigin.y + bottomPad
                    )
                )
                return nil
            }
            return event

        default:
            return event
        }
    }

    private func bottomPadding(for preset: CubeSizePreset) -> CGFloat {
        FizzBoxCubeView.dockBottomPadding(for: preset, shadowPadding: shadowPadding)
    }

    private func dockBottomClearance(for preset: CubeSizePreset) -> CGFloat {
        max(edgeMargin, bottomPadding(for: preset) - 2)
    }

    private func snappedPanelOrigin(forProposedPanelOrigin panelOrigin: NSPoint, preset: CubeSizePreset) -> NSPoint {
        let side = preset.sideLength
        let bottomPad = bottomPadding(for: preset)
        let dockClearance = dockBottomClearance(for: preset)
        let screens = NSScreen.screens
        let proposedCenter = NSPoint(
            x: panelOrigin.x + shadowPadding + side * 0.5,
            y: panelOrigin.y + bottomPad + side * 0.5
        )
        let targetScreen = screens.first(where: { $0.frame.contains(proposedCenter) })
            ?? panel?.screen
            ?? NSScreen.main
            ?? screens.first
        guard let visible = targetScreen?.visibleFrame else {
            return panelOrigin
        }

        var visualOrigin = NSPoint(
            x: panelOrigin.x + shadowPadding,
            y: panelOrigin.y + bottomPad
        )

        let minX = visible.minX + edgeMargin
        let maxX = max(minX, visible.maxX - side - edgeMargin)
        let minY = visible.minY + dockClearance
        let maxY = max(minY, visible.maxY - side - edgeMargin)

        visualOrigin.x = min(max(visualOrigin.x, minX), maxX)
        visualOrigin.y = min(max(visualOrigin.y, minY), maxY)

        if store.preferences.snapToScreenEdges {
            let bottomCenterX = visible.midX - side * 0.5
            let bottomMountY = minY
            if abs(visualOrigin.x - bottomCenterX) <= snapThreshold &&
               abs(visualOrigin.y - bottomMountY) <= snapThreshold + 10 {
                visualOrigin.x = bottomCenterX
                visualOrigin.y = bottomMountY
            } else {
                if abs(visualOrigin.x - minX) <= snapThreshold {
                    visualOrigin.x = minX
                } else if abs(visualOrigin.x - maxX) <= snapThreshold {
                    visualOrigin.x = maxX
                }

                if abs(visualOrigin.y - minY) <= snapThreshold {
                    visualOrigin.y = minY
                } else if abs(visualOrigin.y - maxY) <= snapThreshold {
                    visualOrigin.y = maxY
                }
            }
        }

        return NSPoint(
            x: (visualOrigin.x - shadowPadding).rounded(),
            y: (visualOrigin.y - bottomPad).rounded()
        )
    }

    private func defaultBottomCenterVisualOrigin() -> NSPoint {
        let visible = (NSScreen.main ?? NSScreen.screens.first)?.visibleFrame
            ?? NSRect(x: 0, y: 0, width: 1440, height: 900)
        let preset = store.preferences.sizePreset
        let side = preset.sideLength
        return NSPoint(
            x: (visible.midX - side * 0.5).rounded(),
            y: (visible.minY + dockBottomClearance(for: preset)).rounded()
        )
    }

    private func saveVisualOrigin(_ origin: NSPoint) {
        UserDefaults.standard.set([Double(origin.x), Double(origin.y)], forKey: originDefaultsKey)
    }

    private func loadSavedVisualOrigin() -> NSPoint? {
        guard let coords = UserDefaults.standard.array(forKey: originDefaultsKey) as? [Double],
              coords.count == 2 else {
            return nil
        }
        let point = NSPoint(x: coords[0], y: coords[1])
        let side = store.preferences.sizePreset.sideLength
        let center = NSPoint(x: point.x + side * 0.5, y: point.y + side * 0.5)
        let onConnectedScreen = NSScreen.screens.contains { $0.visibleFrame.insetBy(dx: -40, dy: -40).contains(center) }
        return onConnectedScreen ? point : nil
    }
}

private final class CubePanel: NSPanel {
    override var canBecomeKey: Bool { false }
    override var canBecomeMain: Bool { false }
}

private final class ObservationResumeGate: @unchecked Sendable {
    private let lock = NSLock()
    private var continuation: CheckedContinuation<Void, Never>?
    private var isFinished = false

    func install(_ continuation: CheckedContinuation<Void, Never>) {
        lock.lock()
        if isFinished {
            lock.unlock()
            continuation.resume()
            return
        }
        self.continuation = continuation
        lock.unlock()
    }

    func resume() {
        lock.lock()
        guard !isFinished else {
            lock.unlock()
            return
        }
        isFinished = true
        let pending = continuation
        continuation = nil
        lock.unlock()
        pending?.resume()
    }
}

private final class PanelCleanupToken: @unchecked Sendable {
    private let lock = NSLock()
    private var observerTokens: [(NotificationCenter, NSObjectProtocol)] = []
    private var observationCancel: (() -> Void)?
    private var autoRotateCancel: (() -> Void)?
    nonisolated(unsafe) private var eventMonitor: Any?

    func addObserver(_ center: NotificationCenter, token: NSObjectProtocol) {
        lock.lock()
        observerTokens.append((center, token))
        lock.unlock()
    }

    func setObservationCancel(_ cancel: @escaping () -> Void) {
        lock.lock()
        let previous = observationCancel
        observationCancel = cancel
        lock.unlock()
        previous?()
    }

    func setAutoRotateCancel(_ cancel: @escaping () -> Void) {
        lock.lock()
        let previous = autoRotateCancel
        autoRotateCancel = cancel
        lock.unlock()
        previous?()
    }

    func setEventMonitor(_ monitor: Any?) {
        lock.lock()
        let previous = eventMonitor
        eventMonitor = monitor
        lock.unlock()
        Self.removeMonitor(previous)
    }

    func cleanup() {
        lock.lock()
        let observers = observerTokens
        let observation = observationCancel
        let autoRotate = autoRotateCancel
        let monitor = eventMonitor
        observerTokens.removeAll()
        observationCancel = nil
        autoRotateCancel = nil
        eventMonitor = nil
        lock.unlock()
        for (center, token) in observers {
            center.removeObserver(token)
        }
        observation?()
        autoRotate?()
        Self.removeMonitor(monitor)
    }

    private static func removeMonitor(_ monitor: Any?) {
        guard let monitor else { return }
        if Thread.isMainThread {
            NSEvent.removeMonitor(monitor)
        } else {
            let reference = MonitorReference(monitor)
            DispatchQueue.main.async {
                NSEvent.removeMonitor(reference.monitor)
            }
        }
    }
}

private final class MonitorReference: @unchecked Sendable {
    let monitor: Any

    init(_ monitor: Any) {
        self.monitor = monitor
    }
}
