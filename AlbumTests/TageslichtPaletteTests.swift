import SwiftUI
import XCTest
@testable import Album

final class TageslichtPaletteTests: XCTestCase {
    @MainActor
    func testIdeasBadgeLayouts() throws {
        for dark in [false, true] {
            let dock = VStack(spacing: 0) {
                ForEach([0, 3, 12, 125], id: \.self) { count in
                    TageslichtDock(selection: .constant(.ideas), ideasCount: count)
                    TageslichtDock(selection: .constant(.plan), ideasCount: count)
                        .frame(width: 305)
                    TageslichtDock(selection: .constant(.ideas), ideasCount: count)
                        .dynamicTypeSize(.accessibility3)
                        .frame(width: 250)
                }
            }
            .frame(width: 375)
            .background(ReiseStil.papier)
            .environment(\.tageslichtPalette, TageslichtPalette(referenceMinute: dark ? 0 : 780))
            .environment(\.colorScheme, dark ? .dark : .light)
            let renderer = ImageRenderer(content: dock)
            renderer.scale = 3
            let image = try XCTUnwrap(renderer.uiImage)
            let attachment = XCTAttachment(image: image, quality: .original)
            attachment.name = dark ? "proof-dunkel" : "proof-hell"
            attachment.lifetime = .keepAlways
            add(attachment)
        }
    }

    func testStopsInterpolationAndNightWrap() {
        let stops: [(Double, Int, Double)] = [
            (300, 0x0B1030, 1), (396, 0x3E3F7F, 0.55), (456, 0x86AEE8, 0.12),
            (540, 0x5EA8FF, 0), (780, 0x3F8FFF, 0), (990, 0x6AA2EA, 0),
            (1092, 0xEE8A5F, 0.08), (1152, 0x5A4A98, 0.45), (1224, 0x1C2965, 0.88),
            (1380, 0x050A1C, 1)
        ]
        for (minute, hex, darkness) in stops {
            let palette = TageslichtPalette(referenceMinute: minute)
            let sky = palette.skyTop.resolve(in: EnvironmentValues())
            XCTAssertEqual(sky.red, Float(hex >> 16) / 255, accuracy: 0.001)
            XCTAssertEqual(sky.green, Float((hex >> 8) & 255) / 255, accuracy: 0.001)
            XCTAssertEqual(sky.blue, Float(hex & 255) / 255, accuracy: 0.001)
            XCTAssertEqual(palette.darkness, darkness, accuracy: 1e-8)
        }
        let quarter = TageslichtPalette(referenceMinute: 324)
        XCTAssertEqual(quarter.darkness, 1 - 0.45 * 0.15625, accuracy: 1e-8)
        XCTAssertEqual(TageslichtPalette(referenceMinute: 0).skyTop, TageslichtPalette(referenceMinute: 1440).skyTop)
    }

    func testSchemeRetainsPreviousChoiceDuringTwilight() {
        let between = TageslichtPalette(referenceMinute: 388)
        XCTAssertEqual(between.scheme(previous: .dark), .dark)
        XCTAssertEqual(between.scheme(previous: .light), .light)
        XCTAssertEqual(TageslichtPalette(referenceMinute: 1330).scheme(previous: .light), .dark)
        XCTAssertEqual(TageslichtPalette(referenceMinute: 540).scheme(previous: .dark), .light)
        XCTAssertNil(TageslichtAppearance.automatic.scheme(automatic: nil))
        XCTAssertEqual(TageslichtAppearance.dark.scheme(automatic: .light), .dark)
        XCTAssertEqual(TageslichtAppearance.light.scheme(automatic: .dark), .light)
    }

    func testAllMinutesAndAppearancesHaveReadableTextAndBoundaries() {
        let environment = EnvironmentValues()
        func luminance(_ color: Color, over background: Double? = nil) -> Double {
            let rgb = color.resolve(in: environment)
            func channel(_ component: Float) -> Double {
                var value = Double(component)
                if let background {
                    value = value * TageslichtPalette.glassOpacity + background * (1 - TageslichtPalette.glassOpacity)
                }
                return value < 0.04045 ? value / 12.92 : pow((value + 0.055) / 1.055, 2.4)
            }
            return 0.2126 * channel(rgb.red) + 0.7152 * channel(rgb.green) + 0.0722 * channel(rgb.blue)
        }
        func ratio(_ a: Double, _ b: Double) -> Double { (max(a, b) + 0.05) / (min(a, b) + 0.05) }
        for minute in 0..<1440 {
            let automatic = TageslichtPalette(referenceMinute: Double(minute))
            for appearance in TageslichtAppearance.allCases {
                let p = TageslichtPalette(referenceMinute: Double(minute), appearance: appearance)
                if appearance != .automatic {
                    XCTAssertEqual(p.darkness, appearance == .dark ? 1 : 0)
                    XCTAssertEqual(p.skyTop, automatic.skyTop)
                    XCTAssertEqual(p.sun, automatic.sun)
                    XCTAssertEqual(p.accent, automatic.accent)
                }
                let context = "\(appearance), Minute \(minute)"
                let surfaces = [luminance(p.page), luminance(p.card), luminance(p.card, over: 0), luminance(p.card, over: 1)]
                for color in [p.ink, p.secondaryInk, p.link, p.success, p.warning, p.outline, p.selection] {
                    let foreground = luminance(color)
                    let minimum = color == p.outline || color == p.selection ? 3.0 : 4.5
                    for background in surfaces {
                        guard ratio(foreground, background) >= minimum else {
                            return XCTFail("Unzureichender Kontrast bei \(context) für \(color)")
                        }
                    }
                }
                XCTAssertGreaterThanOrEqual(ratio(luminance(p.actionText), luminance(p.accent)), 4.5, context)
            }
        }
    }

    func testArcPositionAndTimeAreInverses() {
        let scale = SunArcScale(width: 362)
        XCTAssertEqual(scale.minute(at: -40), 360)
        XCTAssertEqual(scale.minute(at: 181), 870)
        XCTAssertEqual(scale.minute(at: 400), 1380)
        for minute in SunArcScale.range {
            XCTAssertEqual(scale.minute(at: scale.point(at: minute).x), minute)
        }
        XCTAssertEqual(scale.point(at: 230), scale.point(at: 360))
        XCTAssertEqual(scale.point(at: 1400), scale.point(at: 1380))
        XCTAssertEqual(SunArcScale.label(230), "03:50")
    }

    func testSnapHysteresisAndTieBreak() {
        let stops = [350, 620, 600, 600, 1382]
        XCTAssertNil(SunArcScale.snap(589, to: stops, holding: nil))
        XCTAssertEqual(SunArcScale.snap(590, to: stops, holding: nil), 600)
        XCTAssertEqual(SunArcScale.snap(610, to: stops, holding: nil), 600)
        XCTAssertEqual(SunArcScale.snap(614, to: stops, holding: 600), 600)
        XCTAssertEqual(SunArcScale.snap(615, to: stops, holding: 600), 620)
        XCTAssertNil(SunArcScale.snap(360, to: stops, holding: nil))
        XCTAssertNil(SunArcScale.snap(1380, to: stops, holding: nil))
        XCTAssertNil(SunArcScale.snap(600, to: [], holding: 600))
    }
}
