import SwiftUI
import Testing
@testable import FeatureReaderCore

@Suite @MainActor struct ReaderAccessibilityTests {
  // An offscreen NSHostingView has no AX children in the command-line runner. Inspect the
  // constructed views (including SwiftUI's attached modifiers), leaving hit testing to W10.
  private func attachedValues(_ view: some View) -> String {
    var values = ""
    dump(view, to: &values, maxDepth: 20, maxItems: 500)
    return values
  }

  @Test func backCarriesItsAndroidLabelAndIdentifier() {
    let view = attachedValues(ReaderBarButton(.back, onClick: {}).body)
    #expect(view.contains("Back to library"))
    #expect(view.contains("reader-back"))
  }

  @Test func epubWindowIdentifierReplacesOnlyTheDefaultTitleIdentifier() {
    let bar = ReaderTopBar(title: "Signal Flags", subtitle: "Volume 1", onBack: {})
    let values = attachedValues(bar.body)
    #expect(values.contains("reader-title"))
    let book = ReaderTopBar(title: "Harbour Lights", subtitle: "Chapter 3",
      titleIdentifier: "epub-page-2-1-4", onBack: {})
    let epub = attachedValues(book.body)
    #expect(epub.contains("epub-page-2-1-4"))
    #expect(!epub.contains("reader-title"))
  }
}
