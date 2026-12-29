import Foundation
import XCTest
@testable import FanBarShared

/// Keeps the German catalog in step with the `fanBarText` / `fanBarFormat`
/// call sites, which are the only source of UI copy.
final class GermanCatalogTests: XCTestCase {
    func testGermanPreferenceUpdatesTextAndFormats() {
        let saved = UserDefaults.standard.object(forKey: FanBarLanguage.preferenceKey)
        defer {
            if let saved {
                UserDefaults.standard.set(saved, forKey: FanBarLanguage.preferenceKey)
            } else {
                UserDefaults.standard.removeObject(forKey: FanBarLanguage.preferenceKey)
            }
        }

        UserDefaults.standard.set(FanBarLanguage.german.rawValue, forKey: FanBarLanguage.preferenceKey)
        XCTAssertEqual(FanBarLanguage.current, .german)
        XCTAssertEqual(FanBarLanguage.german.title, "Deutsch")
        XCTAssertEqual(FanBarLanguage.german.localizationIdentifier, "de")
        XCTAssertEqual(FanBarLanguage.german.locale.identifier, "de")
        XCTAssertEqual(fanBarText("设置", "Settings"), "Einstellungen")
        XCTAssertEqual(fanBarFormat("风扇 %d", "Fan %d", 2), "Lüfter 2")

        UserDefaults.standard.set(FanBarLanguage.english.rawValue, forKey: FanBarLanguage.preferenceKey)
        XCTAssertEqual(fanBarText("设置", "Settings"), "Settings")
    }

    func testSystemLanguageRecognizesGerman() {
        XCTAssertEqual(FanBarLanguage.systemLanguage(
            languageCode: "de", preferredLanguageCode: "en", prefersTraditionalScript: false
        ), .german)
        // The app has no .lproj bundle, so the region-derived locale may be English.
        XCTAssertEqual(FanBarLanguage.systemLanguage(
            languageCode: "en", preferredLanguageCode: "de", prefersTraditionalScript: false
        ), .german)
        XCTAssertEqual(FanBarLanguage.systemLanguage(
            languageCode: "en", preferredLanguageCode: "es", prefersTraditionalScript: false
        ), .english)
    }

    func testGermanControlNoticesDistinguishApprovalAndAutomaticRestore() {
        XCTAssertEqual(
            GermanCatalog.text(for: "Enable and approve the service to continue verifying control."),
            "Aktivieren Sie den Dienst und geben Sie ihn frei, um die Steuerung weiter zu prüfen."
        )
        XCTAssertEqual(GermanCatalog.text(for: "No auto restore"), "Ohne Auto-Rückgabe")
    }

    private var widgetDirectory: URL {
        URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .appendingPathComponent("WidgetExtension")
    }

    func testWidgetDeclaresEveryBundledLocalization() throws {
        let data = try Data(contentsOf: widgetDirectory.appendingPathComponent("Info.plist"))
        let info = try XCTUnwrap(PropertyListSerialization.propertyList(from: data, format: nil) as? [String: Any])
        let declared = try XCTUnwrap(info["CFBundleLocalizations"] as? [String])
        let resources = try FileManager.default.contentsOfDirectory(
            at: widgetDirectory.appendingPathComponent("Resources"), includingPropertiesForKeys: nil
        )
        let locales = resources.filter { $0.pathExtension == "lproj" }.map { $0.deletingPathExtension().lastPathComponent }
        XCTAssertEqual(declared.sorted(), locales.sorted())
    }

    func testGermanWidgetStringsMatchEnglishKeysAndFormats() throws {
        let resources = widgetDirectory.appendingPathComponent("Resources")
        func strings(_ language: String) throws -> [String: String] {
            let data = try Data(contentsOf: resources.appendingPathComponent("\(language).lproj/Localizable.strings"))
            return try XCTUnwrap(
                PropertyListSerialization.propertyList(from: data, format: nil) as? [String: String]
            )
        }
        let english = try strings("en")
        let german = try strings("de")
        XCTAssertEqual(Set(german.keys), Set(english.keys))
        for (key, value) in english {
            let translated = try XCTUnwrap(german[key])
            XCTAssertFalse(translated.isEmpty, key)
            XCTAssertEqual(
                try CatalogCallSites.specifiers(in: translated), try CatalogCallSites.specifiers(in: value), key
            )
        }
    }

    func testEveryCallSiteHasGerman() throws {
        let sites = try CatalogCallSites.scan()
        XCTAssertGreaterThan(sites.count, 200, "call-site scan found too little; check the pattern")
        for site in sites where GermanCatalog.text(for: site.english) == nil {
            XCTFail("No German for \"\(site.english)\" (\(site.location))")
        }
    }

    func testCatalogHasNoStaleEntries() throws {
        let used = Set(try CatalogCallSites.scan().map(\.english))
        XCTAssertEqual(GermanCatalog.strings.count, used.count)
        for key in GermanCatalog.strings.keys where !used.contains(key) {
            XCTFail("Catalog entry no longer used: \"\(key)\"")
        }
    }

    func testFormatSpecifiersMatchEnglish() throws {
        for site in try CatalogCallSites.scan() where site.isFormat {
            guard let translated = GermanCatalog.text(for: site.english) else { continue }
            XCTAssertEqual(
                try CatalogCallSites.specifiers(in: translated), try CatalogCallSites.specifiers(in: site.english),
                "Specifiers differ for \"\(site.english)\" (\(site.location))"
            )
        }
    }
}
