import FanBarShared
import XCTest
@testable import FanBar

final class TemperatureChartScaleTests: XCTestCase {
    func testFittedRangeHugsReadingsOnWholeTens() {
        XCTAssertEqual(TemperatureChartScale.fitted(to: [33, 59, 65]), 20...70)
        XCTAssertEqual(TemperatureChartScale.fitted(to: [41, 44]), 30...70)
        XCTAssertEqual(TemperatureChartScale.fitted(to: []), 20...100)
    }

    func testTicksWidenOnTallRanges() {
        XCTAssertEqual(TemperatureChartScale.ticks(in: 30...70), [30, 40, 50, 60, 70])
        XCTAssertEqual(TemperatureChartScale.ticks(in: 20...100), [20, 40, 60, 80, 100])
    }

    func testFahrenheitScaleFitsRoundTwentiesAndWidensOnTallRanges() {
        XCTAssertEqual(TemperatureChartScale.fitted(to: [100, 122], unit: .fahrenheit), 80...160)
        XCTAssertEqual(TemperatureChartScale.fitted(to: [104, 203], unit: .fahrenheit), 80...220)
        XCTAssertEqual(TemperatureChartScale.fitted(to: [], unit: .fahrenheit), 60...220)

        XCTAssertEqual(
            TemperatureChartScale.ticks(in: 80...160, unit: .fahrenheit),
            [80, 100, 120, 140, 160]
        )
        XCTAssertEqual(
            TemperatureChartScale.ticks(in: 60...220, unit: .fahrenheit),
            [60, 100, 140, 180, 220]
        )
        // 194 °F (90 °C default alert) must clear nearby 200 °F tick so labels never overlap.
        XCTAssertGreaterThan(
            TemperatureChartScale.warningLineClearance(in: 80...220, unit: .fahrenheit),
            abs(200 - 194)
        )
        XCTAssertLessThan(
            TemperatureChartScale.warningLineClearance(in: 80...220, unit: .fahrenheit),
            abs(180 - 194)
        )
    }
}
