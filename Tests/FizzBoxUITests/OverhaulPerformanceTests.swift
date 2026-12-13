import AppKit
import CoreGraphics
import FizzBoxCore
import Foundation
import SwiftUI
import Testing
@testable import FizzBoxUI

@Suite("Wave 2 optimization contracts")
@MainActor
struct OverhaulPerformanceTests {
    @Test func octopusProjectionThroughputBenchmark() throws {
        let library = OctopusMotionLibrary.shared
        let mesh = library.fullLOD
        let rig = OctopusPhysicsRig()
        let buffer = OctopusProjectionBuffer()
        let size = CGSize(width: 320, height: 320)
        let frames = 500
        var now = 1_000.0
        let clock = ContinuousClock()

        let elapsed = clock.measure {
            for _ in 0..<frames {
                now += 1.0 / 60.0
                let frame = rig.step(stateId: "working", gaze: nil, compact: false, now: now)
                let path = buffer.surfacePath(
                    library: library,
                    mesh: mesh,
                    pose: frame.pose,
                    expression: frame.expression,
                    canvasSize: size
                )
                #expect(!path.isEmpty)
            }
        }

        let milliseconds = Double(elapsed.components.attoseconds) / 1e15
            + Double(elapsed.components.seconds) * 1_000
        let perFrame = milliseconds / Double(frames)
        print(String(format: "octopus projection benchmark: %d frames in %.2f ms (%.3f ms/frame)",
                     frames, milliseconds, perFrame))
        #expect(milliseconds < 5_000, "500 frames exceeded 5s: \(milliseconds) ms")
    }

    @Test func dotMatrixSamplesEachCellOncePerDraw() throws {
        let columns = 22
        let rows = 20
        let counter = SampleCounter()
        let samples = DotMatrixCanvas.sampleGrid(columns: columns, rows: rows) { column, row in
            counter.record(column: column, row: row)
            return DotMatrixSample(color: .white, intensity: Double(column % 4) / 4.0, glow: 0.3)
        }

        #expect(samples.count == columns * rows)
        #expect(counter.counts.count == columns * rows)
        #expect(counter.counts.values.allSatisfy { $0 == 1 })

        let view = DotMatrixCanvas(columns: columns, rows: rows, isGlassBackdrop: true) { column, row in
            counter.record(column: column, row: row)
            return DotMatrixSample(color: .white, intensity: 0.5, glow: 0.4)
        }
        let renderer = ImageRenderer(content: view)
        renderer.scale = 1.0
        renderer.proposedSize = ProposedViewSize(width: 220, height: 200)
        _ = renderer.cgImage
        #expect(counter.counts.values.allSatisfy { $0 <= 2 })
    }

    @Test func pagerWindowKeepsActiveSessionVisible() {
        let sessions = (0..<7).map { index in
            AgentSession(
                id: "session-\(index)",
                agent: .codex,
                source: .codexLocal,
                status: index == 6 ? .yourTurn : .onIt,
                title: "Session \(index)"
            )
        }

        let lastWindow = GlanceCardView.visiblePagerSlice(sessions: sessions, activeID: "session-6")
        #expect(lastWindow.count == 5)
        #expect(lastWindow.contains { $0.id == "session-6" })
        #expect(lastWindow.last?.id == "session-6")

        let firstWindow = GlanceCardView.visiblePagerSlice(sessions: sessions, activeID: "session-0")
        #expect(firstWindow.first?.id == "session-0")
        #expect(firstWindow.count == 5)

        let middleWindow = GlanceCardView.visiblePagerSlice(sessions: sessions, activeID: "session-3")
        #expect(middleWindow.contains { $0.id == "session-3" })

        #expect(GlanceCardView.visiblePagerSlice(sessions: sessions, activeID: nil).count == 5)
        #expect(GlanceCardView.visiblePagerSlice(sessions: [], activeID: nil).isEmpty)
        #expect(GlanceCardView.visiblePagerSlice(sessions: Array(sessions.prefix(3)), activeID: nil).count == 3)
    }

    @Test func glancePaletteFormatsFixedDate() throws {
        var components = DateComponents()
        components.year = 2026
        components.month = 11
        components.day = 6
        components.hour = 14
        components.minute = 32
        let date = try #require(Calendar.current.date(from: components))

        #expect(GlancePalette.formattedClock(date) == "14:32")
        #expect(GlancePalette.formattedClockHours(date) == "14")
        #expect(GlancePalette.formattedClockMinutes(date) == "32")
        #expect(GlancePalette.formattedWeekday(date) == "Fri")
        #expect(GlancePalette.formattedMonthDay(date) == "Nov 6")
    }

