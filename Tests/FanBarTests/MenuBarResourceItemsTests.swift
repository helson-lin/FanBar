import AppKit
import FanBarShared
import XCTest
@testable import FanBar

@MainActor
private final class FakeStatusItemSlot: StatusItemSlot {
    let fakeButton = NSStatusBarButton(frame: NSRect(x: 0, y: 0, width: 60, height: 22))
    var length: CGFloat = NSStatusItem.variableLength
    var isVisible = false
    private(set) var autosaveName: String?
    private(set) var removed = false

    var button: NSStatusBarButton? { fakeButton }

    func setAutosaveName(_ name: String) {
        autosaveName = name
    }

    func remove() {
        removed = true
    }
}

final class MenuBarResourceItemsTests: XCTestCase {
    private var defaults = UserDefaults.standard
    private var savedLanguage: Any?

    override func setUpWithError() throws {
        try super.setUpWithError()
        savedLanguage = UserDefaults.standard.object(forKey: FanBarLanguage.preferenceKey)
        UserDefaults.standard.set(FanBarLanguage.english.rawValue, forKey: FanBarLanguage.preferenceKey)
        defaults = try XCTUnwrap(UserDefaults(suiteName: "MenuBarResourceItemsTests.\(UUID().uuidString)"))
    }

    override func tearDownWithError() throws {
        if let savedLanguage {
            UserDefaults.standard.set(savedLanguage, forKey: FanBarLanguage.preferenceKey)
        } else {
            UserDefaults.standard.removeObject(forKey: FanBarLanguage.preferenceKey)
        }
        try super.tearDownWithError()
    }

    @MainActor
    func testSeparateModeSupportsAllFourStylesAndPanelFocus() throws {
        var createdSlots: [FakeStatusItemSlot] = []
        let target = NSObject()
        let manager = MenuBarResourceItems(
            preferences: MenuBarResourcePreferences(defaults: defaults),
            target: target,
            action: #selector(NSObject.description),
            makeSlot: {
                let slot = FakeStatusItemSlot()
                createdSlots.append(slot)
                return slot
            }
        )
        enableAllResources(arrangement: .separate, style: .sparkline)
        let snapshot = makeSnapshot(powerWatts: 28)
        manager.update(snapshot: snapshot, willRemove: { _ in })

        XCTAssertEqual(createdSlots.count, 4)
        for slot in createdSlots {
            let button = try XCTUnwrap(slot.button)
            let resource = try XCTUnwrap(manager.resource(for: button))
            let expectedSlotWidth = MenuBarResourceRenderer.slotWidth(for: resource, style: .sparkline)
            XCTAssertEqual(button.title, "")
            XCTAssertEqual(button.imagePosition, .imageOnly)
            XCTAssertEqual(button.imageScaling, .scaleNone)
            XCTAssertEqual(button.image?.isTemplate, true)
            XCTAssertEqual(slot.length, ceil((button.image?.size.width ?? 0) + 6))
            button.frame = NSRect(x: 0, y: 0, width: slot.length, height: 22)
            let drawnRect = try XCTUnwrap(button.cell).imageRect(forBounds: button.bounds)
            XCTAssertEqual(drawnRect.height, MenuBarResourceRenderer.canvasHeight)
            XCTAssertEqual(drawnRect.width, expectedSlotWidth)
        }

        let buttonByResource = Dictionary(uniqueKeysWithValues: createdSlots.compactMap { slot -> (MenuBarResource, NSStatusBarButton)? in
            guard let button = slot.button, let resource = manager.resource(for: button) else { return nil }
            return (resource, button)
        })
        XCTAssertEqual(manager.resource(for: buttonByResource[.cpu])?.panelResource, .cpu)
        XCTAssertEqual(manager.resource(for: buttonByResource[.memory])?.panelResource, .memory)
        XCTAssertEqual(manager.resource(for: buttonByResource[.gpu])?.panelResource, .gpu)
        XCTAssertNil(manager.resource(for: buttonByResource[.power])?.panelResource)

        defaults.set(MenuBarResourceStyle.stacked.rawValue, forKey: MenuBarResourcePreferences.unifiedStyleKey)
        manager.update(snapshot: snapshot, willRemove: { _ in })
        XCTAssertEqual(createdSlots.count, 4)
        XCTAssertEqual(buttonByResource[.cpu]?.imagePosition, .imageOnly)
        XCTAssertEqual(buttonByResource[.cpu]?.title, "")

        defaults.set(MenuBarResourceStyle.icon.rawValue, forKey: MenuBarResourcePreferences.unifiedStyleKey)
        manager.update(snapshot: snapshot, willRemove: { _ in })
        XCTAssertEqual(buttonByResource[.cpu]?.imageScaling, .scaleProportionallyDown)
        XCTAssertEqual(buttonByResource[.cpu]?.imagePosition, .imageLeading)
        XCTAssertEqual(buttonByResource[.cpu]?.title, "24%")
        XCTAssertEqual(buttonByResource[.power]?.title, "28 W")

        defaults.set(MenuBarResourceStyle.label.rawValue, forKey: MenuBarResourcePreferences.unifiedStyleKey)
        manager.update(snapshot: snapshot, willRemove: { _ in })
        XCTAssertEqual(buttonByResource[.cpu]?.imagePosition, .noImage)
        XCTAssertEqual(buttonByResource[.cpu]?.title, "CPU 24%")
        XCTAssertEqual(buttonByResource[.power]?.title, "PWR 28 W")
    }

