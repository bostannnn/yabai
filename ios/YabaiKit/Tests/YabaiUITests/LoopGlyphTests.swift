import SwiftUI
import Testing
@testable import YabaiUI

struct LoopGlyphTests {
    @Test func pileNumberUsesTheLoopGlyph() throws {
        let glyph = try #require(LoopPaths.data["pileN"])
        let icon = AppIcons.PileN.definition
        #expect(icon.data == glyph)
        #expect(icon.stroke == 1.9)
        #expect(icon.fill == nil)
    }

    @Test func loopInventoryUsesValidPaths() throws {
        for (key, source) in LoopPaths.data {
            let path = try SVGPathParser.parse(source)
            #expect(!path.isEmpty, "\(key)")
            #expect(CGRect(x: -0.01, y: -0.01, width: 24.02, height: 24.02).contains(path.boundingRect), "\(key)")
        }
    }

    @Test func artworkIsDistinctAcrossDirectionsAndLayouts() throws {
        for keys in [["showPane", "hidePane", "showShelves", "hideShelves"], ["autoY", "singleY", "spreadY"]] {
            let paths = try keys.map { try #require(LoopPaths.data[$0]) }
            #expect(Set(paths).count == keys.count)
        }
    }
}
