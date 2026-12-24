import XCTest
@testable import Album

final class TageslichtPaletteTests: XCTestCase {
    func testAllReferenceSupportValuesArePresent() {
        XCTAssertEqual(TageslichtPalette.stops.map { Int($0.minute) }, [300, 396, 456, 540, 780, 990, 1092, 1152, 1224, 1380])
        XCTAssertEqual(TageslichtPalette(minute: 540).darkness, 0, accuracy: 0.001)
        XCTAssertEqual(TageslichtPalette(minute: 300).darkness, 1, accuracy: 0.001)
    }

    func testAutomaticAndFixedAppearancesKeepTextContrastAcrossEveryMinute() {
        for minute in 0..<1440 {
            let automatic = TageslichtPalette(minute: minute)
            XCTAssertGreaterThanOrEqual(automatic.ink.contrastRatio(with: automatic.card), 4.5, "Ink contrast at minute \(minute)")
            XCTAssertGreaterThanOrEqual(automatic.secondaryInk.contrastRatio(with: automatic.card), 4.5, "Secondary contrast at minute \(minute)")
            XCTAssertGreaterThanOrEqual(automatic.actionInk.contrastRatio(with: automatic.accent), 4.5, "Action contrast at minute \(minute)")
            let light = TageslichtPalette(minute: minute, appearance: .light)
            let dark = TageslichtPalette(minute: minute, appearance: .dark)
            XCTAssertEqual(light.darkness, 0)
            XCTAssertEqual(dark.darkness, 1)
            XCTAssertGreaterThanOrEqual(light.ink.contrastRatio(with: light.card), 4.5)
            XCTAssertGreaterThanOrEqual(dark.ink.contrastRatio(with: dark.card), 4.5)
        }
    }

    func testSunAndSkyContinueFollowingTimeWhenAppearanceIsFixed() {
        let morning = TageslichtPalette(minute: 8 * 60, appearance: .dark)
        let night = TageslichtPalette(minute: 22 * 60, appearance: .dark)
        XCTAssertNotEqual(morning.skyTop, night.skyTop)
        XCTAssertNotEqual(morning.sun, night.sun)
        XCTAssertEqual(morning.darkness, 1)
        XCTAssertEqual(night.darkness, 1)
    }

    func testPaletteClosesOverMidnightAtNightAndMapsSunHoursSeasonally() {
        XCTAssertEqual(TageslichtPalette(minute: 0).darkness, TageslichtPalette.stops.last!.darkness, accuracy: 0.001)
        let solar = TripSolarTimes(sunriseMinute: 360, sunsetMinute: 1080, isPolarDay: false, isPolarNight: false)
        XCTAssertEqual(TageslichtPalette.referenceMinute(minute: 360, solarTimes: solar), 456)
        XCTAssertEqual(TageslichtPalette.referenceMinute(minute: 1080, solarTimes: solar), 1152)
        XCTAssertEqual(TageslichtPalette.referenceMinute(minute: 720, solarTimes: nil), 720)
    }
}
