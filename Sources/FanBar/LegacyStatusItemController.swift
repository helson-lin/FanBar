import AppKit
import Combine
import FanBarShared
import SwiftUI

/// AppKit status-item fallback used by macOS 11, before SwiftUI's MenuBarExtra.
@MainActor
final class LegacyStatusItemController: NSObject {
    static let shared = LegacyStatusItemController()

    private var statusItem: NSStatusItem?
    /// Whether the primary status item is in the menu bar right now.
    var isShowingStatusItem: Bool { statusItem != nil }
    /// The primary status item's button, or nil while the master switch is off.
    var statusButton: NSStatusBarButton? { statusItem?.button }
    private lazy var resourceItems = MenuBarResourceItems(target: self, action: #selector(togglePopover(_:)))
    /// The status button the open panel hangs from.
    private weak var activeButton: NSStatusBarButton?
    private var popover: MenuBarPanelPopover?
    private weak var controller: FanController?
    private var observation: AnyCancellable?
    private var feedbackObservation: AnyCancellable?
    private var defaultsObservation: NSObjectProtocol?
    private var localMouseMonitor: Any?
    private var globalMouseMonitor: Any?
    /// Internal rather than private so tests can observe whether a spin is
    /// still running after the master switch removes the status item.
    let iconAnimator = MenuBarIconAnimator()
    private var buttonWriter = MenuBarButtonWriter()
    /// Set while a refresh is queued, so a burst of controller changes in one
    /// run loop turn redraws the status items once.
    private var refreshScheduled = false
    /// NSStatusBarButton top-aligns a multi-line title and clips it, so the
    /// stacked readout is a separate view centered beside the icon.
    private lazy var stackedLabel: MenuBarStackedReadoutView = {
        let label = MenuBarStackedReadoutView()
        label.translatesAutoresizingMaskIntoConstraints = false
        label.isHidden = true
        return label
    }()

    private var stackedLabelLeading: NSLayoutConstraint?
    /// Draws fan readout + enabled resources inside one tight status item in Merged mode.
    private lazy var mergedStrip: MenuBarMergedStripView = {
        let strip = MenuBarMergedStripView()
        strip.translatesAutoresizingMaskIntoConstraints = false
        strip.isHidden = true
        return strip
    }()

    private var mergedStripLeading: NSLayoutConstraint?
    private var mergedStripWidth: NSLayoutConstraint?
    /// NSPopover keeps its content view alive after closing, so continuous
    /// animations inside it must be told when nobody can see them.
    private let panelVisibility = PanelVisibility()
    /// The panel's SwiftUI tree and its rendered layers cost several MB, so
    /// it is built on first open and released a while after closing.
    private var panelReleaseWorkItem: DispatchWorkItem?
    private static let panelReleaseDelay: TimeInterval = 60

    func install(controller: FanController) {
        guard self.controller == nil else { return }

        self.controller = controller
        _ = MenuPanelShortcutManager.shared
        controller.showPanel = { [weak self] in self?.showPopover() }

        let popover = MenuBarPanelPopover()
        popover.onWillShow = { [weak self] in self?.handlePopoverWillShow() }
        popover.onWillClose = { [weak self] in self?.handlePopoverWillClose() }
        popover.onDidClose = { [weak self] in self?.handlePopoverDidClose() }

        self.popover = popover
        observation = controller.objectWillChange.sink { [weak self] _ in
            self?.scheduleRefresh()
        }
        iconAnimator.onFinish = { [weak self] in self?.updateButton() }
        feedbackObservation = controller.$switchFeedback
            .receive(on: DispatchQueue.main)
            .sink { [weak self] signal in
                self?.handleSwitchFeedback(signal)
            }
        defaultsObservation = NotificationCenter.default.addObserver(
            forName: UserDefaults.didChangeNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor in
                // Disabling the preference mid-animation restores the still icon.
                if !SwitchFeedbackPreferences.isEnabled {
                    self?.iconAnimator.stop()
                }
                self?.scheduleRefresh()
            }
        }
        MenuBarResourcePreferences().persistMigrationIfNeeded()
        refreshStatusItems()
    }

    /// A two-second refresh publishes several properties; each one would
    /// otherwise queue its own pass over every status item.
    private func scheduleRefresh() {
        guard !refreshScheduled else { return }
        refreshScheduled = true
        DispatchQueue.main.async { [weak self] in
            guard let self else { return }
            self.refreshScheduled = false
            self.refreshStatusItems()
        }
    }

