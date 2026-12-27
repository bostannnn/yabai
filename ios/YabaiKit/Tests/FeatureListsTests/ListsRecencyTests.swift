import CoreModel
import Testing
@testable import FeatureLists

@MainActor struct ListsRecencyTests {
  let f = ListsBrowseTest()

  @Test func aListYouOpenedKeepsItsPlaceUntilTheNextVisit() throws {
    let servers = (0..<5).map { f.server("k\($0)", "k\($0)", .ServerReadingList, .KAVITA, 1) }
      + [f.server("g0", "g0", .ServerShelf, .GRIMMORY, 1)]
    let old = f.catalog(servers: servers)
    let opened = f.catalog(servers: servers, preferences: ["k4": .init(openedAtEpochMillis: 90)])
    let held = ListsRecency().holding(servers[4], preference: nil)
    let filter = ListsFilter.Server(.KAVITA)
    let before = old.sortLists(servers, .Recent, filter)
    #expect(opened.sortLists(servers, .Recent, filter).first?.id == "k4")
    #expect(opened.holding(held).sortLists(servers, .Recent, filter) == before)
    #expect(try opened.holding(held).overview().servers == old.overview().servers)
    #expect(opened.holding(held).placePage(filter, .init(kind: .All, sort: .Name, view: .Covers)).recent.isEmpty)
  }

  @Test func changedListsKeepBothClocksAndPinsAreStillLive() throws {
    let a = testList("a", opened: 20), b = testList("b", opened: 10)
    let initial = f.catalog(own: [a, b], servers: [], preferences: ["b": .init(openedAtEpochMillis: 15)])
    let visit = ListsVisit()
    let done = testList("done", kind: .Finished)
    func show(_ input: ListsCatalog, _ open: UserList?, in current: ListsVisit) -> ListsCatalog {
      current.catalog(input, open: open, stored: input.own, stalled: f.emptyStalled, finished: done)
    }
    let before = show(initial, nil, in: visit)
    #expect(show(initial, b, in: visit) === before)
    let changed = b.copy { $0.lastOpenedAtEpochMillis = 40; $0.updatedAtEpochMillis = 50 }
    let updated = f.catalog(own: [changed, a], servers: [], preferences: ["b": .init(openedAtEpochMillis: 90)])
    let during = show(updated, changed, in: visit)
    #expect(during.openedAt(changed) == 15)
    #expect(during.own == [a, changed])
    #expect(during.sortLists([changed, a], .Recent, .Yours) == [a, changed])
    #expect(show(updated, nil, in: visit) === during)
    let pinned = f.catalog(own: [changed, a], servers: [], preferences: ["b": .init(pinnedAtEpochMillis: 100)])
    #expect(try show(pinned, a, in: visit).drawer(columns: 1).first?.lists.first == changed)
    let later = show(updated, nil, in: ListsVisit())
    #expect(later.own == [changed, a] && later.openedAt(changed) == 90)
  }
}
