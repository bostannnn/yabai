import FeatureReaderPreferences
import Testing
@testable import FeatureLibrary
@testable import YabaiUI

@MainActor struct BookChoiceGlyphTests {
  @Test func readingPreferencesUseContextualPaths() {
    #expect(LibraryBookPageReading.glyph(.ltr) == "next")
    #expect(LibraryBookPageReading.glyph(.rtl) == "prev")
    #expect(LibraryBookPageReading.glyph(.paged) == "book")
    #expect(LibraryBookPageReading.glyph(.verticalScroll) == "scrollY")
    #expect(AppIcons.ArrowBack.definition.data == LoopPaths.data["left"])
  }
}
