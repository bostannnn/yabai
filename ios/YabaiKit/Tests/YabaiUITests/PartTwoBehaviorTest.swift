import Foundation
import Testing
import CoreModel
@testable import YabaiUI

struct PartTwoBehaviorTest {
    @Test func alphabetMappingAndNearestPresentLetter() {
        #expect(AppLetterStripDefaults.letterOf("   apple") == "A")
        #expect(AppLetterStripDefaults.letterOf("  1984") == "#")
        #expect(AppLetterStripDefaults.letterOf("  ") == "#")
        #expect(AppLetterStripDefaults.letterOf("язык") == "Я")
        #expect(AppLetterStripDefaults.lettersFor(present: ["Я", "Б", "A"]) == AppLetterStripDefaults.alphabet + ["Б", "Я"])
        let letters = ["#", "A", "B", "C", "D"]
        #expect(AppLetterStripDefaults.letterAt(y: 0, letters: letters, present: ["B", "D"]) == "B")
        #expect(AppLetterStripDefaults.letterAt(y: 46, letters: letters, present: ["B", "D"]) == "D")
        #expect(AppLetterStripDefaults.letterAt(y: 200, letters: letters, present: ["B"]) == "B")
        #expect(AppLetterStripDefaults.letterAt(y: 0, letters: [], present: []) == nil)
    }
    @Test func tileColumnsAndHighlightWindows() {
        #expect(AppTileGridDefaults.columnsFor(count: 2) == 2); #expect(AppTileGridDefaults.columnsFor(count: 4) == 2)
        #expect(AppTileGridDefaults.columnsFor(count: 3, longestLabel: 11) == 3)
        #expect(AppTileGridDefaults.columnsFor(count: 3, longestLabel: 12) == 2)
        #expect(appListHighlightRanges("Night and NIGHT", query: " night ") == [NSRange(location: 0, length: 5), NSRange(location: 10, length: 5)])
        #expect(appListHighlightRanges("aaaaa", query: "aa") == [NSRange(location: 0, length: 2), NSRange(location: 2, length: 2)])
        #expect(appListHighlightRanges("Night", query: "   ").isEmpty)
    }
    @Test func valueTypesRetainKotlinStringIdentity() {
        #expect(AppTile(key: "é", label: "Books") != AppTile(key: "e\u{301}", label: "Books"))
        #expect(AppTimelineEntry(key: "a", label: "é", count: nil, selected: false) != AppTimelineEntry(key: "a", label: "e\u{301}", count: nil, selected: false))
    }
    @Test func toastAndSnackbarTimingMatchesKotlin() {
        for icon in AppToastIcon.allCases {
            let plain = AppToastMessage(text: "Notice", icon: icon)
            #expect(plain.durationMillis == (icon == .error ? 6000 : 4000))
            #expect(AppToastMessage(text: "Notice", icon: icon, actionLabel: "Undo").durationMillis == 6000)
            #expect(AppToastMessage(text: "Notice", icon: icon, actionLabel: "").durationMillis == 6000)
        }
        #expect(AppSnackbarMessage(text: "Updated").durationMillis == nil)
        #expect(AppSnackbarMessage(text: "Updated", actionLabel: "Open").durationMillis == nil)
        #expect(!AppToastDefaults.dismissesSwipe(CGSize(width: 96, height: 48)))
        #expect(AppToastDefaults.dismissesSwipe(CGSize(width: -97, height: 0)))
        #expect(AppToastDefaults.dismissesSwipe(CGSize(width: 0, height: 49)))
        #expect(!AppToastDefaults.dismissesSwipe(CGSize(width: 0, height: -100)))
    }
    @MainActor final class Calls { var dismissals = 0; var actions = 0 }
    @Test @MainActor func toastReplacementsActionsAndStaleDismissAreExactlyOnce() throws {
        let calls = Calls(), state = AppToastState()
        let first = AppToastMessage(text: "First", onDismissed: { calls.dismissals += 1 })
        let second = AppToastMessage(text: "Second", actionLabel: "Undo", onAction: { calls.actions += 1 }, onDismissed: { calls.dismissals += 1 })
        state.show(first); let firstID = try #require(state.current?.id)
        state.show(second); #expect(calls.dismissals == 1)
        state.dismiss(first); state.dismiss(id: firstID, byAction: false)
        #expect(state.current?.message.id == second.id)
        let shown = try #require(state.current); state.performAction(shown)
        #expect(calls.actions == 1); #expect(calls.dismissals == 1); #expect(state.current == nil)
        state.show(first); state.dismiss(first); state.dismiss(first); #expect(calls.dismissals == 2)
    }
    @Test @MainActor func latestToastHostOwnsTheObstructionAndRestoresUnderlyingHost() {
        let state = AppToastState(), shell = UUID(), sheet = UUID()
        state.register(shell); state.show(AppToastMessage(text: "Notice")); state.updateObstruction(host: shell, height: 48, bottomPadding: 16)
        #expect(state.bottomObstruction == 72)
        state.register(sheet); state.updateObstruction(host: sheet, height: 60, bottomPadding: 10)
        state.updateObstruction(host: shell, height: 10, bottomPadding: 0)
        #expect(state.bottomObstruction == 78); #expect(state.hosts.last == sheet)
        state.unregister(sheet); #expect(state.hosts.last == shell)
        state.updateObstruction(host: shell, height: 48, bottomPadding: 16); #expect(state.bottomObstruction == 72)
        state.unregister(shell); #expect(state.bottomObstruction == 0)
    }
}