    @MainActor
    func testSwitchingToMergedAndUnavailablePowerInvokeWillRemove() throws {
        var createdSlots: [FakeStatusItemSlot] = []
        let target = NSObject()
        let manager = MenuBarResourceItems(
            preferences: MenuBarResourcePreferences(defaults: defaults),
            target: target,
            action: #selector(NSObject.description),
            makeSlot: {
                let slot = FakeStatusItemSlot()
                createdSlots.append(slot)
                return slot
            }
        )
        enableAllResources(arrangement: .separate, style: .icon)
        let fullSnapshot = makeSnapshot(powerWatts: 28)
        var removedButtons: [NSStatusBarButton] = []
        manager.update(snapshot: fullSnapshot, willRemove: { removedButtons.append($0) })
        XCTAssertEqual(createdSlots.count, 4)
        XCTAssertTrue(removedButtons.isEmpty)

        // Losing power removes only the power slot and runs willRemove first.
        let powerButton = try XCTUnwrap(createdSlots.first { manager.resource(for: $0.button) == .power }?.button)
        manager.update(snapshot: makeSnapshot(powerWatts: nil), willRemove: { removedButtons.append($0) })
        XCTAssertEqual(removedButtons.count, 1)
        XCTAssertTrue(removedButtons[0] === powerButton)
        XCTAssertNil(manager.resource(for: powerButton))

        // Switching to Merged removes all remaining independent items.
        removedButtons.removeAll()
        defaults.set(MenuBarResourceArrangement.merged.rawValue, forKey: MenuBarResourcePreferences.arrangementKey)
        manager.update(snapshot: fullSnapshot, willRemove: { removedButtons.append($0) })
        XCTAssertEqual(removedButtons.count, 3)
        XCTAssertTrue(createdSlots.allSatisfy(\.removed))

        // Switching back to Separate restores all 4 items with stable autosave names.
        defaults.set(MenuBarResourceArrangement.separate.rawValue, forKey: MenuBarResourcePreferences.arrangementKey)
        manager.update(snapshot: fullSnapshot, willRemove: { removedButtons.append($0) })
        XCTAssertEqual(createdSlots.count, 8)
        let restoredNames = Set(createdSlots.suffix(4).compactMap(\.autosaveName))
        XCTAssertEqual(restoredNames, Set(MenuBarResource.allCases.map(MenuBarResourceItems.autosaveName(for:))))
    }

    @MainActor
    func testAvailabilityRecoveryPreservesDraggedOutVisibilityUntilUserRetogglesSwitch() {
        var nextDefaultVisibility = false
        var createdSlots: [FakeStatusItemSlot] = []
        let target = NSObject()
        let manager = MenuBarResourceItems(
            preferences: MenuBarResourcePreferences(defaults: defaults),
            target: target,
            action: #selector(NSObject.description),
            makeSlot: {
                let slot = FakeStatusItemSlot()
                slot.isVisible = nextDefaultVisibility
                createdSlots.append(slot)
                return slot
            }
        )

        // User toggles Power from off -> on: forces visibility on even if previously hidden.
        defaults.set(MenuBarResourceArrangement.separate.rawValue, forKey: MenuBarResourcePreferences.arrangementKey)
        defaults.set(true, forKey: MenuBarResource.power.preferenceKey)
        manager.update(snapshot: makeSnapshot(powerWatts: 28), willRemove: { _ in })
        XCTAssertEqual(createdSlots.count, 1)
        XCTAssertTrue(createdSlots[0].isVisible)

        // Power becomes unavailable (removed), then recovers while switch stayed on:
        // must NOT force isVisible = true over an autosaved ⌘-dragged-out hidden state.
        manager.update(snapshot: makeSnapshot(powerWatts: nil), willRemove: { _ in })
        XCTAssertTrue(createdSlots[0].removed)
        nextDefaultVisibility = false
        manager.update(snapshot: makeSnapshot(powerWatts: 30), willRemove: { _ in })
        XCTAssertEqual(createdSlots.count, 2)
        XCTAssertFalse(createdSlots[1].isVisible)

        // User turns Power off and back on: forces visibility back to true.
        defaults.set(false, forKey: MenuBarResource.power.preferenceKey)
        manager.update(snapshot: makeSnapshot(powerWatts: 30), willRemove: { _ in })
        defaults.set(true, forKey: MenuBarResource.power.preferenceKey)
        manager.update(snapshot: makeSnapshot(powerWatts: 30), willRemove: { _ in })
        XCTAssertEqual(createdSlots.count, 3)
        XCTAssertTrue(createdSlots[2].isVisible)
    }

