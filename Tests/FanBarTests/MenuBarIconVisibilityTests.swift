import AppKit
import FanBarShared
import SwiftUI
import XCTest
@testable import FanBar

/// The master switch that takes every FanBar item out of the menu bar.
@MainActor
final class MenuBarIconVisibilityTests: XCTestCase {
    private let defaults = UserDefaults.standard
    private let preferenceKey = MenuBarIconVisibility.preferenceKey
    /// `LegacyStatusItemController.controller` is weak, so the tests keep the
    /// controller alive here for as long as its status item stays installed.
    private var retainedControllers: [FanController] = []

    override func tearDown() async throws {
        retainedControllers.removeAll()
        try await super.tearDown()
    }

    func testPreferenceDefaultsToShowingMenuBarItems() throws {
        let suite = try XCTUnwrap(UserDefaults(suiteName: "MenuBarIconVisibilityTests.\(UUID().uuidString)"))
        XCTAssertEqual(preferenceKey, "fanbar.menuBarShowIcon")
        XCTAssertTrue(MenuBarIconVisibility.isEnabled(in: suite))

        suite.set(false, forKey: preferenceKey)
        XCTAssertFalse(MenuBarIconVisibility.isEnabled(in: suite))

        suite.set(true, forKey: preferenceKey)
        XCTAssertTrue(MenuBarIconVisibility.isEnabled(in: suite))
    }

    func testChangeOnlyFiresWhenTheSwitchAndTheItemsDisagree() {
        XCTAssertEqual(MenuBarIconVisibility.change(isEnabled: true, isInstalled: false), .install)
        XCTAssertEqual(MenuBarIconVisibility.change(isEnabled: false, isInstalled: true), .remove)
        XCTAssertEqual(MenuBarIconVisibility.change(isEnabled: true, isInstalled: true), .none)
        XCTAssertEqual(MenuBarIconVisibility.change(isEnabled: false, isInstalled: false), .none)
    }

    func testPanelRequestsFallBackToSettingsWithoutAStatusItem() {
        XCTAssertEqual(MenuBarIconVisibility.panelTarget(isEnabled: true, isInstalled: true), .popover)
        XCTAssertEqual(MenuBarIconVisibility.panelTarget(isEnabled: true, isInstalled: false), .settings)
        XCTAssertEqual(MenuBarIconVisibility.panelTarget(isEnabled: false, isInstalled: true), .settings)
        XCTAssertEqual(MenuBarIconVisibility.panelTarget(isEnabled: false, isInstalled: false), .settings)
    }

    func testLaunchSurfacesSettingsOnlyWhenTheMenuBarIconIsHidden() {
        XCTAssertEqual(
            MenuBarIconVisibility.launchPresentation(hasCompletedOnboarding: false, isEnabled: true),
            .onboarding
        )
        XCTAssertEqual(
            MenuBarIconVisibility.launchPresentation(hasCompletedOnboarding: false, isEnabled: false),
            .onboarding
        )
        XCTAssertEqual(
            MenuBarIconVisibility.launchPresentation(hasCompletedOnboarding: true, isEnabled: true),
            .none
        )
        XCTAssertEqual(
            MenuBarIconVisibility.launchPresentation(hasCompletedOnboarding: true, isEnabled: false),
            .settings
        )
    }

    func testSwitchRemovesTheStatusItemAndBringsItBack() {
        let saved = defaults.object(forKey: preferenceKey)
        defer { restore(saved) }
        defaults.set(true, forKey: preferenceKey)

        let statusItems = LegacyStatusItemController()
        statusItems.install(controller: makeController())
        XCTAssertTrue(statusItems.isShowingStatusItem)

        defaults.set(false, forKey: preferenceKey)
        statusItems.refreshStatusItems()
        XCTAssertFalse(statusItems.isShowingStatusItem)
        // A later pass while off must not bring the item back.
        statusItems.refreshStatusItems()
        XCTAssertFalse(statusItems.isShowingStatusItem)

        defaults.set(true, forKey: preferenceKey)
        statusItems.refreshStatusItems()
        XCTAssertTrue(statusItems.isShowingStatusItem)

        defaults.set(false, forKey: preferenceKey)
        statusItems.refreshStatusItems()
        XCTAssertFalse(statusItems.isShowingStatusItem)
    }

    func testInstallWithTheSwitchOffWaitsUntilItIsTurnedOn() {
        let saved = defaults.object(forKey: preferenceKey)
        defer { restore(saved) }
        defaults.set(false, forKey: preferenceKey)

        let statusItems = LegacyStatusItemController()
        statusItems.install(controller: makeController())
        XCTAssertFalse(statusItems.isShowingStatusItem)

        defaults.set(true, forKey: preferenceKey)
        statusItems.refreshStatusItems()
        XCTAssertTrue(statusItems.isShowingStatusItem)

        defaults.set(false, forKey: preferenceKey)
        statusItems.refreshStatusItems()
        XCTAssertFalse(statusItems.isShowingStatusItem)
    }

