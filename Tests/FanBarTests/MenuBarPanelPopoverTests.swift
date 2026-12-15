import AppKit
import XCTest
@testable import FanBar

final class MenuBarPanelPopoverTests: XCTestCase {
    func testShortcutToggleActionReopensWhilePopoverIsClosing() {
        XCTAssertEqual(MenuBarPanelToggleAction.forShortcut(isShown: false, isClosing: false), .open)
        XCTAssertEqual(MenuBarPanelToggleAction.forShortcut(isShown: false, isClosing: true), .open)
        XCTAssertEqual(MenuBarPanelToggleAction.forShortcut(isShown: true, isClosing: false), .close)
        XCTAssertEqual(MenuBarPanelToggleAction.forShortcut(isShown: true, isClosing: true), .open)
    }

    @MainActor
    func testPopoverReopensImmediatelyDuringAnimatedClose() {
        let host = makeAnchorWindow()
        defer { host.window.orderOut(nil) }

        let originalVC = makeContentController()
        let size = NSSize(width: 120, height: 80)
        let counts = CallbackCounts()
        let popover = makePopover(content: originalVC, size: size, counts: counts)

        XCTAssertTrue(popover.show(relativeTo: host.anchor.bounds, of: host.anchor, preferredEdge: .minY))
        XCTAssertTrue(popover.isOpen)
        XCTAssertNotNil(popover.window)
        let firstPopover = popover.popover
        RunLoop.main.run(until: Date().addingTimeInterval(0.02))

        popover.performClose(nil)
        XCTAssertTrue(popover.isClosing)
        XCTAssertFalse(popover.isOpen)
        XCTAssertEqual(counts.willClose, 1)
        let shortcutAction = MenuBarPanelToggleAction.forShortcut(isShown: popover.isShown, isClosing: popover.isClosing)
        XCTAssertEqual(shortcutAction, .open)

        XCTAssertTrue(firstPopover.isShown)
        XCTAssertTrue(popover.show(relativeTo: host.anchor.bounds, of: host.anchor, preferredEdge: .minY))
        XCTAssertTrue(popover.isOpen)
        XCTAssertTrue(popover.isShown)
        XCTAssertFalse(popover.isClosing)
        XCTAssertEqual(counts.willShow, 2)
        XCTAssertTrue(popover.contentViewController === originalVC)
        XCTAssertEqual(popover.contentSize, size)
        XCTAssertFalse(popover.popover === firstPopover)

        // Wait past AppKit's ~0.5 s close animation so a stale popoverDidClose would surface.
        RunLoop.main.run(until: Date().addingTimeInterval(0.7))
        XCTAssertTrue(popover.isOpen)
        XCTAssertTrue(popover.isShown)
        XCTAssertEqual(counts.didClose, 0)

        popover.closeImmediately()
        XCTAssertFalse(popover.isOpen)
        XCTAssertFalse(popover.isShown)
        XCTAssertEqual(counts.didClose, 1)
    }

    @MainActor
    func testRapidShortcutToggleLoopEndsInExpectedState() {
        let host = makeAnchorWindow()
        defer { host.window.orderOut(nil) }

        let popover = MenuBarPanelPopover()
        popover.contentViewController = makeContentController()
        popover.contentSize = NSSize(width: 120, height: 80)

        // Start closed: 1 open + 3 rapid close/reopen pairs = 7 toggles -> ends open.
        for _ in 0..<7 {
            switch MenuBarPanelToggleAction.forShortcut(isShown: popover.isShown, isClosing: popover.isClosing) {
            case .open:
                XCTAssertTrue(popover.show(relativeTo: host.anchor.bounds, of: host.anchor, preferredEdge: .minY))
            case .close:
                popover.performClose(nil)
            }
            RunLoop.main.run(until: Date().addingTimeInterval(0.02))
        }

        RunLoop.main.run(until: Date().addingTimeInterval(0.7))
        XCTAssertTrue(popover.isOpen)
        XCTAssertTrue(popover.isShown)

        XCTAssertEqual(MenuBarPanelToggleAction.forShortcut(isShown: popover.isShown, isClosing: popover.isClosing), .close)
        popover.closeImmediately()
        XCTAssertFalse(popover.isOpen)
        XCTAssertFalse(popover.isShown)
    }