    private func handleSwitchFeedback(_ signal: FanController.SwitchFeedbackSignal?) {
        guard let signal, statusButton != nil, SwitchFeedbackPreferences.isEnabled else { return }
        // None has no glyph to spin or flash.
        guard MenuBarIconStyle.current.showsGlyph else { return }
        // A switch spins the icon while the request runs and once more when it
        // lands, even with the fans stopped; a failure flashes instead.
        switch signal {
        case .began, .ended(successfully: true):
            iconAnimator.playSwitchBurst()
        case .ended(successfully: false):
            iconAnimator.flashFailure()
        }
    }

    @objc private func togglePopover(_ sender: Any?) {
        let button = sender as? NSStatusBarButton ?? statusButton
        switch MenuBarPanelClick.action(isShown: popover?.isOpen == true, fromAnchorItem: activeButton === button) {
        case .open:
            showPopover(from: button, resource: resourceItems.resource(for: button))
        case .close:
            closePopover(sender)
        case .move:
            popover?.closeImmediately()
            stopOutsideClickMonitoring()
            showPopover(from: button, resource: resourceItems.resource(for: button))
        }
    }

    func toggleFromShortcut() {
        switch MenuBarPanelToggleAction.forShortcut(
            isShown: popover?.isShown == true,
            isClosing: popover?.isClosing == true
        ) {
        case .open:
            showPopover()
        case .close:
            closePopover(nil)
        }
    }

    /// Presents the primary panel, including when invoked by onboarding.
    /// Falls back to Settings when the master switch removed the status item.
    func showPopover() {
        showPanelOrSettings()
    }

    private func showPopover(from button: NSStatusBarButton?, resource: MenuBarResource?) {
        guard let button, let popover, !popover.isOpen else { return }
        panelReleaseWorkItem?.cancel()
        panelReleaseWorkItem = nil
        panelVisibility.focusedResource = resource?.panelResource
        activeButton = button
        installPanelContentIfNeeded(in: popover)
        NSApplication.shared.activate(ignoringOtherApps: true)
        guard popover.show(relativeTo: button.bounds, of: button, preferredEdge: .minY) else {
            panelVisibility.focusedResource = nil
            activeButton = nil
            return
        }
        popover.window?.makeKey()
        clearInitialFocus(in: popover)
        startOutsideClickMonitoring()
    }

    private func updateResourceItems() {
        // With the master switch off there is no status item to hang them on.
        guard statusItem != nil, let controller else { return }
        resourceItems.update(snapshot: controller.menuBarResourceSnapshot) { [weak self] button in
            guard let self, self.activeButton === button, self.popover?.isOpen == true else { return }
            self.closePopover(nil)
        }
    }

    private func installPanelContentIfNeeded(in popover: MenuBarPanelPopover) {
        guard popover.contentViewController == nil, let controller else { return }
        let hostingController = NSHostingController(
            rootView: PanelRoot(controller: controller, visibility: panelVisibility)
        )
        popover.contentViewController = hostingController
        hostingController.view.layoutSubtreeIfNeeded()
        let fittingSize = hostingController.view.fittingSize
        popover.contentSize = NSSize(
            width: FanMenu.panelWidth,
            height: min(fittingSize.height, (NSScreen.main?.visibleFrame.height ?? 800) - 70)
        )
    }

    /// Keeps a quick reopen instant while letting an idle menu bar app shed
    /// the panel's view graph.
    private func schedulePanelRelease() {
        panelReleaseWorkItem?.cancel()
        let workItem = DispatchWorkItem { [weak self] in
            guard let self, let popover = self.popover, !popover.isShown else { return }
            popover.releaseContentIfClosed()
            self.panelReleaseWorkItem = nil
            MemoryRelief.returnFreedPages()
        }
        panelReleaseWorkItem = workItem
        DispatchQueue.main.asyncAfter(deadline: .now() + Self.panelReleaseDelay, execute: workItem)
    }

    /// AppKit hands initial focus to the first control, which draws a focus
    /// ring before the user has touched the keyboard. Start on the panel
    /// itself instead; Tab still reaches every control. SwiftUI may assign
    /// focus once more after the first layout, so clear it again then.
    private func clearInitialFocus(in popover: MenuBarPanelPopover) {
        let window = popover.window
        window?.makeFirstResponder(nil)
        DispatchQueue.main.async { [weak window] in
            window?.makeFirstResponder(nil)
        }
    }

