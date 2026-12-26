import SwiftUI
import Testing
@testable import YabaiUI

extension PartTwoRenderTest {
    @Test func jacketSlotsStayPutAndTheRingOnlySurroundsVisibleBooks() throws {
        for theme in [DesignTokens.graphite, DesignTokens.paper, DesignTokens.highContrast] {
            let colors = try #require(LoopColors.palettes[theme.id])
            let ink = try render(colors.action.frame(width: 1, height: 1)).pixel(0, 0)
            let front = try render(Color.red.frame(width: 1, height: 1), theme: theme).pixel(0, 0)
            let back = try render(Color.blue.frame(width: 1, height: 1), theme: theme).pixel(0, 0)
            for count in 0...4 {
                let image = try render(LoopJackets(count: count, width: 25, slots: 3, picked: true) { index in
                    index == 0 ? Color.red : Color.blue
                }.padding(5), theme: theme)
                try #require(image.width == 57 && image.height >= 47)
                #expect(image.pixel(1, 23) == ink)
                let end = 30 + 11 * max(0, min(count, 3) - 1)
                #expect(image.pixel(end + 1, 23)[3] == 0)
                #expect(image.pixel(end + 3, 23) == ink)
                if count == 0 {
                    let empty = try render(colors.soft.frame(width: 1, height: 1))
                    #expect(image.pixel(15, 23) == empty.pixel(0, 0))
                } else {
                    #expect(image.pixel(27, 23) == front)
                    if count > 1 { #expect(image.pixel(34, 23) == back) }
                }
            }
        }
    }

    @Test func catalogPiecesFitAtBothTextSizes() throws {
        for theme in [DesignTokens.graphite, DesignTokens.paper, DesignTokens.highContrast, DesignTokens.oled] {
            for size in [DynamicTypeSize.large, .accessibility3] {
                func draw<V: View>(_ view: V, width: CGFloat = 340, minimum: Int) throws -> Raster {
                    let result = try render(view.dynamicTypeSize(size), theme: theme, width: width)
                    #expect(result.width <= Int(width))
                    #expect(result.height >= minimum)
                    #expect(stride(from: 3, to: result.bytes.count, by: 4).contains { result.bytes[$0] > 0 })
                    return result
                }
                let columns = LoopJacketDefaults.columns(size)
                #expect(columns == (size.isAccessibilitySize ? 1 : 2))
                let jackets = LoopJackets(count: 2, width: LoopJacketDefaults.grid, slots: 2, picked: true) { _ in Color.blue }
                let choice = LoopJacketChoice("Historical fiction", selected: true, count: 18, onToggle: {}) { jackets }
                _ = try draw(choice, width: columns == 2 ? 162 : 340, minimum: 50)
                let long = LoopJacketChoice("Historical fiction and the history of the twentieth century", selected: true, count: 18, onToggle: {}) { jackets }
                let wrapped = try draw(long, width: 220, minimum: 50)
                if size.isAccessibilitySize { #expect(wrapped.height > 50) }
                _ = try draw(LoopJacketRow("Mystery", supporting: "Genre · 18 books", onClick: {}) {
                    LoopJackets(count: 3, width: LoopJacketDefaults.result) { _ in Color.red }
                }, minimum: 62)
                _ = try draw(AppPanelHeader("Filters", subtitle: "Showing 18 books", onClose: {},
                                            beside: AnyView(jackets)).environment(\.loopSheet, true), minimum: 64)
                _ = try draw(AppSheetLabel("Genre", more: "All 19", onMore: {}), minimum: 48)
                _ = try draw(AppSheetLabel("Length", value: "100–300"), minimum: 40)
                let row = try draw(AppCheckRow("Saint Vincent and the Grenadines", checked: false, supporting: "38",
                                               share: 0.7, found: 6..<13, jackets: { jackets }) {}, minimum: 60)
                if size.isAccessibilitySize { #expect(row.height > 60) }
                _ = try draw(AppCheckRow("London", checked: true, indent: true, enabled: false) {}, minimum: 52)
                _ = try draw(LoopFacetButton("EPUB", selected: false, count: 18) {}, minimum: 48)
                _ = try draw(LoopFacetButton("Comics", selected: true, count: 18) {}, minimum: 48)
                let number = LoopNumberField("Maximum", value: .constant("1000"))
                _ = try draw(number, minimum: 70)
                let full = try draw(LoopNumberField("Maximum", value: .constant("1000"), readOnly: true), minimum: 70)
                let any = try draw(LoopNumberField("Maximum", value: .constant(""), readOnly: true), minimum: 70)
                #expect(!full.bytes.elementsEqual(any.bytes))
                _ = try draw(AppHistogram(counts: [1, 3, 5], highlighted: 1...2), minimum: 92)
                _ = try draw(AppRangeSlider(values: .constant(0.25...0.75), label: "Pages", steps: 3), minimum: 44)
                _ = try draw(AppSliderScale(marks: [(0, "0"), (0.5, "100"), (1, "1,000+")]), minimum: 12)
                _ = try draw(AppTimeline(entries: [
                    .init(key: "19", label: "19th century", count: 4, selected: true),
                    .init(key: "war", label: "World War II", count: 12, selected: false, period: true)
                ]) { _ in }, minimum: 96)
                _ = try draw(LoopCountBands(options: [
                    .init(label: "In progress", count: 32, selected: true),
                    .init(label: "Finished", count: 123, selected: false),
                    .init(label: "Not started", count: nil, selected: false)
                ]) { _ in }, minimum: size.isAccessibilitySize ? 200 : 70)
                let empty = try draw(LoopEmptyMessage("No matches", body: "Try a different title.") {
                    LoopPrimaryAction("Clear search", icon: .ArrowForward) {}
                }, width: 440, minimum: 110)
                #expect(empty.width == 370)
            }
        }
    }

    @Test func checksMarkOnlyTheFoundLettersAndStopTheBarBeforeTheCount() throws {
        let colors = try #require(LoopColors.palettes[.paper])
        let soft = try render(colors.soft.frame(width: 1, height: 1)).pixel(0, 0)
        let ink = try render(colors.action.frame(width: 1, height: 1)).pixel(0, 0)
        func row(_ found: Range<Int>?) throws -> Raster {
            try render(AppCheckRow("London", checked: false, supporting: "23", share: 1,
                                   indent: true, found: found) {}, width: 320)
        }
        let plain = try row(nil), marked = try row(0..<3), invalid = try row(2..<20)
        #expect(invalid.bytes.elementsEqual(plain.bytes))
        #expect(marked.pixel(20, 26)[3] == 0)
        #expect(marked.pixel(205, 26) == soft)
        #expect(marked.pixel(218, 26)[3] == 0)
        #expect((15..<38).contains { y in (35..<72).contains { x in marked.pixel(x, y) == ink } })
        let tail = CGRect(x: 76, y: 0, width: 240, height: 52)
        #expect(marked.crop(tail).elementsEqual(plain.crop(tail)))
    }

    @Test func waitingForTheSheetHidesBodyAndFootTogetherWithoutChangingLayout() throws {
        let layout = AppSheetLayout(title: nil, height: .full, scrollsContent: false,
                                    headerContent: AnyView(Color.green.frame(height: 44))) {
            Color.red
        } primaryAction: { Color.blue.frame(height: 44) }
        let rest = try render(layout, width: 300, height: 360)
        for side in [true, false] {
            let waiting = try render(layout.environment(\.sheetArrival, SheetArrival(side: side, visible: false)),
                                     width: 300, height: 360)
            let shown = try render(layout.environment(\.sheetArrival, SheetArrival(side: side, visible: true)),
                                   width: 300, height: 360)
            try #require(waiting.height == rest.height && waiting.width == rest.width)
            #expect(shown.bytes.elementsEqual(rest.bytes))
            #expect(waiting.pixel(150, 20) == rest.pixel(150, 20))
            for y in [150, 320] {
                #expect(waiting.pixel(150, y)[3] == 0)
                #expect(rest.pixel(150, y)[3] == 255)
            }
        }
    }

    @Test func timelineLeavesTheGroundVisibleAroundEachDot() throws {
        let image = try render(AppTimeline(entries: [
            .init(key: "a", label: "A", count: nil, selected: false),
            .init(key: "b", label: "B", count: nil, selected: true)
        ]) { _ in }, width: 300)
        try #require(image.height == 96)
        #expect(image.pixel(10, 0)[3] == 0)
        #expect(image.pixel(10, 24)[3] == 255)
        #expect(image.pixel(10, 30)[3] == 0)
        #expect(image.pixel(10, 47)[3] > 0 && image.pixel(10, 48)[3] > 0)
        // A Retina Canvas resampled to 1x can leave alpha 1 just outside the dot.
        // Both pixels of the gap must match the same dot rendered without a line.
        let dot = try render(AppTimeline(entries: [
            .init(key: "b", label: "B", count: nil, selected: true)
        ]) { _ in }, width: 300)
        try #require(dot.height == 48)
        #expect(image.pixel(10, 63)[3] == 0)
        #expect(image.pixel(10, 64)[3] <= 1)
        #expect(image.pixel(10, 64) == dot.pixel(10, 16))
        #expect(image.pixel(10, 72)[3] == 255)
        #expect(image.pixel(10, 95)[3] == 0)
    }
}
