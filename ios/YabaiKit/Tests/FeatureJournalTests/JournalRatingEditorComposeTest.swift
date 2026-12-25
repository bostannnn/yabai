import Foundation
import Testing
#if os(macOS)
import AppKit
import SwiftUI
#endif
@testable import FeatureJournal

@MainActor struct JournalRatingEditorComposeTest {
  #if os(macOS)
  @Test func ratedStarsStayMountedDuringPreview() async throws {
    let state = JournalRatingEditorState(selectedRating: 7)
    var appeared = false
    var disappeared = false
    let host = NSHostingView(rootView: JournalRatingStars(state: state)
      .onAppear { appeared = true }
      .onDisappear { disappeared = true })
    let window = NSWindow(contentRect: CGRect(x: 0, y: 0, width: 320, height: 80),
                          styleMask: .borderless, backing: .buffered, defer: false)
    window.contentView = host
    window.orderFront(nil)
    defer { window.orderOut(nil); window.contentView = nil }
    host.layoutSubtreeIfNeeded()
    try await Task.sleep(for: .milliseconds(100))
    try #require(appeared)
    // macOS can keep the outer view alive while replacing every star. The fifth
    // star stays empty for both ratings, so its outline should survive the update.
    let outline = try #require(host.layer?.sublayers?.max { $0.frame.midX < $1.frame.midX })

    state.updatePreview(offsetX: 10, slot: 46, gap: 6)
    host.layoutSubtreeIfNeeded()
    try await Task.sleep(for: .milliseconds(100))
    #expect(!disappeared)
    #expect(outline.superlayer === host.layer)
    #expect(state.previewRating == 1)
  }
  #endif

  // The Mac exercises the gesture owner. LoopJournalListsWalkthrough drives the native recognizer.
  @Test func swipingUpFromTheStarsScrollsThePageAndKeepsTheRating() {
    var selections: [Int?] = []
    let state = JournalRatingEditorState(selectedRating: 7) { selections.append($0) }
    let origin = CGPoint(x: 126, y: 27)
    state.drag(to: origin, from: origin, slot: 46, gap: 6)
    #expect(state.previewRating == 5)
    let feedback = state.feedbackGeneration
    state.drag(to: CGPoint(x: 128, y: -273), from: origin, slot: 46, gap: 6)
    #expect(state.previewRating == nil)
    state.drag(to: CGPoint(x: 230, y: 27), from: origin, slot: 46, gap: 6)
    state.releaseDrag()
    #expect(selections.isEmpty)
    #expect(state.feedback == "Rated 3.5")
    #expect(state.feedbackGeneration == feedback)
    #expect(state.clearFeedbackGeneration == 0)
    state.drag(to: origin, from: origin, slot: 46, gap: 6)
    state.releaseDrag()
    #expect(selections == [5])
  }

  @Test func cancelledScrubNeverSelectsAndNextTapCanClear() {
    var selections: [Int?] = []
    let state = JournalRatingEditorState(selectedRating: 9) { selections.append($0) }
    let origin = CGPoint(x: 220, y: 20)
    state.drag(to: origin, from: origin, slot: 46, gap: 6)
    state.drag(to: CGPoint(x: 10, y: 23), from: origin, slot: 46, gap: 6)
    state.cancelPreview()
    state.releaseDrag()
    #expect(selections.isEmpty)
    state.drag(to: origin, from: origin, slot: 46, gap: 6)
    state.releaseDrag()
    #expect(selections == [nil])
    #expect(state.clearFeedbackGeneration == 1)
  }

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