    private func startOutsideClickMonitoring() {
        stopOutsideClickMonitoring()
        let mouseDownEvents: NSEvent.EventTypeMask = [
            .leftMouseDown,
            .rightMouseDown,
            .otherMouseDown
        ]

        // Local monitoring handles clicks in FanBar's own windows. Preserve
        // clicks inside the popover and on its status button for normal actions.
        localMouseMonitor = NSEvent.addLocalMonitorForEvents(
            matching: mouseDownEvents
        ) { [weak self] event in
            guard let self, self.shouldClosePopover(for: event) else { return event }
            self.closePopover(event)
            return event
        }

        // Global monitoring covers the desktop, menu bar, and other apps. This
        // explicitly closes the panel on systems where .transient misses them.
        globalMouseMonitor = NSEvent.addGlobalMonitorForEvents(
            matching: mouseDownEvents
        ) { [weak self] _ in
            Task { @MainActor [weak self] in
                self?.closePopover(nil)
            }
        }
    }

    private func shouldClosePopover(for event: NSEvent) -> Bool {
        guard popover?.isOpen == true else { return false }
        let clickedWindow = event.window
        let popoverWindow = popover?.window
        let statusItemWindows = [statusItem?.button?.window].compactMap { $0 } + resourceItems.windows
        return clickedWindow !== popoverWindow && !statusItemWindows.contains { $0 === clickedWindow }
    }

    private func closePopover(_ sender: Any?) {
        popover?.performClose(sender)
        stopOutsideClickMonitoring()
    }

    private func stopOutsideClickMonitoring() {
        if let localMouseMonitor {
            NSEvent.removeMonitor(localMouseMonitor)
            self.localMouseMonitor = nil
        }
        if let globalMouseMonitor {
            NSEvent.removeMonitor(globalMouseMonitor)
            self.globalMouseMonitor = nil
        }
    }

    private func updateButton() {
        guard let button = statusButton, let controller else { return }
        let toolTip = controller.temperatureHistory.last?.cpuTemperatureSummary ?? "FanBar"
        let preferences = MenuBarResourcePreferences()
        let displayMode = preferences.fanItemDisplayMode()
        let iconStyle = MenuBarIconStyle.current
        let composition = MenuBarStatusComposition.make(
            style: iconStyle,
            displayMode: displayMode,
            reading: MenuBarStatusReadout.make(
                displayMode: displayMode,
                temperature: temperatureText(for: controller),
                fanSpeed: averageFanSpeed(for: controller)
            )
        )
        updateIcon(style: iconStyle, showsGlyph: composition.showsGlyph, on: button, controller: controller)
        let iconWidth = composition.showsGlyph ? (button.image?.size.width ?? MenuBarIconStyle.canvasSide) : 0
        if preferences.arrangement() == .merged,
           let mergedState = MenuBarMergedLayout.makeState(
               displayMode: displayMode,
               composition: composition,
               isManual: controller.isManualStatus,
               snapshot: controller.menuBarResourceSnapshot,
               preferences: preferences
           ) {
            let diskToolTip = mergedState.items.first { $0.resource == .externalDriveTemperature }?.toolTip
            applyMergedButton(
                mergedState,
                toolTip: [toolTip, diskToolTip].compactMap { $0 }.joined(separator: "\n"),
                iconWidth: iconWidth,
                showsGlyph: composition.showsGlyph,
                on: button
            )
            return
        }
        hideMergedStrip()
        let content = MenuBarButtonContent.make(
            displayMode: displayMode,
            text: composition.text,
            toolTip: toolTip,
            iconWidth: iconWidth,
            showsGlyph: composition.showsGlyph
        )
        let layoutChanged = buttonWriter.apply(content, to: button, statusItem: statusItem)
        if content.isStacked, let text = composition.text {
            installStackedLabelIfNeeded(in: button)
            stackedLabel.text = text
        }
        if stackedLabel.isHidden == content.isStacked { stackedLabel.isHidden = !content.isStacked }
        if content.isStacked {
            alignStackedLabel(in: button, layoutWindow: layoutChanged)
        }
    }

