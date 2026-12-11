import Testing
@testable import FeatureJournal

@MainActor struct JournalRatingEditorComposeTest {
  // Adaptation for every case: Mac tests invoke the exact owner callbacks used by SwiftUI's
  // DragGesture/accessibility actions, rather than injecting Android pointer/semantics events.
  @Test func selectingFourAndHalfStarsCommitsReliably() {
    // Mac adaptation: tap coordinates drive the shared preview/release methods; native pointer injection is device-only.
    var selections: [Int?] = []
    let state = JournalRatingEditorState { selections.append($0) }
    state.updatePreview(offsetX: 254 * 0.86, slot: 46, gap: 6)
    state.release(movedPastTouchSlop: false)
    #expect(state.selectedRating == 9); #expect(selections == [9])
    #expect(state.feedback == "Rated 4.5"); #expect(state.contentDescription.contains("Rated 4.5"))
  }
  @Test func draggingAcrossStarGuttersPreviewsAndCommitsFinalRating() {
    // Mac adaptation: deliver the Compose move coordinates directly, retaining preview and pre-release history assertions.
    var selections: [Int?] = []
    let state = JournalRatingEditorState { selections.append($0) }
    for x: Float in [254 * 0.05, 254 * 0.42, 4 * 46 + 3 * 6 + 6 * 0.75] { state.updatePreview(offsetX: x, slot: 46, gap: 6) }
    #expect(state.feedback == "Selecting 4.5"); #expect(state.selectedRating == nil); #expect(selections.isEmpty)
    state.release(movedPastTouchSlop: true)
    #expect(state.selectedRating == 9); #expect(selections == [9]); #expect(state.feedback == "Rated 4.5")
  }
  @Test func tappingSelectedRatingAgainClearsRatingWithoutSeparateButton() {
    // Mac adaptation: model the same no-slop tap with the owner, retaining nil selection and history.
    var selections: [Int?] = []
    let state = JournalRatingEditorState(selectedRating: 9) { selections.append($0) }
    state.updatePreview(offsetX: 254 * 0.86, slot: 46, gap: 6); state.release(movedPastTouchSlop: false)
    #expect(state.selectedRating == nil); #expect(selections == [nil]); #expect(state.feedback == "No rating")
  }
  @Test func accessibilityActionsExposeHalfStarChoicesAndClear() throws {
    // Mac adaptation: resolve and invoke the same named action values instead of Compose customActions semantics.
    let state = JournalRatingEditorState()
    let labels = (1...10).map { "Rate \(journalRatingValueLabel($0)) stars" }
    #expect(journalRatingAccessibilityActions(selectedRating: nil).map(\.label) == labels)
    let rate = try #require(journalRatingAccessibilityActions(selectedRating: nil).first { $0.label == "Rate 4.5 stars" })
    state.select(rate.rating); #expect(state.selectedRating == 9)
    #expect(journalRatingAccessibilityActions(selectedRating: state.selectedRating).map(\.label) == labels + ["Clear rating"])
    let clear = try #require(journalRatingAccessibilityActions(selectedRating: state.selectedRating).first { $0.label == "Clear rating" })
    state.select(clear.rating); #expect(state.selectedRating == nil)
  }
  @Test func accessibilityClickClearsSelectedRatingWhenHintIsExposed() {
    // Mac adaptation: invoke the owner wired to SwiftUI default accessibility action, keeping hint and nil-history assertions.
    var selections: [Int?] = []
    let state = JournalRatingEditorState(selectedRating: 9) { selections.append($0) }
    #expect(state.contentDescription.contains("Tap again to clear")); state.accessibilityClick()
    #expect(state.selectedRating == nil); #expect(selections == [nil])
  }
}