    func testTurningTheSwitchBackOnRebuildsACleanMergedButton() throws {
        let keys = [
            preferenceKey,
            MenuBarResourcePreferences.arrangementKey,
            MenuBarResourcePreferences.unifiedStyleKey,
            MenuBarResourcePreferences.layoutKey,
            MenuBarResourceLayout.styleOverridesKey,
        ] + MenuBarResource.allCases.map(\.preferenceKey)
        let saved = save(keys: keys)
        defer { restore(saved) }
        defaults.set(true, forKey: preferenceKey)
        defaults.set(MenuBarResourceArrangement.merged.rawValue, forKey: MenuBarResourcePreferences.arrangementKey)
        MenuBarResourcePreferences().saveLayout(MenuBarResourceLayout(columns: [.single(.cpu), .single(.memory)]))

        let statusItems = LegacyStatusItemController()
        // Defers run last-in first-out, so this removes the status items
        // before the saved prefs go back.
        defer {
            defaults.set(false, forKey: preferenceKey)
            statusItems.refreshStatusItems()
        }
        statusItems.install(controller: makeController())
        let firstButton = try XCTUnwrap(statusItems.statusButton)
        XCTAssertTrue(firstButton.subviews.contains { $0 is MenuBarMergedStripView })

        defaults.set(false, forKey: preferenceKey)
        statusItems.refreshStatusItems()
        XCTAssertNil(statusItems.statusButton)
        // Removing the items detaches the merged strip from the old button.
        XCTAssertFalse(firstButton.subviews.contains { $0 is MenuBarMergedStripView })

        defaults.set(true, forKey: preferenceKey)
        statusItems.refreshStatusItems()
        let rebuiltButton = try XCTUnwrap(statusItems.statusButton)
        XCTAssertFalse(rebuiltButton === firstButton)
        let strips = rebuiltButton.subviews.compactMap { $0 as? MenuBarMergedStripView }
        XCTAssertEqual(strips.count, 1)
        XCTAssertEqual(strips.first?.isHidden, false)
        XCTAssertFalse(rebuiltButton.subviews.contains { $0 is MenuBarStackedReadoutView })
    }

    func testTurningTheSwitchOffStopsASpinningIconForGood() throws {
        try XCTSkipIf(
            NSWorkspace.shared.accessibilityDisplayShouldReduceMotion,
            "Reduce Motion keeps the icon still, so there is no spin to stop"
        )
        let keys = [preferenceKey, MenuBarIconStyle.preferenceKey, SwitchFeedbackPreferences.preferenceKey]
        let saved = save(keys: keys)
        defer { restore(saved) }
        defaults.set(true, forKey: preferenceKey)
        defaults.set(MenuBarIconStyle.fan.rawValue, forKey: MenuBarIconStyle.preferenceKey)
        defaults.set(true, forKey: SwitchFeedbackPreferences.preferenceKey)

        let statusItems = LegacyStatusItemController()
        statusItems.install(controller: makeController())
        XCTAssertNotNil(statusItems.statusButton)
        // FakeFanReadingSource reports running fans, so the icon spins.
        XCTAssertTrue(statusItems.iconAnimator.isAnimating)

        defaults.set(false, forKey: preferenceKey)
        statusItems.refreshStatusItems()
        XCTAssertNil(statusItems.statusButton)
        // Stopping the animator redraws the button; that redraw must not
        // spin the timer back up for the item about to leave the menu bar.
        XCTAssertFalse(statusItems.iconAnimator.isAnimating)
    }

    func testHintAndToggleStayOnOneLineInEveryLanguage() {
        let saved = save(keys: [FanBarLanguage.preferenceKey, preferenceKey])
        defer { restore(saved) }
        defaults.set(true, forKey: preferenceKey)

        for language in FanBarLanguage.allCases where language != .system {
            defaults.set(language.rawValue, forKey: FanBarLanguage.preferenceKey)
            let hint = NSHostingView(rootView: MenuBarVisibilityHint().frame(width: 512, alignment: .leading))
            hint.layoutSubtreeIfNeeded()
            // One 11pt line measures 15–16pt; a wrapped row is 28–32pt.
            XCTAssertLessThanOrEqual(hint.fittingSize.height, 20, "Hint wrapped in \(language.rawValue)")

            // The concatenated label must still fit after shrinking to 75%,
            // otherwise SwiftUI truncates the link. The arrow glyph plus its
            // spacing takes 15pt of the row.
            let natural = NSHostingView(rootView: MenuBarVisibilityHint().fixedSize())
            natural.layoutSubtreeIfNeeded()
            let contentWidth = natural.fittingSize.width - 2 * SettingsChrome.rowHorizontalPadding
            let availableWidth = 512 - 2 * SettingsChrome.rowHorizontalPadding
            XCTAssertLessThanOrEqual(
                contentWidth - 15,
                (availableWidth - 15) / 0.75,
                "Hint would truncate in \(language.rawValue)"
            )

            let toggle = NSHostingView(rootView: MenuBarShowIconToggle().frame(width: 512))
            toggle.layoutSubtreeIfNeeded()
            XCTAssertLessThanOrEqual(toggle.fittingSize.height, 52, "Toggle row wrapped in \(language.rawValue)")
        }
    }

    private func makeController() -> FanController {
        let source = FakeFanReadingSource()
        let controller = FanController(
            notificationCenter: nil,
            widgetSnapshotDestination: .disabled,
            makeReadingSource: { source },
            readUsage: { SystemUsage() },
            refreshInterval: nil
        )
        retainedControllers.append(controller)
        return controller
    }

    private func save(keys: [String]) -> [(String, Any?)] {
        keys.map { ($0, defaults.object(forKey: $0)) }
    }

    private func restore(_ saved: [(String, Any?)]) {
        for (key, value) in saved {
            write(value, forKey: key)
        }
    }

    private func restore(_ saved: Any?) {
        write(saved, forKey: preferenceKey)
    }

    private func write(_ value: Any?, forKey key: String) {
        if let value {
            defaults.set(value, forKey: key)
        } else {
            defaults.removeObject(forKey: key)
        }
    }
}
