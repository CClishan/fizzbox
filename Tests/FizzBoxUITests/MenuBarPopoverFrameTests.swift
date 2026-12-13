import Foundation
import Testing
@testable import FizzBoxUI

@Suite("Menu bar panel frame")
struct MenuBarPopoverFrameTests {
    private let visible = NSRect(x: 0, y: 80, width: 1512, height: 850)
    private let statusButton = NSRect(x: 700, y: 856, width: 24, height: 24)

    @Test func topYHangsBelowStatusButton() {
        let top = MenuBarPanelFrame.topY(
            visibleFrame: visible,
            statusButtonWindowFrame: statusButton
        )
        #expect(top == 850)
    }

    @Test func topYFallsBackToVisibleFrame() {
        let top = MenuBarPanelFrame.topY(
            visibleFrame: visible,
            statusButtonWindowFrame: nil
        )
        #expect(top == visible.maxY - 6)
    }

    @Test func topYNeverCrossesVisibleFrameInset() {
        let lowButton = NSRect(x: 700, y: 944, width: 24, height: 18)
        let top = MenuBarPanelFrame.topY(
            visibleFrame: visible,
            statusButtonWindowFrame: lowButton
        )
        #expect(top == visible.maxY - 4)
    }

    @Test func centersUnderStatusButton() {
        let frame = MenuBarPanelFrame.frame(
            visibleFrame: visible,
            statusButtonWindowFrame: statusButton,
            contentHeight: 500
        )
        #expect(frame.width == 432)
        #expect(frame.height == 500)
        #expect(frame.origin.x == 496)
        #expect(frame.origin.y == 350)
        #expect(frame.maxY == 850)
    }

    @Test func clampsAgainstRightEdge() {
        let edgeButton = NSRect(x: 1490, y: 856, width: 22, height: 24)
        let frame = MenuBarPanelFrame.frame(
            visibleFrame: visible,
            statusButtonWindowFrame: edgeButton,
            contentHeight: 400
        )
        #expect(frame.maxX == visible.maxX - 8)
        #expect(frame.origin.x == visible.maxX - 432 - 8)
    }

    @Test func clampsAgainstLeftEdge() {
        let edgeButton = NSRect(x: 0, y: 856, width: 22, height: 24)
        let frame = MenuBarPanelFrame.frame(
            visibleFrame: visible,
            statusButtonWindowFrame: edgeButton,
            contentHeight: 400
        )
        #expect(frame.minX == visible.minX + 8)
    }

    @Test func heightClampsToVisibleSpace() {
        let frame = MenuBarPanelFrame.frame(
            visibleFrame: visible,
            statusButtonWindowFrame: statusButton,
            contentHeight: 4000
        )
        #expect(abs(frame.height - 762) < 0.001)
        #expect(abs(frame.minY - (visible.minY + 8)) < 0.001)
        #expect(abs(frame.maxY - 850) < 0.001)
    }

    @Test func heightNeverDropsBelowFloor() {
        let cramped = NSRect(x: 0, y: 0, width: 800, height: 200)
        let frame = MenuBarPanelFrame.frame(
            visibleFrame: cramped,
            statusButtonWindowFrame: NSRect(x: 300, y: 160, width: 24, height: 24),
            contentHeight: 40
        )
        #expect(frame.height == 240)
        #expect(frame.maxY == 154)
    }

    @Test func topYStaysFixedAcrossHeightChanges() {
        let tall = MenuBarPanelFrame.frame(
            visibleFrame: visible,
            statusButtonWindowFrame: statusButton,
            contentHeight: 620
        )
        let short = MenuBarPanelFrame.frame(
            visibleFrame: visible,
            statusButtonWindowFrame: statusButton,
            contentHeight: 318
        )
        #expect(abs(tall.maxY - short.maxY) < 0.001)
        #expect(abs(tall.origin.y - 230) < 0.001)
        #expect(abs(short.origin.y - 532) < 0.001)
    }

    @Test func fractionalContentHeightRoundsUp() {
        let frame = MenuBarPanelFrame.frame(
            visibleFrame: visible,
            statusButtonWindowFrame: statusButton,
            contentHeight: 412.2
        )
        #expect(frame.height == 413)
    }
}
