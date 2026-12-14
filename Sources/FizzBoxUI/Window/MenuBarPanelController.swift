import AppKit
import FizzBoxCore
import Observation
import SwiftUI

public enum MenuBarPanelFrame {
    public static let panelWidth: CGFloat = 432
    public static let minimumHeight: CGFloat = 240
    public static let horizontalMargin: CGFloat = 8
    public static let bottomMargin: CGFloat = 8
    public static let menuBarInset: CGFloat = 4
    public static let statusGap: CGFloat = 6

    public static func topY(visibleFrame: NSRect, statusButtonWindowFrame: NSRect?) -> CGFloat {
        min(
            visibleFrame.maxY - menuBarInset,
            (statusButtonWindowFrame?.minY ?? visibleFrame.maxY) - statusGap
        )
    }

    public static func height(
        visibleFrame: NSRect,
        topY: CGFloat,
        contentHeight: CGFloat
    ) -> CGFloat {
        let requested = max(minimumHeight, ceil(contentHeight))
        let available = max(minimumHeight, topY - visibleFrame.minY - bottomMargin)
        return min(requested, available)
    }

    public static func originX(visibleFrame: NSRect, statusButtonWindowFrame: NSRect?) -> CGFloat {
        let center = statusButtonWindowFrame?.midX ?? visibleFrame.midX
        let minX = visibleFrame.minX + horizontalMargin
        let maxX = max(minX, visibleFrame.maxX - panelWidth - horizontalMargin)
        return min(max(center - panelWidth * 0.5, minX), maxX)
    }

    public static func frame(
        visibleFrame: NSRect,
        statusButtonWindowFrame: NSRect?,
        contentHeight: CGFloat
    ) -> NSRect {
        let top = topY(visibleFrame: visibleFrame, statusButtonWindowFrame: statusButtonWindowFrame)
        let height = height(visibleFrame: visibleFrame, topY: top, contentHeight: contentHeight)
        return NSRect(
            x: originX(visibleFrame: visibleFrame, statusButtonWindowFrame: statusButtonWindowFrame),
            y: top - height,
            width: panelWidth,
            height: height
        )
    }
}

private struct MenuBarPanelRootView: View {
    let store: FizzBoxStore
    let onToggleCube: () -> Void
    let onSnapToBottomCenter: () -> Void
    let onHeightChange: (CGFloat) -> Void

    @State private var tab: PopoverTab = .usage

    private var strings: AppStrings {
        AppStrings(store.preferences.language)
    }

    private var accent: Color? {
        if store.snapshot.needsAttentionCount > 0 {
            return GlancePalette.yourTurnCoral
        }
        return store.snapshot.activeSession?.status.accentColor
    }

    private var shape: RoundedRectangle {
        RoundedRectangle(cornerRadius: 20, style: .continuous)
    }