    private func applyMergedButton(
        _ state: MenuBarMergedStripState,
        toolTip: String,
        iconWidth: CGFloat,
        showsGlyph: Bool,
        on button: NSStatusBarButton
    ) {
        let content = MenuBarButtonContent.makeMerged(
            tailWidth: state.tailWidth,
            toolTip: toolTip,
            accessibilityTitle: state.accessibilityTitle,
            iconWidth: iconWidth,
            showsGlyph: showsGlyph
        )
        let layoutChanged = buttonWriter.apply(content, to: button, statusItem: statusItem)
        if !stackedLabel.isHidden { stackedLabel.isHidden = true }
        installMergedStripIfNeeded(in: button, width: state.tailWidth)
        if mergedStripWidth?.constant != state.tailWidth {
            mergedStripWidth?.constant = state.tailWidth
        }
        mergedStrip.state = state
        if mergedStrip.isHidden { mergedStrip.isHidden = false }
        StackedStatusLabelLayout.align(
            in: button,
            leadingConstraint: mergedStripLeading,
            layoutWindow: layoutChanged
        )
    }

    private func hideMergedStrip() {
        if !mergedStrip.isHidden { mergedStrip.isHidden = true }
        mergedStrip.state = nil
    }

    private func installMergedStripIfNeeded(in button: NSStatusBarButton, width: CGFloat) {
        guard mergedStrip.superview !== button else { return }
        button.addSubview(mergedStrip)
        let leading = mergedStrip.leadingAnchor.constraint(equalTo: button.leadingAnchor)
        let widthConstraint = mergedStrip.widthAnchor.constraint(equalToConstant: width)
        NSLayoutConstraint.activate([
            leading,
            mergedStrip.topAnchor.constraint(equalTo: button.topAnchor),
            mergedStrip.bottomAnchor.constraint(equalTo: button.bottomAnchor),
            widthConstraint
        ])
        mergedStripLeading = leading
        mergedStripWidth = widthConstraint
    }

    /// `titleRect` is only valid after AppKit lays out the resized status item.
    /// The overlay must move after that pass, and lay out again with its new
    /// leading constant so it does not sit under the icon.
    private func alignStackedLabel(in button: NSButton, layoutWindow: Bool) {
        StackedStatusLabelLayout.align(
            in: button,
            leadingConstraint: stackedLabelLeading,
            layoutWindow: layoutWindow
        )
    }

    private func installStackedLabelIfNeeded(in button: NSStatusBarButton) {
        guard stackedLabel.superview !== button else { return }
        button.addSubview(stackedLabel)
        let leading = stackedLabel.leadingAnchor.constraint(equalTo: button.leadingAnchor)
        NSLayoutConstraint.activate([
            leading,
            stackedLabel.topAnchor.constraint(equalTo: button.topAnchor),
            stackedLabel.bottomAnchor.constraint(equalTo: button.bottomAnchor),
            stackedLabel.widthAnchor.constraint(equalToConstant: ceil(MenuBarButtonContent.stackedPlaceholder.size().width))
        ])
        stackedLabelLeading = leading
    }

    /// Spins a drawn glyph, or clears the button when the icon choice is None.
    /// While an animation is active the animator owns `button.image`.
    private func updateIcon(
        style: MenuBarIconStyle,
        showsGlyph: Bool,
        on button: NSButton,
        controller: FanController
    ) {
        MenuBarIconUpdate.apply(
            .init(
                style: style,
                showsGlyph: showsGlyph,
                switchFeedbackEnabled: SwitchFeedbackPreferences.isEnabled,
                rpm: averageFanRPM(for: controller),
                isManual: controller.isManualStatus
            ),
            animator: iconAnimator,
            on: button,
            stillIcon: { stillIcon(style: style, isManual: controller.isManualStatus) }
        )
    }

    private var stillIcons: [String: NSImage] = [:]

    private func stillIcon(style: MenuBarIconStyle, isManual: Bool) -> NSImage {
        let key = "\(style.rawValue)-\(isManual)"
        if let cached = stillIcons[key] { return cached }
        let image = MenuBarIconAnimator.staticIcon(style: style, isManual: isManual)
        stillIcons[key] = image
        return image
    }

    private func temperatureText(for controller: FanController) -> String {
        let unit = FanBarTemperatureUnit.current
        return controller.temperatureHistory.last?.cpuDisplayCelsius
            .map { unit.formatCompact(celsius: $0) } ?? "—°"
    }

    private func averageFanRPM(for controller: FanController) -> Double {
        guard !controller.fans.isEmpty else { return 0 }
        let total = controller.fans.map(\.currentRPM).reduce(0, +)
        return Double(total) / Double(controller.fans.count)
    }

