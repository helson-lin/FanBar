import AppKit
import FanBarShared
import SwiftUI
import XCTest
@testable import FanBar

@MainActor
private final class LayoutTestStatusSlot: StatusItemSlot {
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

final class MenuBarResourceLayoutTests: XCTestCase {
    private var defaults = UserDefaults.standard
    private var savedLanguage: Any?

    override func setUpWithError() throws {
        try super.setUpWithError()
        savedLanguage = UserDefaults.standard.object(forKey: FanBarLanguage.preferenceKey)
        UserDefaults.standard.set(FanBarLanguage.english.rawValue, forKey: FanBarLanguage.preferenceKey)
        defaults = try XCTUnwrap(UserDefaults(suiteName: "MenuBarResourceLayoutTests.\(UUID().uuidString)"))
    }

    override func tearDownWithError() throws {
        if let savedLanguage {
            UserDefaults.standard.set(savedLanguage, forKey: FanBarLanguage.preferenceKey)
        } else {
            UserDefaults.standard.removeObject(forKey: FanBarLanguage.preferenceKey)
        }
        try super.tearDownWithError()
    }

    func testParseDeduplicatesCapsAtTwoAndIgnoresUnknownTokens() {
        let columns = MenuBarResourceLayout.parse("cpu+memory+gpu|bogus|cpu|cpuTemperature+externalDriveTemperature|")
        XCTAssertEqual(columns, [
            .stacked(top: .cpu, bottom: .memory),
            .stacked(top: .cpuTemperature, bottom: .externalDriveTemperature),
        ])
        XCTAssertEqual(
            MenuBarResourceLayout(columns: columns).rawValue,
            "cpu+memory|cpuTemperature+externalDriveTemperature"
        )
        XCTAssertTrue(columns[0].isStacked)
        XCTAssertEqual(columns[0].autosaveName, "FanBarResourcePair-cpu-memory")
        XCTAssertEqual(columns[1].resources, [.cpuTemperature, .externalDriveTemperature])
    }

    func testResolveReconcilesBooleanFlagsAndAppendsNewlyEnabledResources() {
        let enabled: [MenuBarResource: Bool] = [
            .cpu: true,
            .memory: false,
            .gpu: true,
            .power: false,
            .cpuTemperature: true,
            .externalDriveTemperature: true,
            .fanSpeed: false,
        ]
        let fromNil = MenuBarResourceLayout.resolve(layoutRaw: nil, enabledResources: enabled)
        XCTAssertEqual(fromNil.columns, [
            .single(.cpu),
            .single(.gpu),
            .single(.cpuTemperature),
            .single(.externalDriveTemperature),
        ])

        let reconciled = MenuBarResourceLayout.resolve(
            layoutRaw: "cpu+memory|cpuTemperature+externalDriveTemperature",
            enabledResources: enabled
        )
        XCTAssertEqual(reconciled.columns, [
            .single(.cpu),
            .stacked(top: .cpuTemperature, bottom: .externalDriveTemperature),
            .single(.gpu),
        ])
    }