    @MainActor
    func testCloseImmediatelyAndReleaseContentIfClosed() {
        let host = makeAnchorWindow()
        defer { host.window.orderOut(nil) }

        var didClose = 0
        let popover = MenuBarPanelPopover()
        popover.onDidClose = { didClose += 1 }
        popover.contentViewController = makeContentController()

        // Closing while already closed is a safe no-op.
        popover.closeImmediately()
        XCTAssertFalse(popover.isClosing)
        XCTAssertEqual(didClose, 0)

        XCTAssertTrue(popover.show(relativeTo: host.anchor.bounds, of: host.anchor, preferredEdge: .minY))
        popover.releaseContentIfClosed()
        XCTAssertNotNil(popover.contentViewController)

        // Cutting short an in-flight animated close completes cleanup via onDidClose.
        RunLoop.main.run(until: Date().addingTimeInterval(0.02))
        popover.performClose(nil)
        XCTAssertTrue(popover.isClosing)
        popover.closeImmediately()
        XCTAssertFalse(popover.isClosing)
        XCTAssertFalse(popover.isShown)
        XCTAssertEqual(didClose, 1)

        popover.releaseContentIfClosed()
        XCTAssertNil(popover.contentViewController)
    }

    @MainActor
    func testShowIgnoredWhenAlreadyOpenAndPerformCloseIgnoredWhenNotOpen() {
        let host = makeAnchorWindow()
        defer { host.window.orderOut(nil) }

        var willShow = 0
        var willClose = 0
        let popover = MenuBarPanelPopover()
        popover.onWillShow = { willShow += 1 }
        popover.onWillClose = { willClose += 1 }
        popover.contentViewController = makeContentController()

        // Closing before ever opening is ignored.
        popover.performClose(nil)
        XCTAssertEqual(willClose, 0)

        XCTAssertTrue(popover.show(relativeTo: host.anchor.bounds, of: host.anchor, preferredEdge: .minY))
        XCTAssertEqual(willShow, 1)

        // Re-showing while already open does nothing.
        XCTAssertFalse(popover.show(relativeTo: host.anchor.bounds, of: host.anchor, preferredEdge: .minY))
        XCTAssertEqual(willShow, 1)

        // Calling performClose twice while closing only closes once.
        RunLoop.main.run(until: Date().addingTimeInterval(0.02))
        popover.performClose(nil)
        popover.performClose(nil)
        XCTAssertEqual(willClose, 1)

        popover.closeImmediately()
    }

    @MainActor
    func testFailedReopenDuringAnimatedCloseCompletesCloseCallback() {
        let host = makeAnchorWindow()
        defer { host.window.orderOut(nil) }

        let counts = CallbackCounts()
        let popover = makePopover(content: makeContentController(), size: NSSize(width: 120, height: 80), counts: counts)

        XCTAssertTrue(popover.show(relativeTo: host.anchor.bounds, of: host.anchor, preferredEdge: .minY))
        RunLoop.main.run(until: Date().addingTimeInterval(0.02))

        popover.performClose(nil)
        XCTAssertTrue(popover.isClosing)
        XCTAssertEqual(counts.didClose, 0)

        let detachedView = NSView(frame: NSRect(x: 0, y: 0, width: 40, height: 20))
        XCTAssertFalse(popover.show(relativeTo: detachedView.bounds, of: detachedView, preferredEdge: .minY))
        XCTAssertFalse(popover.isOpen)
        XCTAssertFalse(popover.isShown)
        XCTAssertFalse(popover.isClosing)
        XCTAssertEqual(counts.didClose, 1)

        // Wait past the retired popover's close animation to ensure no duplicate callback fires.
        RunLoop.main.run(until: Date().addingTimeInterval(0.7))
        XCTAssertEqual(counts.didClose, 1)

        XCTAssertFalse(popover.show(relativeTo: detachedView.bounds, of: detachedView, preferredEdge: .minY))
        XCTAssertEqual(counts.didClose, 1)
    }

    // MARK: Helpers

    private final class CallbackCounts {
        var willShow = 0
        var willClose = 0
        var didClose = 0
    }

    @MainActor
    private func makePopover(
        content: NSViewController,
        size: NSSize,
        counts: CallbackCounts
    ) -> MenuBarPanelPopover {
        let popover = MenuBarPanelPopover()
        popover.contentViewController = content
        popover.contentSize = size
        popover.onWillShow = { counts.willShow += 1 }
        popover.onWillClose = { counts.willClose += 1 }
        popover.onDidClose = { counts.didClose += 1 }
        return popover
    }

    @MainActor
    private func makeAnchorWindow() -> (window: NSWindow, anchor: NSView) {
        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 300, height: 120),
            styleMask: [.titled],
            backing: .buffered,
            defer: false
        )
        let anchor = NSView(frame: NSRect(x: 40, y: 20, width: 40, height: 20))
        window.contentView?.addSubview(anchor)
        window.orderFront(nil)
        return (window, anchor)
    }

    @MainActor
    private func makeContentController() -> NSViewController {
        let controller = NSViewController()
        controller.view = NSView(frame: NSRect(x: 0, y: 0, width: 120, height: 80))
        return controller
    }
}
