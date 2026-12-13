import Foundation
import Testing
@testable import FizzBoxUI

@Suite("Popover glass frame")
struct MenuBarPopoverFrameTests {
    private let visible = NSRect(x: 0, y: 80, width: 1512, height: 850)

    @Test func driftedWindowSnapsBeneathMenuBar() {
        let current = NSRect(x: 900, y: 350, width: 432, height: 500)
        let target = PopoverGlassFrame.target(
            current: current,
            visibleFrame: visible,
            targetWidth: 432,
            targetHeight: 320
        )
        #expect(abs(target.maxY - (visible.maxY - 6)) < 0.001)
        #expect(target.height == 320)
        #expect(target.width == 432)
        #expect(target.origin.x == current.origin.x)
    }

    @Test func fifteenPointDriftSnapsBeneathMenuBar() {
        let current = NSRect(x: 900, y: 415, width: 432, height: 500)
        let target = PopoverGlassFrame.target(
            current: current,
            visibleFrame: visible,
            targetWidth: 432,
            targetHeight: 500
        )
        #expect(abs(target.maxY - (visible.maxY - 6)) < 0.001)
    }

    @Test func tallToShortKeepsTopEdgeAtMenuBar() {
        let current = NSRect(x: 900, y: 35, width: 432, height: 895)
        let target = PopoverGlassFrame.target(
            current: current,
            visibleFrame: visible,
            targetWidth: 432,
            targetHeight: 410
        )
        #expect(abs(target.maxY - current.maxY) < 0.001)
        #expect(target.height == 410)
        #expect(abs(target.origin.y - (current.maxY - 410)) < 0.001)
    }

    @Test func heightClampsToVisibleSpace() {
        let current = NSRect(x: 900, y: 84, width: 432, height: 846)
        let target = PopoverGlassFrame.target(
            current: current,
            visibleFrame: visible,
            targetWidth: 432,
            targetHeight: 4000
        )
        #expect(target.height == visible.maxY - visible.minY - 8)
        #expect(abs(target.origin.y - (visible.minY + 8)) < 0.001)
    }

    @Test func heightNeverDropsBelowFloor() {
        let cramped = NSRect(x: 0, y: 0, width: 800, height: 200)
        let current = NSRect(x: 100, y: 100, width: 432, height: 100)
        let target = PopoverGlassFrame.target(
            current: current,
            visibleFrame: cramped,
            targetWidth: 432,
            targetHeight: 400
        )
        #expect(target.height == 240)
    }

    @Test func nilHeightKeepsCurrentHeight() {
        let current = NSRect(x: 900, y: 330, width: 432, height: 600)
        let target = PopoverGlassFrame.target(
            current: current,
            visibleFrame: visible,
            targetWidth: 432,
            targetHeight: nil
        )
        #expect(target.height == 600)
        #expect(abs(target.maxY - current.maxY) < 0.001)
    }

    @Test func updateOnlyAboveHalfPoint() {
        let base = NSRect(x: 900, y: 100, width: 432, height: 600)
        let smaller = NSRect(x: 900, y: 100.4, width: 432, height: 600.4)
        let moved = NSRect(x: 900, y: 120, width: 432, height: 600)
        #expect(PopoverGlassFrame.requiresUpdate(current: base, target: base) == false)
        #expect(PopoverGlassFrame.requiresUpdate(current: base, target: smaller) == false)
        #expect(PopoverGlassFrame.requiresUpdate(current: base, target: moved))
    }
}