    func testPlacingStackingUnstackingRemovingAndMovingColumns() {
        let initial = MenuBarResourceLayout(columns: [.single(.cpu), .single(.memory), .single(.gpu)])

        let stacked = initial.placing(.memory, at: .stackBelow(.cpu))
        XCTAssertEqual(stacked.columns, [.stacked(top: .cpu, bottom: .memory), .single(.gpu)])
        XCTAssertEqual(stacked.partner(of: .cpu), .memory)
        XCTAssertEqual(stacked.partner(of: .memory), .cpu)
        XCTAssertNil(stacked.partner(of: .gpu))

        // Attempting to stack a 3rd item onto a full pair falls back to inserting a single column.
        let safeFallback = stacked.placing(.gpu, at: .stackAbove(.cpu))
        XCTAssertEqual(safeFallback.columns, [.single(.gpu), .stacked(top: .cpu, bottom: .memory)])

        let swapped = stacked.placing(.memory, at: .stackAbove(.cpu))
        XCTAssertEqual(swapped.columns, [.stacked(top: .memory, bottom: .cpu), .single(.gpu)])

        let unstacked = stacked.unstacking(.memory)
        XCTAssertEqual(unstacked.columns, [.single(.cpu), .single(.memory), .single(.gpu)])

        let movedLeft = stacked.movingColumn(containing: .cpu, by: -1)
        XCTAssertEqual(movedLeft?.columns, [.single(.cpu), .single(.memory), .single(.gpu)])

        let movedRight = stacked.movingColumn(containing: .cpu, by: 1)
        XCTAssertEqual(movedRight?.columns, [.single(.memory), .single(.cpu), .single(.gpu)])

        let soloMoved = initial.movingColumn(containing: .cpu, by: 1)
        XCTAssertEqual(soloMoved?.columns, [.single(.memory), .single(.cpu), .single(.gpu)])
        XCTAssertNil(initial.movingColumn(containing: .cpu, by: -1))
        XCTAssertNil(initial.movingColumn(containing: .gpu, by: 1))

        let reordered = initial.placing(.cpu, at: .before(columnIndex: 3))
        XCTAssertEqual(reordered.columns, [.single(.memory), .single(.gpu), .single(.cpu)])

        let added = reordered.adding(.power)
        XCTAssertTrue(added.contains(.power))
        XCTAssertEqual(added.adding(.power), added)

        let removed = added.placing(.power, at: .remove)
        XCTAssertFalse(removed.contains(.power))
        XCTAssertTrue(removed.offscreenResources().contains(.power))
    }

    func testVisibleColumnsDegradeUnavailablePairPartnerToSingleColumn() {
        let layout = MenuBarResourceLayout(columns: [
            .stacked(top: .cpu, bottom: .power),
            .single(.cpuTemperature),
        ])
        let withoutPower = MenuBarResourceSnapshot(power: nil)
        XCTAssertEqual(layout.visibleColumns(for: withoutPower), [.single(.cpu), .single(.cpuTemperature)])

        let withPower = MenuBarResourceSnapshot(power: SystemPowerReadout(watts: 32))
        XCTAssertEqual(layout.visibleColumns(for: withPower), layout.columns)
    }

    func testStyleOverridesRoundTripAndSkipMalformedEntries() {
        let rawOverrides = "cpu:sparkline, badentry, unknown:icon, power:label, fanSpeed:value, gpu:retired"
        let parsed = MenuBarResourceLayout.parseStyleOverrides(rawOverrides)
        XCTAssertEqual(parsed, [.cpu: .sparkline, .power: .label, .fanSpeed: .value])
        XCTAssertEqual(MenuBarResourceLayout.encodeStyleOverrides(parsed), "cpu:sparkline,power:label,fanSpeed:value")

        let prefs = MenuBarResourcePreferences(defaults: defaults)
        prefs.setStyleOverride(.sparkline, for: .cpu)
        prefs.setStyleOverride(.label, for: .memory)
        prefs.setStyleOverride(.value, for: .fanSpeed)
        XCTAssertEqual(prefs.style(.cpu), .sparkline)
        XCTAssertEqual(prefs.style(.memory), .label)
        XCTAssertEqual(prefs.style(.fanSpeed), .value)
        XCTAssertEqual(prefs.style(.gpu), .icon)

        prefs.setStyleOverride(nil, for: .cpu)
        XCTAssertEqual(prefs.style(.cpu), .icon)
        prefs.setStyleOverride(nil, for: .memory)
        prefs.setStyleOverride(nil, for: .fanSpeed)
        XCTAssertNil(defaults.string(forKey: MenuBarResourcePreferences.styleOverridesKey))
    }

