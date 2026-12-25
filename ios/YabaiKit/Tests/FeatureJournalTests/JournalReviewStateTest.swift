import Foundation
import Testing
@testable import FeatureJournal

@MainActor struct JournalReviewStateTest {
    @Test func ratingSaveEchoCannotOverwriteTextTypedSinceTap() {
        let owner = JournalReviewOwner(itemId: "one", initialRating: 4, initialReviewText: "Earlier draft")
        owner.state.selectedRating = 8
        owner.state.reviewText = "Earlier draft with more text"
        owner.update(itemId: "one", initialRating: 8, initialReviewText: "Earlier draft")
        #expect(owner.state.selectedRating == 8)
        #expect(owner.state.reviewText == "Earlier draft with more text")
    }

    @Test func delayedSnapshotPopulatesEachUntouchedFieldIndependently() {
        let owner = JournalReviewOwner(itemId: "one", initialRating: nil, initialReviewText: "")
        owner.update(itemId: "one", initialRating: 6, initialReviewText: "Previous review")
        #expect(owner.state.selectedRating == 6)
        #expect(owner.state.reviewText == "Previous review")
        owner.state.reviewText = ""
        owner.update(itemId: "one", initialRating: 7, initialReviewText: "Previous review")
        #expect(owner.state.selectedRating == 7)
        #expect(owner.state.reviewText.isEmpty)
        let rated = JournalReviewOwner(itemId: "one", initialRating: nil, initialReviewText: "")
        rated.state.selectedRating = 9
        rated.update(itemId: "one", initialRating: 6, initialReviewText: "Previous review")
        #expect(rated.state.selectedRating == 9)
        #expect(rated.state.reviewText == "Previous review")
    }

    @Test func restoredDraftLastsOnlyForTheSameBook() {
        let source = JournalReviewOwner(itemId: "one", initialRating: 8, initialReviewText: "Saved")
        let state = source.state
        state.selectedRating = nil
        state.reviewText = "Draft"
        let owner = JournalReviewOwner(itemId: "one", initialRating: 8, initialReviewText: "Saved", saved: state.saved)
        owner.update(itemId: "one", initialRating: 8, initialReviewText: "Saved")
        #expect(owner.state.selectedRating == nil)
        #expect(owner.state.reviewText == "Draft")
        let other = JournalReviewOwner(itemId: "two", initialRating: 5, initialReviewText: "Other", saved: state.saved)
        #expect(other.state.selectedRating == 5)
        #expect(other.state.reviewText == "Other")
    }

    @Test func restoreOnlyReplaysEditedFields() throws {
        let source = JournalReviewOwner(itemId: "one", initialRating: 8, initialReviewText: "Saved")
        source.state.reviewText = ""
        let data = try JSONEncoder().encode(source.state.saved)
        let saved = try JSONDecoder().decode(JournalReviewSavedState.self, from: data)
        let restored = JournalReviewOwner(itemId: "one", initialRating: 6, initialReviewText: "New", saved: saved)
        #expect(restored.state.selectedRating == 6)
        restored.update(itemId: "one", initialRating: 9, initialReviewText: "Later")
        #expect(restored.state.selectedRating == 9)
        #expect(restored.state.reviewText.isEmpty)
    }

    @Test func onlySyncableReviewsShowServiceNotice() {
        #expect(journalReviewHint(.LOCAL) == nil)
        #expect(journalReviewHint(.GRIMMORY) == "Connected services can sync reviews.")
        #expect(journalReviewHint(.KAVITA) == "Connected services can sync reviews.")
    }
}
