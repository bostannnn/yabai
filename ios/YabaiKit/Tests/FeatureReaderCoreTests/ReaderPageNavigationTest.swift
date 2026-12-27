import Testing
@testable import FeatureReaderCore

struct ReaderPageNavigationTest {
    @Test func stripTravelIsBoundedToOneExtraScreenOnEitherSide() {
        for target in [0, 999, 489, 520] { #expect(readerStripNeedsJump(target, 500, 509)) }
        for target in 490...519 { #expect(!readerStripNeedsJump(target, 500, 509)) }
    }

    @Test func pickerStartsOnTheRowBeforeTheCurrentPage() {
        for columns in [3, 4] {
            #expect(readerPickerStart(0, columns) == 0)
            #expect(readerPickerStart(2 * columns - 1, columns) == 0)
            #expect(readerPickerStart(2 * columns, columns) == columns)
            #expect(readerPickerStart(3 * columns - 1, columns) == columns)
        }
    }

    @Test func halfOpenPickerTrimsOnlyTheContextRowAndItsGap() {
        #expect(readerPickerTrim(150, 400) == 0)
        #expect(readerPickerTrim(150, 250) == 60)
        #expect(readerPickerTrim(150, 100) == 160)
    }
}
