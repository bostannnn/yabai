import SwiftUI
import Testing
@testable import YabaiUI

@MainActor struct LoopMenuRenderTest {
    @Test func menuFitsItsLongestRow() throws {
        func width(_ titles: [String], height: CGFloat? = nil) throws -> Int {
            let choices = titles.map { LoopMenuChoice($0, count: "8", selected: false, identifier: $0) {} }
            let menu = KitMenuContent(width: nil, rows: LoopMenuRows(choices: choices, dismiss: {}))
            let renderer = ImageRenderer(content: menu.appTheme(DesignTokens.paper))
            renderer.proposedSize = .init(width: 400, height: height)
            let image = try #require(renderer.cgImage)
            if let height { #expect(image.height == Int(height)) }
            return image.width
        }
        #expect(try width(["All"]) == 214)
        let medium = try width(["All", "Northern Passage Press"])
        #expect(medium > 214 && medium < 320)
        #expect(try width(["Northern Passage Press"]) == medium)
        #expect(try width(Array(repeating: "Northern Passage Press", count: 15), height: 190) == medium)
        #expect(try width(["All", String(repeating: "Passage ", count: 10)]) == 320)
    }

    @Test func groundFillsTheCornersAndOnlySolidPanelsHaveAnEdge() throws {
        for theme in [DesignTokens.graphite, DesignTokens.paper, DesignTokens.highContrast, DesignTokens.oled] {
            let renderer = ImageRenderer(content: LoopMenuGround().frame(width: 214, height: 80).appTheme(theme))
            let image = try #require(renderer.cgImage)
            let data = try #require(image.dataProvider?.data)
            let pixels = try #require(CFDataGetBytePtr(data))
            func pixel(_ x: Int, _ y: Int) -> [UInt8] {
                let offset = y * image.bytesPerRow + x * image.bitsPerPixel / 8
                return (0..<4).map { pixels[offset + $0] }
            }
            for x in [0, image.width - 1] {
                for y in [0, image.height - 1] { #expect(pixel(x, y).last == 255) }
            }
            let edge = pixel(100, 0) != pixel(100, 10)
            #expect(edge == (theme.id == .oled || theme.id == DesignTokens.highContrast.id))
        }
    }

    @Test func countAndNameShareTheirFirstBaseline() throws {
        // A two-line name makes centre alignment unambiguous. Both glyphs have flat feet.
        let choice = LoopMenuChoice("H\nH", count: "1", selected: false, identifier: "id") {}
        let renderer = ImageRenderer(content: LoopMenuRows(choices: [choice], dismiss: {}).appTheme(DesignTokens.paper))
        renderer.scale = 3
        let image = try #require(renderer.cgImage)
        let data = try #require(image.dataProvider?.data)
        let pixels = try #require(CFDataGetBytePtr(data))
        func bottom(_ range: Range<Int>) -> Int? {
            (0..<(image.height / 2)).last { y in
                range.contains { x in pixels[y * image.bytesPerRow + x * image.bitsPerPixel / 8 + 3] > 100 }
            }
        }
        let split = 3 * Int(AppLayout.headingGap + AppLayout.choiceRowInset + 15)
        let name = try #require(bottom(0..<split))
        let count = try #require(bottom(split..<image.width))
        #expect(abs(name - count) <= 3)
    }

    @Test func rowsGrowAtLargeTypeAndUseTheTheme() throws {
        let choices = [
            LoopMenuChoice("All books", count: "1,474", selected: false, identifier: "all") {},
            LoopMenuChoice("In progress", count: "8", selected: true, identifier: "reading") {},
            LoopMenuChoice("Not started", count: "1,400", selected: false, identifier: "new") {},
            LoopMenuChoice("On this device", count: "0", selected: false, enabled: false, identifier: "local") {},
            LoopMenuChoice("Harbour Press and the Northern Passage Library", count: "474", selected: false,
                           divider: true, identifier: "server") {}
        ]
        for theme in [DesignTokens.graphite, DesignTokens.paper, DesignTokens.highContrast, DesignTokens.oled] {
            var previous = 0
            for size in [DynamicTypeSize.large, .accessibility3] {
                let rows = LoopMenuRows(choices: choices, dismiss: {}).frame(width: 290)
                    .appTheme(theme).environment(\.dynamicTypeSize, size)
                    // macOS ScaledMetric stays at 1. Supply the scale received from appDynamicType on iOS.
                    .environment(\.appTypeScale, size.isAccessibilitySize ? 2 : 1)
                let renderer = ImageRenderer(content: rows)
                let image = try #require(renderer.cgImage)
                #expect(image.width == 290)
                #expect(image.height >= 48 * choices.count + 33)
                #expect(image.height > previous)
                previous = image.height
            }
        }
    }
}