    private func averageFanSpeed(for controller: FanController) -> String {
        guard !controller.fans.isEmpty else { return "— RPM" }
        let total = controller.fans.map(\.currentRPM).reduce(0, +)
        let average = Int((Double(total) / Double(controller.fans.count)).rounded())
        return FanBarNumberFormatter.grouped(average)
    }

    private func handlePopoverWillShow() {
        panelVisibility.isVisible = true
        controller?.setPanelVisible(true)
        controller?.refreshServiceStatus()
    }

    private func handlePopoverWillClose() {
        stopOutsideClickMonitoring()
    }

    private func handlePopoverDidClose() {
        // Also clean up when AppKit closes the transient popover itself.
        stopOutsideClickMonitoring()
        panelVisibility.isVisible = false
        panelVisibility.focusedResource = nil
        activeButton = nil
        controller?.setPanelVisible(false)
        schedulePanelRelease()
    }
}

/// The master menu bar switch: installs or removes every FanBar status item to
/// match the "Show FanBar in the menu bar" preference. Kept in an extension so
/// the main class body stays under the length limit.
extension LegacyStatusItemController {
    /// Applies the master switch, then redraws the items it leaves in the menu
    /// bar. Runs once at install and after every refresh, so flipping the
    /// switch in Menu Bar settings lands on the next pass.
    func refreshStatusItems() {
        applyIconVisibility()
        updateButton()
        updateResourceItems()
    }

    /// Adds or removes every FanBar item, resource items included, so one
    /// switch can clear the whole menu bar.
    private func applyIconVisibility() {
        switch MenuBarIconVisibility.change(
            isEnabled: MenuBarIconVisibility.isEnabled(),
            isInstalled: isShowingStatusItem
        ) {
        case .install:
            statusItem = makeStatusItem()
        case .remove:
            removeStatusItems()
        case .none:
            break
        }
    }

    /// Shows the panel, or Settings when the master switch has removed the
    /// status item the panel hangs from. Notification clicks, the panel
    /// shortcut, `--show-panel` and the end of onboarding all come through
    /// here; landing on Settings beats silently doing nothing.
    func showPanelOrSettings() {
        switch MenuBarIconVisibility.panelTarget(
            isEnabled: MenuBarIconVisibility.isEnabled(),
            isInstalled: isShowingStatusItem
        ) {
        case .popover:
            showPopover(from: statusButton, resource: nil)
        case .settings:
            guard let controller else { return }
            SettingsWindowPresenter.shared.show(controller: controller)
        }
    }

    /// A square item accommodates only the icon; text modes need their intrinsic width.
    private func makeStatusItem() -> NSStatusItem {
        let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        // An item that was ⌘-dragged out of the menu bar comes back hidden;
        // turning the master switch on is an explicit request to show it again.
        item.isVisible = true
        item.button?.toolTip = "FanBar"
        item.button?.target = self
        item.button?.action = #selector(togglePopover(_:))
        item.button?.imageScaling = .scaleProportionallyDown
        item.button?.imageHugsTitle = true
        return item
    }

    /// Takes every item out of the menu bar and drops the per-button state, so
    /// turning the master switch back on starts from a clean button.
    private func removeStatusItems() {
        closePopover(nil)
        resourceItems.removeAll { _ in }
        guard let statusItem else {
            iconAnimator.stop()
            return
        }
        // Clear the reference before stopping the animator: stop() calls
        // onFinish, which redraws the button. With the item still attached
        // and a fan running, that redraw would restart the spin timer for a
        // button that is about to leave the menu bar.
        self.statusItem = nil
        iconAnimator.stop()
        NSStatusBar.system.removeStatusItem(statusItem)
        stackedLabel.removeFromSuperview()
        mergedStrip.removeFromSuperview()
        mergedStrip.state = nil
        mergedStrip.isHidden = true
        stackedLabel.isHidden = true
        stackedLabelLeading = nil
        mergedStripLeading = nil
        mergedStripWidth = nil
        buttonWriter = MenuBarButtonWriter()
    }
}

/// Whether the popover is on screen.
@MainActor
final class PanelVisibility: ObservableObject {
    @Published var isVisible = false
    @Published var focusedResource: PanelResourceList.Resource?
}

/// Passes the popover's visibility into the panel's environment.
private struct PanelRoot: View {
    let controller: FanController
    @ObservedObject var visibility: PanelVisibility

    var body: some View {
        FanMenu(controller: controller)
            .environment(\.isPanelVisible, visibility.isVisible)
            .environment(\.focusedMenuBarResource, visibility.focusedResource)
    }
}
