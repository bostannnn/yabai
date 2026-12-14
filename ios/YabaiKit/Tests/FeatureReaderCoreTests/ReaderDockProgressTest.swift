import FeatureReaderPreferences
import Testing

@testable import FeatureReaderCore

struct ReaderDockProgressTest {
  @Test("rtl progress is drawn from the right edge") func rtlFill() {
    #expect(
      resolveReaderProgressFillRange(progress: 0.25, readingDirection: .rtl)
        == .init(startFraction: 0.75, endFraction: 1))
  }
  @Test("rtl progress selection maps right edge to start of book") func rtlSelection() {
    #expect(resolveReaderProgressSelection(horizontalFraction: 1, readingDirection: .rtl) == 0)
  }
  @Test("ltr progress selection remains left to right") func ltrSelection() {
    #expect(
      resolveReaderProgressSelection(horizontalFraction: 0.25, readingDirection: .ltr) == 0.25)
  }
}