    var body: some View {
        VStack(spacing: 0) {
            MenuBarPopoverView(
                store: store,
                onToggleCube: onToggleCube,
                onSnapToBottomCenter: onSnapToBottomCenter,
                usesOwnBackdrop: false,
                initialTab: tab,
                onTabChange: { tab = $0 }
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

            footer
        }
        .frame(width: MenuBarPanelFrame.panelWidth)
        .fixedSize(horizontal: false, vertical: true)
        .onGeometryChange(for: CGFloat.self) { proxy in
            proxy.size.height
        } action: { height in
            onHeightChange(height)
        }
        .background {
            NativeGlassPopoverBackdrop(
                statusAccent: accent,
                isLiveInteractive: true,
                translucentGradient: tab == .usage,
                cornerRadius: 20,
                showsBorder: true,
                glassStyle: store.preferences.panelGlassStyle
            )
        }
        .clipShape(shape)
        .environment(\.appFontStyle, store.preferences.fontStyle)
        .preferredColorScheme(.dark)
    }

    private var footer: some View {
        let s = strings
        return HStack {
            Text(s.portLabel(store.snapshot.serverPort))
                .font(AppFontRegistry.font(size: 10.5, weight: .medium, style: store.preferences.fontStyle, monospacedDigits: true))
                .foregroundStyle(Color.white.opacity(0.82))
                .shadow(color: .black.opacity(0.45), radius: 1.5, x: 0, y: 0.5)

            Spacer()

            updatePill

            Button {
                NSApp.terminate(nil)
            } label: {
                NativeGlassChip(cornerRadius: 9) {
                    Text(s.quitApp)
                        .font(AppFontRegistry.font(size: 11, weight: .semibold, style: store.preferences.fontStyle))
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

    @ViewBuilder
    private var updatePill: some View {
        let s = strings
        switch store.updateState {
        case .available(_, let latest):
            Button {
                NSWorkspace.shared.open(latest.releaseURL)
            } label: {
                HStack(spacing: 4) {
                    Circle()
                        .fill(Color(hex: 0x22D867))
                        .frame(width: 5, height: 5)
                    Text(s.updateAvailableLabel(version: latest.version))
                    Image(systemName: "arrow.up.right")
                        .font(.system(size: 8, weight: .bold))
                }
                .font(AppFontRegistry.font(size: 10.5, weight: .semibold, style: store.preferences.fontStyle))
                .foregroundStyle(Color(hex: 0x22D867))
                .padding(.horizontal, 9)
                .padding(.vertical, 5)
                .background(Capsule().fill(Color(hex: 0x22D867).opacity(0.16)))
                .overlay(Capsule().stroke(Color(hex: 0x22D867).opacity(0.50), lineWidth: 0.75))
            }
            .buttonStyle(.plain)
            .help(s.updateAvailableHelp(version: latest.version))
        case .checking:
            updateCapsule(action: {}, help: s.checkUpdateHelp) {
                Text(s.checkingUpdateLabel)
            }
            .allowsHitTesting(false)
        case .upToDate(let version):
            updateCapsule(action: { store.checkForUpdates(force: true) }, help: s.checkUpdateHelp) {
                HStack(spacing: 4) {
                    Image(systemName: "checkmark")
                        .font(.system(size: 8.5, weight: .bold))
                        .foregroundStyle(Color(hex: 0x22D867))
                    Text(s.upToDateLabel(version: version))
                }
            }
        case .idle(let version):
            updateCapsule(action: { store.checkForUpdates(force: true) }, help: s.checkUpdateHelp) {
                Text(s.checkUpdateLabel(version: version))
            }
        case .failed:
            updateCapsule(action: { store.checkForUpdates(force: true) }, help: s.checkUpdateHelp) {
                Text(s.retryUpdateLabel)
            }
        }
    }

    private func updateCapsule<Content: View>(
        action: @escaping () -> Void,
        help: String,
        @ViewBuilder content: () -> Content
    ) -> some View {
        Button(action: action) {
            content()
                .font(AppFontRegistry.font(size: 10.5, weight: .semibold, style: store.preferences.fontStyle))
                .foregroundStyle(Color.white.opacity(0.78))
                .padding(.horizontal, 9)
                .padding(.vertical, 5)
                .background(Capsule().fill(Color.white.opacity(0.055)))
                .overlay(Capsule().stroke(Color.white.opacity(0.10), lineWidth: 0.75))
        }
        .buttonStyle(.plain)
        .help(help)
    }
}

@MainActor
public final class MenuBarPanelController {
    public var onToggleCube: (() -> Void)?
    public var onSnapToBottomCenter: (() -> Void)?

    private let store: FizzBoxStore
    private var statusItem: NSStatusItem?
    private var panel: MenuBarPopoverPanel?
    private var hostingView: NSHostingView<AnyView>?
    private var observationTask: Task<Void, Never>?
    private var contentHeight: CGFloat = 0
    nonisolated private let cleanupToken = MenuBarPanelCleanupToken()

    private static let alertIcon = makeIcon(tint: NSColor(GlancePalette.yourTurnCoral))
    private static let templateIcon = makeIcon()

    public init(store: FizzBoxStore) {
        self.store = store
    }

    deinit {
        cleanupToken.cleanup()
    }

    public var isVisible: Bool {
        panel?.isVisible == true
    }

    public func start() {
        setupStatusItemIfNeeded()
        refreshStatusItem()
        startObserving()
    }

    public func toggle() {
        if panel?.isVisible == true {
            hide()
        } else {
            show()
        }
    }

    public func show() {
        setupPanelIfNeeded()
        guard let panel else { return }
        if contentHeight < 1, let host = hostingView {
            host.layoutSubtreeIfNeeded()
            let fitted = host.fittingSize.height
            if fitted > 80 {
                contentHeight = fitted
            }
        }
        layoutPanel(animate: false)
        panel.makeKeyAndOrderFront(nil)
        installMonitors()
    }

    public func hide() {
        panel?.orderOut(nil)
        removeMonitors()
    }

    public func tearDown() {
        observationTask?.cancel()
        observationTask = nil
        removeMonitors()
        cleanupToken.cleanup()
        panel?.close()
        panel = nil
        hostingView = nil
        if let statusItem {
            NSStatusBar.system.removeStatusItem(statusItem)
        }
        statusItem = nil
        contentHeight = 0
    }

    private func setupStatusItemIfNeeded() {
        guard statusItem == nil else { return }
        let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        if let button = item.button {
            button.target = self
            button.action = #selector(statusItemPressed)
            button.sendAction(on: [.leftMouseDown, .rightMouseDown])
            button.imagePosition = .imageLeading
            button.imageScaling = .scaleProportionallyDown
        }
        statusItem = item
    }

    @objc private func statusItemPressed() {
        toggle()
    }

    private func refreshStatusItem() {
        guard let button = statusItem?.button else { return }
        let urgent = store.snapshot.needsAttentionCount
        let working = store.snapshot.workingCount
        let count = urgent > 0 ? urgent : working

        button.image = urgent > 0 ? Self.alertIcon : Self.templateIcon
        if count > 0 {
            let badgeWeight: NSFont.Weight = urgent > 0 ? .bold : .semibold
            button.attributedTitle = NSAttributedString(
                string: " \(count)",
                attributes: [
                    .font: NSFont.monospacedDigitSystemFont(ofSize: 11, weight: badgeWeight),
                    .foregroundColor: NSColor.labelColor
                ]
            )
        } else {
            button.attributedTitle = NSAttributedString(string: "")
        }

        let strings = AppStrings(store.preferences.language)
        button.setAccessibilityLabel(
            urgent > 0 ? strings.menuBarAttention(urgent) : strings.menuBarRunning(working)
        )
    }

    private func startObserving() {
        observationTask?.cancel()
        observationTask = Task { [weak self] in
            while !Task.isCancelled {
                guard let self else { return }
                let gate = MenuBarObservationGate()
                await withTaskCancellationHandler {
                    await withCheckedContinuation { continuation in
                        gate.install(continuation)
                        withObservationTracking {
                            _ = self.store.snapshot
                            _ = self.store.preferences.language
                        } onChange: {
                            gate.resume()
                        }
                    }
                } onCancel: {
                    gate.resume()
                }
                if Task.isCancelled { break }
                self.refreshStatusItem()
            }
        }
        if let observationTask {
            cleanupToken.setObservationCancel { observationTask.cancel() }
        }
    }

    private func setupPanelIfNeeded() {
        guard panel == nil else { return }

        let size = NSSize(width: MenuBarPanelFrame.panelWidth, height: MenuBarPanelFrame.minimumHeight)
        let created = MenuBarPopoverPanel(
            contentRect: NSRect(origin: .zero, size: size),
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        created.isOpaque = false
        created.backgroundColor = .clear
        created.hasShadow = false
        created.level = .statusBar
        created.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .transient]
        created.isMovableByWindowBackground = false
        created.hidesOnDeactivate = false
        created.isReleasedWhenClosed = false
        created.becomesKeyOnlyIfNeeded = false
        created.animationBehavior = .utilityWindow
        created.appearance = NSAppearance(named: .darkAqua)

        let host = NSHostingView(
            rootView: AnyView(
                MenuBarPanelRootView(
                    store: store,
                    onToggleCube: { [weak self] in self?.handleToggleCube() },
                    onSnapToBottomCenter: { [weak self] in self?.handleSnapToBottomCenter() },
                    onHeightChange: { [weak self] height in self?.updateContentHeight(height) }
                )
            )
        )
        host.frame = NSRect(origin: .zero, size: size)
        host.autoresizingMask = [.width, .height]
        created.contentView = host

        panel = created
        hostingView = host
    }

    private func handleToggleCube() {
        if let onToggleCube {
            onToggleCube()
        } else {
            store.isCubeVisible.toggle()
        }
    }

    private func handleSnapToBottomCenter() {
        onSnapToBottomCenter?()
    }

    private func updateContentHeight(_ height: CGFloat) {
        guard abs(contentHeight - height) > 0.5 else { return }
        contentHeight = height
        layoutPanel(animate: false)
    }

    private func layoutPanel(animate: Bool) {
        guard let panel else { return }
        let visible = visibleFrame()
        let frame = MenuBarPanelFrame.frame(
            visibleFrame: visible,
            statusButtonWindowFrame: statusButtonWindowFrame(),
            contentHeight: contentHeight
        )
        if frame != panel.frame {
            panel.setFrame(frame, display: true, animate: animate)
        }
        panel.invalidateShadow()
    }

    private func statusButtonWindowFrame() -> NSRect? {
        statusItem?.button?.window?.frame
    }

    private func visibleFrame() -> NSRect {
        if let screen = statusItem?.button?.window?.screen ?? panel?.screen ?? NSScreen.main {
            return screen.visibleFrame
        }
        return NSScreen.screens.first?.visibleFrame ?? NSRect(x: 0, y: 0, width: 1440, height: 900)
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

    private func installMonitors() {
        guard panel != nil else { return }
        removeMonitors()

        let local = NSEvent.addLocalMonitorForEvents(
            matching: [.leftMouseDown, .rightMouseDown]
        ) { [weak self] event in
            guard let self else { return event }
            if self.isStatusItemEvent(event) {
                return event
            }
            if let panel = self.panel, event.window === panel {
                return event
            }
            if let panel = self.panel, panel.frame.contains(NSEvent.mouseLocation) {
                return event
            }
            self.hide()
            return event
        }

        let global = NSEvent.addGlobalMonitorForEvents(
            matching: [.leftMouseDown, .rightMouseDown]
        ) { [weak self] _ in
            let location = NSEvent.mouseLocation
            Task { @MainActor in
                guard let self else { return }
                if self.statusButtonWindowFrame()?.contains(location) == true
                    || self.panel?.frame.contains(location) == true {
                    return
                }
                self.hide()
            }
        }

        let key = NSEvent.addLocalMonitorForEvents(matching: [.keyDown]) { [weak self] event in
            guard let self, event.keyCode == 53, self.panel?.isVisible == true else {
                return event
            }
            self.hide()
            return nil
        }

        cleanupToken.setLocalMouseMonitor(local)
        cleanupToken.setGlobalMouseMonitor(global)
        cleanupToken.setKeyMonitor(key)
    }

    private func removeMonitors() {
        cleanupToken.setLocalMouseMonitor(nil)
        cleanupToken.setGlobalMouseMonitor(nil)
        cleanupToken.setKeyMonitor(nil)
    }

    private func isStatusItemEvent(_ event: NSEvent) -> Bool {
        guard let window = statusItem?.button?.window else { return false }
        return event.window === window
    }
}

private final class MenuBarPopoverPanel: NSPanel {
    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { false }
}

private final class MenuBarObservationGate: @unchecked Sendable {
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

private final class MenuBarPanelCleanupToken: @unchecked Sendable {
    private let lock = NSLock()
    nonisolated(unsafe) private var localMouseMonitor: Any?
    nonisolated(unsafe) private var globalMouseMonitor: Any?
    nonisolated(unsafe) private var keyMonitor: Any?
    nonisolated(unsafe) private var observationCancel: (() -> Void)?

    func setLocalMouseMonitor(_ monitor: Any?) {
        lock.lock()
        let previous = localMouseMonitor
        localMouseMonitor = monitor
        lock.unlock()
        Self.remove(previous)
    }

    func setGlobalMouseMonitor(_ monitor: Any?) {
        lock.lock()
        let previous = globalMouseMonitor
        globalMouseMonitor = monitor
        lock.unlock()
        Self.remove(previous)
    }

    func setKeyMonitor(_ monitor: Any?) {
        lock.lock()
        let previous = keyMonitor
        keyMonitor = monitor
        lock.unlock()
        Self.remove(previous)
    }

    func setObservationCancel(_ cancel: (() -> Void)?) {
        lock.lock()
        let previous = observationCancel
        observationCancel = cancel
        lock.unlock()
        previous?()
    }

    func cleanup() {
        lock.lock()
        let local = localMouseMonitor
        let global = globalMouseMonitor
        let key = keyMonitor
        let cancel = observationCancel
        localMouseMonitor = nil
        globalMouseMonitor = nil
        keyMonitor = nil
        observationCancel = nil
        lock.unlock()
        cancel?()
        Self.remove(local)
        Self.remove(global)
        Self.remove(key)
    }

    private static func remove(_ monitor: Any?) {
        guard let monitor else { return }
        if Thread.isMainThread {
            NSEvent.removeMonitor(monitor)
        } else {
            let reference = MenuBarMonitorReference(monitor)
            DispatchQueue.main.async {
                NSEvent.removeMonitor(reference.monitor)
            }
        }
    }
}

private final class MenuBarMonitorReference: @unchecked Sendable {
    let monitor: Any

    init(_ monitor: Any) {
        self.monitor = monitor
    }
}
