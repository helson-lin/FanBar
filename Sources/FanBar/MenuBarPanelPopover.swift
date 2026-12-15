import AppKit

/// Action triggered by pressing the global menu panel shortcut.
enum MenuBarPanelToggleAction: Equatable {
    case open
    case close

    /// While an animated close is still finishing, `NSPopover.isShown` stays
    /// true even though the panel has started dismissing, so pressing the
    /// shortcut again should reopen the panel instead of closing it twice.
    static func forShortcut(isShown: Bool, isClosing: Bool) -> Self {
        (isShown && !isClosing) ? .close : .open
    }
}

/// Manages the menu bar `NSPopover` across rapid close-and-reopen cycles.
///
/// With `animates = true`, AppKit keeps `isShown == true` on an `NSPopover`
/// until its ~0.5 s close animation finishes. Reopening before `popoverDidClose`
/// swaps to a fresh `NSPopover` carrying the existing content controller so
/// shortcut toggles respond immediately without fighting the closing animation.
@MainActor
final class MenuBarPanelPopover: NSObject {
    var onWillShow: (() -> Void)?
    var onWillClose: (() -> Void)?
    var onDidClose: (() -> Void)?

    private(set) var popover: NSPopover
    private(set) var isClosing = false

    var isShown: Bool { popover.isShown }
    var isOpen: Bool { popover.isShown && !isClosing }

    var contentViewController: NSViewController? {
        get { popover.contentViewController }
        set { popover.contentViewController = newValue }
    }

    var contentSize: NSSize {
        get { popover.contentSize }
        set { popover.contentSize = newValue }
    }

    var window: NSWindow? {
        popover.contentViewController?.view.window
    }

    override init() {
        popover = Self.makePopover()
        super.init()
        popover.delegate = self
    }

    private static func makePopover() -> NSPopover {
        let popover = NSPopover()
        popover.behavior = .transient
        popover.animates = true
        return popover
    }

    @discardableResult
    func show(relativeTo bounds: NSRect, of view: NSView, preferredEdge: NSRectEdge) -> Bool {
        guard !isOpen else { return false }
        let replacedClosing = popover.isShown
        if replacedClosing {
            replaceClosingPopover()
        }
        isClosing = false
        if view.window != nil, popover.contentViewController != nil {
            popover.appearance = nil
            popover.show(relativeTo: bounds, of: view, preferredEdge: preferredEdge)
        }
        if !popover.isShown, replacedClosing {
            onDidClose?()
        }
        return popover.isShown
    }

    func performClose(_ sender: Any?) {
        guard isOpen else { return }
        popover.performClose(sender)
    }

    func closeImmediately() {
        guard popover.isShown else {
            isClosing = false
            return
        }
        if isClosing {
            replaceClosingPopover()
            isClosing = false
            onDidClose?()
            return
        }
        popover.closeImmediately()
    }

    func releaseContentIfClosed() {
        guard !popover.isShown else { return }
        popover.contentViewController = nil
    }

    private func replaceClosingPopover() {
        let closing = popover
        let content = closing.contentViewController
        let size = closing.contentSize
        closing.delegate = nil
        content?.view.window?.orderOut(nil)
        closing.contentViewController = nil

        let fresh = Self.makePopover()
        fresh.delegate = self
        fresh.contentViewController = content
        if size.width > 0, size.height > 0 {
            fresh.contentSize = size
        }
        popover = fresh
    }
}

extension MenuBarPanelPopover: NSPopoverDelegate {
    func popoverWillShow(_ notification: Notification) {
        guard notification.object as? NSPopover === popover else { return }
        isClosing = false
        onWillShow?()
    }

    @objc func popoverWillClose(_ notification: Notification) {
        guard notification.object as? NSPopover === popover else { return }
        isClosing = true
        onWillClose?()
    }

    func popoverDidClose(_ notification: Notification) {
        guard notification.object as? NSPopover === popover else { return }
        isClosing = false
        guard !popover.isShown else { return }
        onDidClose?()
    }
}