    func testDragGeometryHandlesSingleOwnedPairAndFullForeignPair() {
        let size = CGSize(width: 100, height: 22)
        XCTAssertNil(MenuBarLayoutDragGeometry.destination(
            location: CGPoint(x: 50, y: 11), in: .zero, targetColumn: .single(.cpu), targetIndex: 0, dragged: .memory
        ))
        XCTAssertNil(MenuBarLayoutDragGeometry.destination(
            location: CGPoint(x: 50, y: 11), in: size, targetColumn: .single(.cpu), targetIndex: 0, dragged: .cpu
        ))
        XCTAssertEqual(MenuBarLayoutDragGeometry.destination(
            location: CGPoint(x: 10, y: 11), in: size, targetColumn: .single(.cpu), targetIndex: 1, dragged: .memory
        ), .before(columnIndex: 1))
        XCTAssertEqual(MenuBarLayoutDragGeometry.destination(
            location: CGPoint(x: 90, y: 11), in: size, targetColumn: .single(.cpu), targetIndex: 1, dragged: .memory
        ), .before(columnIndex: 2))
        XCTAssertEqual(MenuBarLayoutDragGeometry.destination(
            location: CGPoint(x: 50, y: 5), in: size, targetColumn: .single(.cpu), targetIndex: 1, dragged: .memory
        ), .stackAbove(.cpu))
        XCTAssertEqual(MenuBarLayoutDragGeometry.destination(
            location: CGPoint(x: 50, y: 18), in: size, targetColumn: .single(.cpu), targetIndex: 1, dragged: .memory
        ), .stackBelow(.cpu))

        // Dragging a partner inside its own stacked column can swap or unstack.
        XCTAssertEqual(MenuBarLayoutDragGeometry.destination(
            location: CGPoint(x: 50, y: 4),
            in: size,
            targetColumn: .stacked(top: .cpu, bottom: .memory),
            targetIndex: 0,
            dragged: .memory
        ), .stackAbove(.cpu))

        // Dragging a third item over a full column inserts before or after instead of stacking 3-high.
        XCTAssertEqual(MenuBarLayoutDragGeometry.destination(
            location: CGPoint(x: 40, y: 11),
            in: size,
            targetColumn: .stacked(top: .cpu, bottom: .memory),
            targetIndex: 2,
            dragged: .gpu
        ), .before(columnIndex: 2))
        XCTAssertEqual(MenuBarLayoutDragGeometry.destination(
            location: CGPoint(x: 60, y: 11),
            in: size,
            targetColumn: .stacked(top: .cpu, bottom: .memory),
            targetIndex: 2,
            dragged: .gpu
        ), .before(columnIndex: 3))
    }

    func testInspectorModelFallsBackToGlobalAndTracksOverridesAndExternalDrive() {
        let layout = MenuBarResourceLayout(columns: [
            .stacked(top: .cpuTemperature, bottom: .externalDriveTemperature),
            .single(.power),
        ])
        let snapshot = MenuBarResourceSnapshot(power: SystemPowerReadout(watts: 28))

        let fallback = MenuBarInspectorModel.make(
            selection: .resource(.gpu),
            layout: layout,
            iconStyle: .none,
            styleOverrides: [:],
            snapshot: snapshot
        )
        XCTAssertEqual(fallback.selection, .global)
        XCTAssertFalse(fallback.showsIconAnimationRow)

        let drive = MenuBarInspectorModel.make(
            selection: .resource(.externalDriveTemperature),
            layout: layout,
            iconStyle: .fan,
            styleOverrides: [.externalDriveTemperature: .label],
            snapshot: snapshot
        )
        XCTAssertTrue(drive.showsExternalDrivePicker)
        XCTAssertTrue(drive.canUnstack)
        XCTAssertTrue(drive.hasStyleOverride)
        XCTAssertEqual(drive.styleOverride, .label)
        XCTAssertNil(fallback.styleOverride)
        XCTAssertEqual(drive.partner, .cpuTemperature)
        XCTAssertEqual(drive.layoutBadgeText, "Stacked with CPU highest temperature")
        XCTAssertTrue(drive.canMoveLeft)
        XCTAssertTrue(drive.canMoveRight)

        for resource in MenuBarResource.allCases {
            XCTAssertFalse(MenuBarInspectorModel.sourceNote(for: resource, snapshot: snapshot).isEmpty)
        }
        XCTAssertTrue(MenuBarInspectorModel.sourceNote(for: .power, snapshot: MenuBarResourceSnapshot()).contains("unavailable"))
    }

