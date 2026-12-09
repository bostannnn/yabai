import Testing
import Foundation
import CoreModel
import FeatureReaderCore
import YabaiUI
@testable import FeatureReaderEPUB

struct EpubSelectionHighlightTest {
    private func contrast(_ a: Double, _ b: Double) -> Double { (max(a, b) + 0.05) / (min(a, b) + 0.05) }
    @Test("selected text stays readable on every page colour")
    func test1() throws {
        for pageColor in ReaderPageColor.allCases {
            let colors = pageColor.colors
            let fill = EpubSelectionHighlight.over(colors.page)
            #expect(contrast(colors.text.readerLuminance, fill.readerLuminance) >= 4.5)
            #expect(contrast(colors.page.readerLuminance, fill.readerLuminance) >= 1.3)
        }
    }
    @Test("css value matches the colour")
    func test2() throws {
        let color = EpubSelectionHighlight.color
        let r = Int((color.red * 255).rounded()), g = Int((color.green * 255).rounded()), b = Int((color.blue * 255).rounded())
        let a = Double(try epubRoundToInt(color.alpha * 100)) / 100
        #expect("rgba(\(r), \(g), \(b), \(a))" == EpubSelectionHighlight.css)
    }
}
