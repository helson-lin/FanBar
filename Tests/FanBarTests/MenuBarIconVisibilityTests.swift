import AppKit
import FanBarShared
import XCTest
@testable import FanBar

/// The master switch that takes every FanBar item out of the menu bar.
@MainActor
final class MenuBarIconVisibilityTests: XCTestCase {
    private let defaults = UserDefaults.standard
    private let preferenceKey = MenuBarIconVisibility.preferenceKey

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

    private func makeController() -> FanController {
        let source = FakeFanReadingSource()
        return FanController(
            notificationCenter: nil,
            widgetSnapshotDestination: .disabled,
            makeReadingSource: { source },
            readUsage: { SystemUsage() },
            refreshInterval: nil
        )
    }

    private func restore(_ saved: Any?) {
        if let saved {
            defaults.set(saved, forKey: preferenceKey)
        } else {
            defaults.removeObject(forKey: preferenceKey)
        }
    }
}
