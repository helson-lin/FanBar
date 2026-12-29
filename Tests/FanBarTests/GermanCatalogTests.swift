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
        XCTAssertEqual(FanBarLanguage.german.locale.languageCode, "de")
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

    func testGermanWidgetStringsMatchEnglishKeysAndFormats() throws {
        let root = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
        let resources = root.appendingPathComponent("WidgetExtension/Resources")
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
