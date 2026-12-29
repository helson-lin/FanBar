import FanBarShared
import XCTest

final class FanBarWidgetSnapshotTests: XCTestCase {
    private func makeTemporaryContainer() throws -> URL {
        let directory = FileManager.default.temporaryDirectory
            .appendingPathComponent("FanBarWidgetSnapshotTests-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        return directory
    }

    func testSnapshotRoundTripsThroughContainerDirectory() throws {
        let container = try makeTemporaryContainer()
        defer { try? FileManager.default.removeItem(at: container) }

        let snapshot = FanBarWidgetSnapshot(
            updatedAt: Date(timeIntervalSince1970: 1_700_000_000),
            fans: [
                FanBarWidgetSnapshot.Fan(
                    index: 0,
                    currentRPM: 2_100,
                    minimumRPM: 1_200,
                    maximumRPM: 5_000,
                    isManual: true
                )
            ],
            cpuCelsius: 62.5,
            mode: .fixed,
            isAvailable: true,
            language: .traditionalChinese,
            temperatureUnit: .fahrenheit
        )

        try snapshot.save(containerDirectory: container)

        XCTAssertEqual(FanBarWidgetSnapshot.load(containerDirectory: container), snapshot)
        XCTAssertEqual(FanBarWidgetSnapshot.loadForDisplay(containerDirectory: container), snapshot)
        XCTAssertTrue(snapshot.isPublished)
    }

    func testMissingSnapshotFileReturnsNil() throws {
        let container = try makeTemporaryContainer()
        defer { try? FileManager.default.removeItem(at: container) }

        XCTAssertNil(FanBarWidgetSnapshot.load(containerDirectory: container))
        XCTAssertEqual(FanBarWidgetSnapshot.loadResult(containerDirectory: container), .missing)
        assertShowsNoReadings(container)
    }

    func testSampleValuesAppearOnlyInTheGallery() throws {
        let container = try makeTemporaryContainer()
        defer { try? FileManager.default.removeItem(at: container) }

        let gallery = FanBarWidgetSnapshot.loadForDisplay(inGallery: true, containerDirectory: container)
        XCTAssertTrue(gallery.isAvailable)
        XCTAssertFalse(gallery.fans.isEmpty)
        XCTAssertEqual(gallery.language, .current)
        assertShowsNoReadings(container)

        let published = FanBarWidgetSnapshot(
            fans: [], cpuCelsius: 51, mode: .fixed, isAvailable: true, language: .english
        )
        try published.save(containerDirectory: container)
        XCTAssertEqual(FanBarWidgetSnapshot.loadForDisplay(inGallery: true, containerDirectory: container), published)
    }

    /// A placed widget must never pass sample numbers off as readings.
    private func assertShowsNoReadings(_ container: URL, line: UInt = #line) {
        let shown = FanBarWidgetSnapshot.loadForDisplay(containerDirectory: container)
        XCTAssertFalse(shown.isAvailable, line: line)
        XCTAssertFalse(shown.isPublished, line: line)
        XCTAssertTrue(shown.fans.isEmpty, line: line)
        XCTAssertNil(shown.cpuCelsius, line: line)
        XCTAssertEqual(shown.language, .current, line: line)
    }

    func testInvalidSnapshotDataIsIgnored() throws {
        let container = try makeTemporaryContainer()
        defer { try? FileManager.default.removeItem(at: container) }

        let storageDirectory = container.appendingPathComponent("Library/Application Support", isDirectory: true)
        try FileManager.default.createDirectory(at: storageDirectory, withIntermediateDirectories: true)
        let storageURL = storageDirectory.appendingPathComponent("fanbar-widget-snapshot.json")
        try Data("not-json".utf8).write(to: storageURL)

        XCTAssertNil(FanBarWidgetSnapshot.load(containerDirectory: container))
        XCTAssertEqual(FanBarWidgetSnapshot.loadResult(containerDirectory: container), .failure)
        assertShowsNoReadings(container)
    }

    func testSaveIntoUnwritableContainerSurfacesError() throws {
        // A file (not a directory) at the container path can never be
        // resolved into a writable "Library/Application Support" subdirectory,
        // so `save` must throw rather than silently succeed.
        let container = FileManager.default.temporaryDirectory
            .appendingPathComponent("FanBarWidgetSnapshotTests-unwritable-\(UUID().uuidString)")
        try Data().write(to: container)
        defer { try? FileManager.default.removeItem(at: container) }

        let snapshot = FanBarWidgetSnapshot(
            fans: [],
            cpuCelsius: nil,
            mode: .automatic,
            isAvailable: true,
            language: .english
        )

        XCTAssertThrowsError(try snapshot.save(containerDirectory: container)) { error in
            guard case .writeFailed(let reason)? = error as? FanBarWidgetSnapshotError else {
                return XCTFail("expected .writeFailed, got \(error)")
            }
            // The reason must name the path so a failure in a shipped build is
            // actionable from the log alone.
            XCTAssertTrue(reason.contains(container.lastPathComponent), reason)
        }
    }

    func testLegacySnapshotWithoutLanguageStillDecodes() throws {
        let json = """
        {"updatedAt":0,"fans":[],"mode":"automatic","isAvailable":true,"isEnglish":true}
        """
        let snapshot = try JSONDecoder().decode(FanBarWidgetSnapshot.self, from: Data(json.utf8))
        XCTAssertEqual(snapshot.language, .english)
        XCTAssertEqual(snapshot.temperatureUnit, .celsius)
    }

    func testDisplayContentEqualityTracksDisplayedDegreesAndPreferences() {
        func make(
            updatedAt: Date = Date(timeIntervalSince1970: 100),
            cpuCelsius: Double? = 65.0,
            language: FanBarLanguage = .english,
            unit: FanBarTemperatureUnit = .celsius
        ) -> FanBarWidgetSnapshot {
            FanBarWidgetSnapshot(
                updatedAt: updatedAt,
                fans: [FanBarWidgetSnapshot.Fan(index: 0, currentRPM: 1_800, minimumRPM: 1_200, maximumRPM: 5_000, isManual: false)],
                cpuCelsius: cpuCelsius,
                mode: .automatic,
                isAvailable: true,
                language: language,
                temperatureUnit: unit
            )
        }

        // Timestamp changes alone do not count as a display-content change.
        XCTAssertTrue(make(updatedAt: Date(timeIntervalSince1970: 100)).hasSameDisplayContent(
            as: make(updatedAt: Date(timeIntervalSince1970: 200))
        ))
        // Sub-degree Celsius noise that stays at 65°C is ignored in Celsius,
        // but 65.0°C (149°F) vs 65.4°C (150°F) changes the rendered Fahrenheit integer.
        XCTAssertTrue(make(cpuCelsius: 65.0, unit: .celsius).hasSameDisplayContent(
            as: make(cpuCelsius: 65.4, unit: .celsius)
        ))
        XCTAssertFalse(make(cpuCelsius: 65.0, unit: .fahrenheit).hasSameDisplayContent(
            as: make(cpuCelsius: 65.4, unit: .fahrenheit)
        ))
        XCTAssertFalse(make(unit: .celsius).hasSameDisplayContent(as: make(unit: .fahrenheit)))
        XCTAssertFalse(make(language: .english).hasSameDisplayContent(as: make(language: .japanese)))
    }
}
