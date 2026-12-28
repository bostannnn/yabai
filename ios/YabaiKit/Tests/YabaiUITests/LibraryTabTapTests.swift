import Testing
@testable import YabaiUI

@MainActor struct LibraryTabTapTests {
    @Test func expansionOnlyTapOnLibraryFiresOnce() {
        let tap = LibraryTabTap()
        tap.began(on: .library)
        #expect(tap.finish(on: .library))
        #expect(!tap.finish(on: .library))
    }

    @Test func nativeSelectionAndTabSwitchesSuppressTheFallback() {
        let tap = LibraryTabTap()
        tap.began(on: .library)
        tap.selected()
        #expect(!tap.finish(on: .library))
        tap.began(on: .library)
        #expect(!tap.finish(on: .journal))
        tap.began(on: .settings)
        #expect(!tap.finish(on: .library))
    }
}