    private func makeStackedFixture(arrangement: MenuBarResourceArrangement) -> (MenuBarResourcePreferences, MenuBarResourceSnapshot) {
        let prefs = MenuBarResourcePreferences(defaults: defaults)
        defaults.set(arrangement.rawValue, forKey: MenuBarResourcePreferences.arrangementKey)
        prefs.saveLayout(MenuBarResourceLayout(columns: [
            .single(.cpu),
            .stacked(top: .cpuTemperature, bottom: .externalDriveTemperature),
        ]))
        prefs.setStyleOverride(.sparkline, for: .cpu)
        prefs.setStyleOverride(.icon, for: .cpuTemperature)
        prefs.setStyleOverride(.label, for: .externalDriveTemperature)

        var usage = SystemUsage()
        usage.cpuFraction = 0.24
        var snapshot = MenuBarResourceSnapshot(
            usage: usage,
            cpuHistory: [0.1, 0.3, 0.24],
            thermal: MenuBarThermalResources(cpuCelsius: 67, averageFanRPM: 1200, temperatureHistory: [0.4, 0.6], fanHistory: [0.3])
        )
        snapshot.externalDrive = ExternalDriveTemperatureDisplay(name: "GM7", reading: .celsius(41), history: [0.3])
        return (prefs, snapshot)
    }

    @MainActor
    func testStackedPairRendersInMergedModeAndRasterizesOffMainThread() throws {
        let (prefs, snapshot) = makeStackedFixture(arrangement: .merged)
        let composition = MenuBarStatusComposition.make(style: .fan, displayMode: .iconOnly, reading: nil)
        let merged = try XCTUnwrap(MenuBarMergedLayout.makeState(
            displayMode: .iconOnly,
            composition: composition,
            isManual: false,
            snapshot: snapshot,
            preferences: prefs
        ))
        XCTAssertEqual(merged.columns.count, 2)
        XCTAssertEqual(merged.items.count, 3)
        XCTAssertTrue(merged.accessibilityTitle.contains("CPU usage"))
        XCTAssertTrue(merged.accessibilityTitle.contains("GM7"))

        let mergedImage = MenuBarResourceRenderer.renderMergedTailImage(merged)
        let pairImage = MenuBarResourceRenderer.renderStackedPairImage(
            top: merged.items[1], bottom: merged.items[2], fixedSlotWidth: true
        )
        let sparkPairImage = MenuBarResourceRenderer.renderStackedPairImage(
            top: merged.items[0], bottom: merged.items[2], fixedSlotWidth: false
        )
        let valueTop = MenuBarResourceItemContent.make(.cpuTemperature, snapshot: snapshot, style: .value)
        let valueBottom = MenuBarResourceItemContent.make(.externalDriveTemperature, snapshot: snapshot, style: .value)
        let valuePairImage = MenuBarResourceRenderer.renderStackedPairImage(
            top: valueTop, bottom: valueBottom, fixedSlotWidth: true
        )
        XCTAssertLessThan(valuePairImage.size.width, pairImage.size.width)

        let exp = expectation(description: "off-main rasterization")
        DispatchQueue.global(qos: .userInitiated).async {
            for image in [mergedImage, pairImage, sparkPairImage, valuePairImage] {
                XCTAssertNotNil(image.cgImage(forProposedRect: nil, context: nil, hints: nil))
            }
            exp.fulfill()
        }
        wait(for: [exp], timeout: 5)
    }

    @MainActor
    func testSeparateModeUsesColumnAutosaveNameForStackedPair() throws {
        let (prefs, snapshot) = makeStackedFixture(arrangement: .separate)
        var slots: [LayoutTestStatusSlot] = []
        let target = NSObject()
        let items = MenuBarResourceItems(
            preferences: prefs,
            target: target,
            action: #selector(NSObject.description),
            makeSlot: {
                let slot = LayoutTestStatusSlot()
                slots.append(slot)
                return slot
            }
        )
        items.update(snapshot: snapshot, willRemove: { _ in })
        XCTAssertEqual(slots.count, 2)
        let pairSlot = try XCTUnwrap(slots.first { $0.autosaveName == "FanBarResourcePair-cpuTemperature-externalDriveTemperature" })
        XCTAssertEqual(items.resource(for: pairSlot.button), .externalDriveTemperature)
        XCTAssertEqual(pairSlot.button?.image?.isTemplate, true)
    }
}