    @Test func octopusMarkDrawsSafelyForDegenerateBounds() throws {
        let color = CGColor(gray: 0.9, alpha: 1.0)
        let context = try #require(CGContext(
            data: nil,
            width: 8,
            height: 8,
            bitsPerComponent: 8,
            bytesPerRow: 32,
            space: CGColorSpaceCreateDeviceRGB(),
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ))

        OctopusMark.draw(in: context, bounds: .zero, color: color)
        OctopusMark.draw(in: context, bounds: CGRect(x: 0, y: 0, width: -20, height: -20), color: color)
        OctopusMark.draw(in: context, bounds: CGRect(x: 0, y: 0, width: 0.01, height: 0.01), color: color)
        OctopusMark.draw(in: context, bounds: CGRect(x: 0, y: 0, width: 8, height: 8), color: color)
        OctopusMark.draw(in: context, bounds: CGRect(x: 0, y: 0, width: 4_096, height: 4_096), color: color)
    }

    @Test func floatingPanelControllerTearsDownCleanly() throws {
        let suiteName = "FizzBoxTests.FloatingPanel.\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: suiteName))
        defer { defaults.removePersistentDomain(forName: suiteName) }

        let store = FizzBoxStore(defaults: defaults, loadPersistedState: false)
        let controller = FloatingPanelController(store: store)
        controller.show()
        #expect(store.isCubeVisible)
        controller.tearDown()
        controller.show()
        #expect(store.isCubeVisible)
        controller.hide()
        #expect(!store.isCubeVisible)
        controller.tearDown()
        controller.tearDown()
    }

    @Test func floatingPanelControllerRestoresObservationAfterTearDownAndShow() async throws {
        let suiteName = "FizzBoxTests.FloatingPanelRestore.\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: suiteName))
        defer { defaults.removePersistentDomain(forName: suiteName) }

        let store = FizzBoxStore(defaults: defaults, loadPersistedState: false)
        let controller = FloatingPanelController(store: store)
        controller.show()

        let initialLevel = try #require(controller.currentWindowLevel)
        let desktopLevel = NSWindow.Level(rawValue: Int(CGWindowLevelForKey(.desktopIconWindow)))
        controller.tearDown()
        controller.show()
        #expect(controller.currentWindowLevel == initialLevel)
        try? await Task.sleep(for: .milliseconds(120))

        let targetMode: WindowLevelMode = initialLevel == desktopLevel ? .floating : .desktop
        let expectedLevel: NSWindow.Level = targetMode == .desktop ? desktopLevel : .floating
        store.preferences.windowLevel = targetMode

        let restored = await waitUntil {
            controller.currentWindowLevel == expectedLevel
        }
        #expect(restored, "Store observation did not restart after tearDown() -> show()")

        controller.tearDown()
    }

    @Test func floatingPanelControllerDeallocatesWithoutTearDown() throws {
        let suiteName = "FizzBoxTests.FloatingPanelDrop.\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: suiteName))
        defer { defaults.removePersistentDomain(forName: suiteName) }

        let store = FizzBoxStore(defaults: defaults, loadPersistedState: false)
        weak var weakController: FloatingPanelController?

        do {
            let controller = FloatingPanelController(store: store)
            controller.show()
            weakController = controller
        }

        #expect(weakController == nil, "FloatingPanelController leaked after being dropped without tearDown()")
    }

    @Test func dotMatrixCanvasRendersIntensityGradient() throws {
        func averageLuminance(intensity: Double) throws -> Double {
            let canvas = ZStack {
                Color.black
                DotMatrixCanvas(columns: 10, rows: 10, dotFillRatio: 0.9) { _, _ in
                    DotMatrixSample(color: .white, intensity: intensity, glow: 0)
                }
            }
            .frame(width: 120, height: 120)

            let renderer = ImageRenderer(content: canvas)
            renderer.scale = 1.0
            let image = try #require(renderer.cgImage, "DotMatrixCanvas failed to render")
            let rep = NSBitmapImageRep(cgImage: image)
            var total = 0.0
            var count = 0.0
            for y in 0..<rep.pixelsHigh {
                for x in 0..<rep.pixelsWide {
                    guard let color = rep.colorAt(x: x, y: y)?.usingColorSpace(.sRGB) else { continue }
                    total += Double(color.redComponent + color.greenComponent + color.blueComponent) / 3.0
                    count += 1
                }
            }
            return total / max(1, count)
        }

        let dim = try averageLuminance(intensity: 0.08)
        let mid = try averageLuminance(intensity: 0.52)
        let bright = try averageLuminance(intensity: 0.96)

        #expect(bright > mid + 0.01, "Bright intensity bucketed too close to mid: \(bright) vs \(mid)")
        #expect(mid > dim + 0.01, "Mid intensity bucketed too close to dim: \(mid) vs \(dim)")
    }

    private func waitUntil(
        timeout: Duration = .seconds(3),
        _ condition: @MainActor () -> Bool
    ) async -> Bool {
        let clock = ContinuousClock()
        let deadline = clock.now.advanced(by: timeout)
        while clock.now < deadline {
            if condition() {
                return true
            }
            try? await Task.sleep(for: .milliseconds(10))
        }
        return condition()
    }

    private final class SampleCounter: @unchecked Sendable {
        private let lock = NSLock()
        private var storage: [String: Int] = [:]

        var counts: [String: Int] {
            lock.lock()
            defer { lock.unlock() }
            return storage
        }

        func record(column: Int, row: Int) {
            lock.lock()
            storage["\(column),\(row)", default: 0] += 1
            lock.unlock()
        }
    }
}
