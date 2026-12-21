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

        XCTAssertEqual(createdSlots.count, MenuBarResource.allCases.count)
        let slotByResource = Dictionary(uniqueKeysWithValues: createdSlots.compactMap { slot -> (MenuBarResource, FakeStatusItemSlot)? in
            guard let resource = manager.resource(for: slot.button) else { return nil }
            return (resource, slot)
        })
        XCTAssertEqual(manager.resource(for: slotByResource[.cpu]?.button)?.panelResource, .cpu)
        XCTAssertEqual(manager.resource(for: slotByResource[.memory]?.button)?.panelResource, .memory)
        XCTAssertEqual(manager.resource(for: slotByResource[.gpu]?.button)?.panelResource, .gpu)
        XCTAssertNil(manager.resource(for: slotByResource[.power]?.button)?.panelResource)
        XCTAssertEqual(manager.resource(for: slotByResource[.cpuTemperature]?.button), .cpuTemperature)
        XCTAssertEqual(manager.resource(for: slotByResource[.externalDriveTemperature]?.button)?.panelResource, .disk)
        XCTAssertNotEqual(slotByResource[.cpuTemperature]?.autosaveName, slotByResource[.externalDriveTemperature]?.autosaveName)
        XCTAssertEqual(manager.resource(for: slotByResource[.fanSpeed]?.button), .fanSpeed)

        for style in MenuBarResourceStyle.allCases {
            defaults.set(style.rawValue, forKey: MenuBarResourcePreferences.unifiedStyleKey)
            manager.update(snapshot: snapshot, willRemove: { _ in })
            XCTAssertEqual(createdSlots.count, MenuBarResource.allCases.count)
            for (resource, slot) in slotByResource {
                let button = try XCTUnwrap(slot.button)
                let content = MenuBarResourceItemContent.make(resource, snapshot: snapshot, style: style)
                let expectedWidth = MenuBarResourceRenderer.slotWidth(for: content)
                XCTAssertEqual(button.title, "")
                XCTAssertEqual(button.imagePosition, .imageOnly)
                XCTAssertEqual(button.imageScaling, .scaleNone)
                XCTAssertEqual(button.image?.isTemplate, true)
                XCTAssertEqual(slot.length, expectedWidth)
                button.frame = NSRect(x: 0, y: 0, width: slot.length, height: 22)
                let drawnRect = try XCTUnwrap(button.cell).imageRect(forBounds: button.bounds)
                XCTAssertEqual(drawnRect.height, MenuBarResourceRenderer.canvasHeight)
                XCTAssertEqual(drawnRect.width, expectedWidth)
            }
            XCTAssertEqual(slotByResource[.cpu]?.button?.accessibilityTitle(), "CPU usage, 24%")
            XCTAssertEqual(slotByResource[.power]?.button?.accessibilityTitle(), "Power 28 watts")
            XCTAssertEqual(slotByResource[.cpuTemperature]?.button?.accessibilityTitle(), "CPU highest temperature, 62°C")
            XCTAssertEqual(slotByResource[.fanSpeed]?.button?.accessibilityTitle(), "Fan speed, 2,000 RPM")
        }
    }

    @MainActor
    func testSeparateModeUsesCompactTwoDigitSlotsAndExpandsOnlyAtThreeDigits() throws {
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

        let singleDigit = makeCustomSnapshot(cpu: 0.05, powerWatts: 8)
        let twoDigit = makeCustomSnapshot(cpu: 0.99, powerWatts: 99)
        let threeDigitLow = makeCustomSnapshot(cpu: 1.0, powerWatts: 120)
        let threeDigitHigh = makeCustomSnapshot(cpu: 1.0, powerWatts: 480)

        for style in MenuBarResourceStyle.allCases {
            defaults.set(style.rawValue, forKey: MenuBarResourcePreferences.unifiedStyleKey)
            manager.update(snapshot: singleDigit, willRemove: { _ in })
            let cpuSlot = try XCTUnwrap(createdSlots.first { manager.resource(for: $0.button) == .cpu })
            let powerSlot = try XCTUnwrap(createdSlots.first { manager.resource(for: $0.button) == .power })
            let cpuSingleLen = cpuSlot.length
            let powerSingleLen = powerSlot.length

            manager.update(snapshot: twoDigit, willRemove: { _ in })
            XCTAssertEqual(cpuSlot.length, cpuSingleLen, "0–99% must not jitter in \(style)")
            XCTAssertEqual(powerSlot.length, powerSingleLen, "1–99 W must not jitter in \(style)")

            manager.update(snapshot: threeDigitLow, willRemove: { _ in })
            let cpuThreeLen = cpuSlot.length
            let powerThreeLen = powerSlot.length
            XCTAssertGreaterThan(cpuThreeLen, cpuSingleLen, "100% must expand slot in \(style)")
            XCTAssertGreaterThan(powerThreeLen, powerSingleLen, ">= 100 W must expand slot in \(style)")

            manager.update(snapshot: threeDigitHigh, willRemove: { _ in })
            XCTAssertEqual(powerSlot.length, powerThreeLen, "100–500 W must stay constant in \(style)")
        }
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
        XCTAssertEqual(createdSlots.count, MenuBarResource.allCases.count)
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
        XCTAssertEqual(removedButtons.count, MenuBarResource.allCases.count - 1)
        XCTAssertTrue(createdSlots.allSatisfy(\.removed))

        // Switching back to Separate restores all items with stable autosave names.
        defaults.set(MenuBarResourceArrangement.separate.rawValue, forKey: MenuBarResourcePreferences.arrangementKey)
        manager.update(snapshot: fullSnapshot, willRemove: { removedButtons.append($0) })
        XCTAssertEqual(createdSlots.count, MenuBarResource.allCases.count * 2)
        let restoredNames = Set(createdSlots.suffix(MenuBarResource.allCases.count).compactMap(\.autosaveName))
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
        makeCustomSnapshot(cpu: 0.24, powerWatts: powerWatts)
    }

    private func makeCustomSnapshot(cpu: Double, powerWatts: Double?) -> MenuBarResourceSnapshot {
        var usage = SystemUsage()
        usage.cpuFraction = cpu
        usage.gpuFraction = 0.12
        usage.memory = MemoryBreakdown(
            appBytes: 73,
            cachedBytes: 0,
            compressedBytes: 0,
            totalBytes: 100,
            swapUsedBytes: nil
        )
        var thermal = MenuBarThermalResources()
        thermal.record(
            thermal: ThermalReading(sampledAt: Date(), cpuCelsius: 55, gpuCelsius: nil, cpuHottestCelsius: 62),
            fans: [FanReading(index: 0, minimumRPM: 1_000, currentRPM: 2_000, maximumRPM: 6_000, isManual: false)]
        )
        return MenuBarResourceSnapshot(
            usage: usage,
            power: SystemPowerReadout(watts: powerWatts),
            cpuHistory: [0.15, cpu],
            memoryHistory: [0.71, 0.73],
            gpuHistory: [0.10, 0.12],
            powerHistory: powerWatts == nil ? [] : [0.4, 0.56],
            thermal: thermal
        )
    }
}
