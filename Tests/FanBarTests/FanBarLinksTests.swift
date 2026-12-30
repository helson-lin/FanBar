import FanBarShared
import XCTest
@testable import FanBar

/// Links FanBar opens: the repository and the donation checkout.
final class FanBarLinksTests: XCTestCase {
    func testFeedbackOpensAnEmailToTheFeedbackAddress() {
        XCTAssertEqual(FanBarLinks.feedback.absoluteString, "mailto:feedback@jarin.me")
    }

    func testRepositoryLinkOpensGitHub() {
        XCTAssertEqual(FanBarLinks.repository.absoluteString, "https://github.com/helson-lin/FanBar")
    }

    func testMenuBarSettingsLinkOpensTheMenuBarPane() {
        // macOS 26 and later keep the per-app "Allow in the Menu Bar" switch
        // behind "Menu Bar Controls…" in this pane.
        XCTAssertEqual(
            FanBarLinks.menuBarSettings?.absoluteString,
            "x-apple.systempreferences:com.apple.ControlCenter-Settings.extension"
        )
    }

    func testDonationLinkOpensDodoCheckoutOverHTTPS() {
        let url = FanBarLinks.donation
        XCTAssertEqual(url.scheme, "https")
        XCTAssertEqual(url.host, "checkout.dodopayments.com")
        XCTAssertTrue(url.path.hasPrefix("/buy/pdt_"))
    }

    func testUsageStatisticsPrivacyLinkOpensTheDocumentedFieldsInTheReadersLanguage() {
        let base = "https://github.com/helson-lin/FanBar/blob/main/services/update/"
        for language in [FanBarLanguage.chinese, .traditionalChinese, .traditionalChineseTaiwan] {
            XCTAssertEqual(FanBarLinks.usageStatisticsPrivacy(for: language).absoluteString, base + "PRIVACY.zh-CN.md")
        }
        for language in [FanBarLanguage.english, .japanese, .russian, .french, .korean, .german] {
            XCTAssertEqual(FanBarLinks.usageStatisticsPrivacy(for: language).absoluteString, base + "PRIVACY.md")
        }
    }
}
