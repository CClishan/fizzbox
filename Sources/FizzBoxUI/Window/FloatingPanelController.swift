import AppKit
import CoreGraphics
import FizzBoxCore
import Observation
import SwiftUI

/// Manages the floating 1:1 hardware cube NSPanel: borderless, transparent, draggable anywhere,
/// magnetic edge + bottom-center monitor mount snapping, live level & size updates, and persisted origin.
@MainActor
public final class FloatingPanelController {
    public let store: FizzBoxStore

    private let shadowPadding: CGFloat = 18
    private let originDefaultsKey = "FizzBox.CubeVisualOrigin"
    private let snapThreshold: CGFloat = 24
    private let edgeMargin: CGFloat = 10

    private var panel: CubePanel?
    private var hostingView: NSHostingView<FizzBoxCubeView>?
    private var observationTask: Task<Void, Never>?
    private var autoRotateTask: Task<Void, Never>?
    private var eventMonitor: Any?

    private var isPointerDownInPanel = false
    private var isDraggingPanel = false
    private var dragStartMouseLocation: NSPoint = .zero
    private var dragStartPanelOrigin: NSPoint = .zero
    private var lastSizePreset: CubeSizePreset

    public init(store: FizzBoxStore) {
        self.store = store
        self.lastSizePreset = store.preferences.sizePreset
        setupPanelIfNeeded()
        startObservingStore()
        startAutoRotateLoop()
    }

    public func show() {
        setupPanelIfNeeded()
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
        if let eventMonitor {
            NSEvent.removeMonitor(eventMonitor)
            self.eventMonitor = nil
        }
        panel?.close()
        panel = nil
        hostingView = nil
    }

    // MARK: - Panel Setup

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
            shadowPadding: shadowPadding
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

        // Window level
        switch store.preferences.windowLevel {
        case .floating:
            panel.level = .floating
        case .desktop:
            panel.level = NSWindow.Level(rawValue: Int(CGWindowLevelForKey(.desktopIconWindow)))
        }

        // Size resize keeping visual bottom-center anchor aligned cleanly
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

    // MARK: - Observation & Auto-Rotate

    private func startObservingStore() {
        observationTask?.cancel()
        observationTask = Task { [weak self] in
            while !Task.isCancelled {
                guard let self else { return }
                await withCheckedContinuation { continuation in
                    withObservationTracking {
                        _ = self.store.preferences.windowLevel
                        _ = self.store.preferences.sizePreset
                        _ = self.store.isCubeVisible
                    } onChange: {
                        continuation.resume()
                    }
                }
                if Task.isCancelled { break }
                self.applyPreferencesToPanel()
            }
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
                      !(self.store.snapshot.activeSession?.status.isUrgent ?? false) else {
                    continue
                }
                self.store.selectNextSession()
            }
        }
    }

    // MARK: - Dragging & Magnetic Snapping

    private func installDragEventMonitor() {
        if let eventMonitor {
            NSEvent.removeMonitor(eventMonitor)
        }
        eventMonitor = NSEvent.addLocalMonitorForEvents(
            matching: [.leftMouseDown, .leftMouseDragged, .leftMouseUp]
        ) { [weak self] event in
            guard let self, let panel = self.panel, event.window === panel else {
                return event
            }
            return self.handlePanelMouseEvent(event, panel: panel)
        }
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

        // Clamp within visibleFrame cleanly, leaving full room for below-cube hover dock
        let minX = visible.minX + edgeMargin
        let maxX = max(minX, visible.maxX - side - edgeMargin)
        let minY = visible.minY + dockClearance
        let maxY = max(minY, visible.maxY - side - edgeMargin)

        visualOrigin.x = min(max(visualOrigin.x, minX), maxX)
        visualOrigin.y = min(max(visualOrigin.y, minY), maxY)

        if store.preferences.snapToScreenEdges {
            // 1. Magnetic bottom-center monitor mount position
            let bottomCenterX = visible.midX - side * 0.5
            let bottomMountY = minY
            if abs(visualOrigin.x - bottomCenterX) <= snapThreshold &&
               abs(visualOrigin.y - bottomMountY) <= snapThreshold + 10 {
                visualOrigin.x = bottomCenterX
                visualOrigin.y = bottomMountY
            } else {
                // 2. Magnetic screen visibleFrame edges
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
        // Only restore if still on a connected display
        let onConnectedScreen = NSScreen.screens.contains { $0.visibleFrame.insetBy(dx: -40, dy: -40).contains(center) }
        return onConnectedScreen ? point : nil
    }
}

private final class CubePanel: NSPanel {
    override var canBecomeKey: Bool { false }
    override var canBecomeMain: Bool { false }
}
