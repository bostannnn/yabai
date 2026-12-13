import SwiftUI
import Testing
@testable import FeatureReaderCore

@Suite @MainActor struct ReaderAccessibilityTests {
  @Test func adjustsByPageInReadingOrder() {
    var turns: [PageCurlTarget] = []
    let dock = ReaderDockProgress(progress: 0.3, percentLabel: "30%", positionLabel: "12 / 40",
      page: 12, pageCount: 40, onPageTurn: { turns.append($0) }, readingDirection: .rtl,
      onProgressSelected: { _ in Issue.record("An adjustment must not seek by percentage") })
    #expect(dock.pageValue == "Page 12 of 40")
    dock.adjust(.increment)
    dock.adjust(.decrement)
    #expect(turns == [.Next, .Previous])
  }

  // An offscreen NSHostingView has no AX children in the command-line runner. Inspect the
  // constructed views (including SwiftUI's attached modifiers), leaving hit testing to W10.
  private func attachedValues(_ view: some View) -> String {
    var values = ""
    dump(view, to: &values, maxDepth: 20, maxItems: 500)
    return values
  }

  @Test func buttonsCarryAndroidLabelsAndStableIdentifiers() {
    let controls: [(ReaderBarControl, String, String)] = [
      (.back, "Back to library", "reader-back"),
      (.settings, "Reading settings", "reader-settings"),
      (.preferences, "Reader preferences", "reader-settings"),
      (.contents, "Table of contents", "reader-contents"),
      (.pages, "Pages", "reader-pages"),
      (.previous, "Previous page", "reader-previous-page"),
      (.next, "Next page", "reader-next-page"),
    ]
    for (control, label, identifier) in controls {
      let view = attachedValues(ReaderBarButton(control, onClick: {}).body)
      #expect(view.contains(label))
      #expect(view.contains(identifier))
    }
  }

  @Test func navigationPrecedesThePageAndTheDockTrackFollowsIt() {
    #expect(ReaderReadingOrder.topBar > ReaderBarControl.contents.readingPriority)
    #expect(ReaderBarControl.contents.readingPriority > ReaderReadingOrder.page)
    #expect(ReaderBarControl.pages.readingPriority > ReaderReadingOrder.page)
    #expect(ReaderReadingOrder.page > 0)
    #expect(ReaderBarControl.back.readingPriority > 1)
    #expect(ReaderBarControl.settings.readingPriority < 1)
    #expect(ReaderBarControl.preferences.readingPriority < 1)
    let bar = ReaderTopBar(title: "Signal Flags", subtitle: "Volume 1", onBack: {}) {
      ReaderBarButton(.settings, onClick: {})
    }
    #expect(attachedValues(bar.body).contains("reader-title"))
  }

  @Test func sliderExposesPageInsteadOfPercentage() {
    let dock = ReaderDockProgress(progress: 0.3, percentLabel: "30%", positionLabel: "12 / 40",
      page: 12, pageCount: 40, onPageTurn: { _ in })
    let view = attachedValues(dock.body)
    #expect(view.contains("reader-page-slider"))
    #expect(view.contains("Reading position"))
    #expect(view.contains("Page 12 of 40"))
  }

  @Test func sliderSpeaksTheSpreadAndKeepsTheDockCaption() {
    let dock = ReaderDockProgress(progress: 0.3, percentLabel: "30%", positionLabel: "12–13 / 40",
      page: 12, pageCount: 40, pageValue: "Pages 12–13 of 40", onPageTurn: { _ in })
    let view = attachedValues(dock.body)
    #expect(view.contains("Pages 12–13 of 40"))
    #expect(!view.contains("Page 12 of 40"))
    #expect(view.contains("12–13 / 40"))
    #expect(view.contains("30%"))
  }
}