    @MainActor
    func testPendingForceVisibleSurvivesMergedToggleAndDelayedPowerAvailability() {
        let nextDefaultVisibility = false
        var createdSlots: [FakeStatusItemSlot] = []
        let target = NSObject()
        let manager = MenuBarResourceItems(
            preferences: MenuBarResourcePreferences(defaults: defaults),
            target: target,
            action: #selector(NSObject.description),
            makeSlot: {
                let slot = FakeStatusItemSlot()
                slot.isVisible = nextDefaultVisibility
                createdSlots.append(slot)
                return slot
            }
        )

        // Toggling CPU on (and GPU on then off) while in Merged keeps only CPU's
        // pending forceVisible until arrangement switches back to Separate.
        defaults.set(MenuBarResourceArrangement.merged.rawValue, forKey: MenuBarResourcePreferences.arrangementKey)
        defaults.set(true, forKey: MenuBarResource.cpu.preferenceKey)
        defaults.set(true, forKey: MenuBarResource.gpu.preferenceKey)
        manager.update(snapshot: makeSnapshot(powerWatts: nil), willRemove: { _ in })
        defaults.set(false, forKey: MenuBarResource.gpu.preferenceKey)
        manager.update(snapshot: makeSnapshot(powerWatts: nil), willRemove: { _ in })
        XCTAssertTrue(createdSlots.isEmpty)

        // Toggling Power on in Separate before PSTR arrives preserves forceVisible
        // until the first valid power reading creates the slot.
        defaults.set(MenuBarResourceArrangement.separate.rawValue, forKey: MenuBarResourcePreferences.arrangementKey)
        defaults.set(true, forKey: MenuBarResource.power.preferenceKey)
        manager.update(snapshot: makeSnapshot(powerWatts: nil), willRemove: { _ in })
        XCTAssertEqual(createdSlots.count, 1)
        XCTAssertEqual(createdSlots[0].autosaveName, MenuBarResourceItems.autosaveName(for: .cpu))
        XCTAssertTrue(createdSlots[0].isVisible)

        manager.update(snapshot: makeSnapshot(powerWatts: 28), willRemove: { _ in })
        XCTAssertEqual(createdSlots.count, 2)
        XCTAssertEqual(createdSlots[1].autosaveName, MenuBarResourceItems.autosaveName(for: .power))
        XCTAssertTrue(createdSlots[1].isVisible)

        // Once consumed, a subsequent availability bounce respects dragged-out state.
        manager.update(snapshot: makeSnapshot(powerWatts: nil), willRemove: { _ in })
        manager.update(snapshot: makeSnapshot(powerWatts: 30), willRemove: { _ in })
        XCTAssertEqual(createdSlots.count, 3)
        XCTAssertFalse(createdSlots[2].isVisible)
    }

    private func enableAllResources(
        arrangement: MenuBarResourceArrangement,
        style: MenuBarResourceStyle
    ) {
        defaults.set(arrangement.rawValue, forKey: MenuBarResourcePreferences.arrangementKey)
        defaults.set(style.rawValue, forKey: MenuBarResourcePreferences.unifiedStyleKey)
        for resource in MenuBarResource.allCases {
            defaults.set(true, forKey: resource.preferenceKey)
        }
    }

    private func makeSnapshot(powerWatts: Double?) -> MenuBarResourceSnapshot {
        var usage = SystemUsage()
        usage.cpuFraction = 0.24
        usage.gpuFraction = 0.12
        usage.memory = MemoryBreakdown(
            appBytes: 73,
            cachedBytes: 0,
            compressedBytes: 0,
            totalBytes: 100,
            swapUsedBytes: nil
        )
        return MenuBarResourceSnapshot(
            usage: usage,
            power: SystemPowerReadout(watts: powerWatts),
            cpuHistory: [0.15, 0.24],
            memoryHistory: [0.71, 0.73],
            gpuHistory: [0.10, 0.12],
            powerHistory: powerWatts == nil ? [] : [0.4, 0.56]
        )
    }
}
