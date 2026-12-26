import CoreModel
import FeatureLibrary
import Testing

@testable import FeatureLists

struct ListsBrowseTest {
  var wantToRead: UserList { list("list:want-to-read", "Want to read", .WantToRead, 2) }
  var emptyStalled: UserList { list(UserListIds.Stalled, "Stalled", .Stalled) }
  var mine: UserList { list("list:a", "Night Run", .User, 2) }
  var smart: UserList { list("list:s", "Short reads", .Smart) }
  var readingList: UserList {
    server("kavita:shelf:1", "Eclipse War", .ServerReadingList, .KAVITA, 2).copy {
      $0.startYear = 2019
      $0.endYear = 2020
    }
  }
  var collection: UserList {
    server("kavita:collection:2", "Eisner winners", .ServerCollection, .KAVITA, 1)
  }
  var shelf: UserList { server("grimmory:shelf:3", "Biographies", .ServerShelf, .GRIMMORY, 3) }
  var magic: UserList {
    server("grimmory:magic:4", "Short Russian classics", .ServerMagicShelf, .GRIMMORY, 1)
  }
  func catalog(
    own: [UserList]? = nil, servers: [UserList]? = nil,
    preferences: ModelStringMap<ListPreference> = [:], showing: ListsShowing = ListsShowing(),
    progress: ModelStringMap<ItemProgressSummary> = [:]
  ) -> ListsCatalog {
    ListsCatalog(
      own: own ?? [wantToRead, emptyStalled, mine, smart],
      server: servers ?? [readingList, collection, shelf, magic], preferences: preferences,
      showing: showing, progressByItemId: progress)
  }
  @Test(
    "the place row counts what shows, Stalled only while it holds a book, and the Smart chip is gone"
  ) func places() {
    let places = catalog(preferences: [shelf.id: ListPreference(hidden: true)]).places
    #expect(
      places == [
        ListsPair(.All, nil), ListsPair(.Yours, 3), ListsPair(.Server(.KAVITA), 2),
        ListsPair(.Server(.GRIMMORY), 1),
      ])
    #expect(ListsFilter.fromKey("smart") == .All)
    #expect(ListsFilter.fromKey(ListsFilter.Server(.GRIMMORY).key) == .Server(.GRIMMORY))
  }
  @Test(
    "All pins in pin order, keeps pinned lists out of the rows, and opens a server's row with the lists opened lately"
  ) func overview() throws {
    let more = (1...20).map {
      server("grimmory:shelf:x\($0)", "Shelf \($0)", .ServerShelf, .GRIMMORY, 1)
    }
    let overview = try catalog(
      servers: [readingList, collection, shelf, magic] + more,
      preferences: [
        magic.id: ListPreference(pinnedAtEpochMillis: 20),
        readingList.id: ListPreference(pinnedAtEpochMillis: 10),
        more[14].id: ListPreference(openedAtEpochMillis: 5),
        more[3].id: ListPreference(openedAtEpochMillis: 9),
        collection.id: ListPreference(hidden: true),
      ]
    ).overview()
    #expect(overview.pinned.map(\.name) == ["Eclipse War", "Short Russian classics"])
    #expect(overview.yours.map(\.name) == ["Want to read", "Night Run", "Short reads"])
    #expect(overview.servers[0].count == 1)
    #expect(overview.servers[0].lists.isEmpty)
    let grimmory = overview.servers[1]
    #expect(grimmory.count == 22)
    #expect(grimmory.lists.count == ServerRowLimit)
    #expect(
      grimmory.lists.prefix(4).map(\.name) == ["Shelf 4", "Shelf 15", "Biographies", "Shelf 1"])
    #expect(overview.hiddenCount == 1)
  }
  @Test(
    "a place by name groups its lists under letters, with the strip past twenty, and Recent from what was opened"
  ) func letters() {
    let many = (["33 1/3", "Art", "art deco", "Русская классика"] + (1...20).map { "Zine \($0)" })
      .enumerated().map {
        server("grimmory:shelf:\($0.offset)", $0.element, .ServerShelf, .GRIMMORY, 1)
      }
    let page = catalog(
      servers: many + [magic], preferences: [many[1].id: ListPreference(openedAtEpochMillis: 3)]
    ).placePage(.Server(.GRIMMORY), ListsPlaceChoice(kind: .All, sort: .Name, view: .Rows))
    #expect(
      page.kinds == [ListsPair(.All, 25), ListsPair(.MagicShelves, 1), ListsPair(.Shelves, 24)])
    #expect(page.recent.map(\.name) == ["Art"])
    #expect(page.heading == "A to Z")
    #expect(page.groups.map(\.letter) == ["#", "A", "S", "Z", "Р"])
    #expect(page.groups[1].lists.map(\.name) == ["Art", "art deco"])
    #expect(page.letters == ["#", "A", "S", "Z", "Р"])
    let short = catalog().placePage(
      .Server(.GRIMMORY), ListsPlaceChoice(kind: .Shelves, sort: .Recent, view: .Rows))
    #expect(short.letters == nil)
    #expect(short.recent.isEmpty)
    #expect(short.groups.count == 1)
    #expect(short.groups[0].lists.map(\.name) == ["Biographies"])
  }
  @Test("Year sorts Kavita's reading lists by their first year, and only where a list has one")
  func years() {
    let older = readingList.copy {
      $0.id = "kavita:shelf:9"
      $0.name = "Ashfall"
      $0.startYear = 2017
      $0.endYear = 2018
    }
    let kavita = catalog(servers: [readingList, collection, older])
    let page = kavita.placePage(
      .Server(.KAVITA), ListsPlaceChoice(kind: .All, sort: .Year, view: .Rows))
    #expect(page.sorts.contains(.Year))
    #expect(page.groups.count == 1)
    #expect(page.groups[0].lists.map(\.name) == ["Ashfall", "Eclipse War", "Eisner winners"])
    #expect(page.heading == "By year")
    #expect(
      kavita.placePage(.Yours, ListsPlaceChoice(kind: .All, sort: .Year, view: .Covers)).choice.sort
        == .Name)
  }
  @Test("finished lists fold away, leave, or stay with the rest, and hidden ones wait at the end")
  func finishedLists() {
    let progress = ModelStringMap(shelf.entries.map { ($0.itemId, finished()) })
    let choice = ListsPlaceChoice(kind: .All, sort: .Name, view: .Rows)
    let grimmory = ListsFilter.Server(.GRIMMORY)
    let folded = catalog(preferences: [magic.id: ListPreference(hidden: true)], progress: progress)
      .placePage(grimmory, choice)
    #expect(folded.finished.map(\.name) == ["Biographies"])
    #expect(folded.hidden.map(\.name) == ["Short Russian classics"])
    #expect(folded.count == 0)
    let gone = catalog(showing: ListsShowing(finished: .Hide), progress: progress).placePage(
      grimmory, choice)
    #expect(gone.finished.isEmpty)
    #expect(gone.groups.flatMap(\.lists).map(\.name) == ["Short Russian classics"])
    #expect(
      catalog(showing: ListsShowing(finished: .WithTheRest), progress: progress).placePage(
        grimmory, choice
      ).count == 2)
  }
  @Test("What Lists shows leaves out other people's lists, empty ones and collections, per server")
  func showing() throws {
    let theirs = server("kavita:shelf:7", "Promoted", .ServerReadingList, .KAVITA, 1).copy {
      $0.server?.isOwned = false
    }
    let empty = server("grimmory:shelf:8", "Kobo", .ServerShelf, .GRIMMORY)
    let showing = ListsShowing(hideOthers: [.KAVITA], hideEmpty: [.GRIMMORY], hideCollections: true)
    #expect(theirs.isLeftOutBy(showing))
    #expect(empty.isLeftOutBy(showing))
    #expect(collection.isLeftOutBy(showing))
    #expect(!readingList.isLeftOutBy(showing))
    #expect(!mine.isLeftOutBy(showing))
    #expect(
      try catalog(servers: [readingList, collection, theirs, empty], showing: showing).overview()
        .hiddenCount == 3)
  }
  @Test("search finds lists by name and the books in them, saying where each book is") func search()
  {
    let night = mine.copy {
      $0.entries = $0.entries.map { e in e.copy { $0.title = "Moonfall #\(e.position+1)" } }
    }
    let found = catalog(own: [wantToRead, night]).search("moon", .All)
    #expect(found.lists.isEmpty)
    #expect(found.books.map { $0.entry.title } == ["Moonfall #1", "Moonfall #2"])
    #expect(found.books[1].whereLine() == "In Night Run, 2 of 2")
    #expect(catalog().search("eclipse", .Server(.KAVITA)).lists.map(\.name) == ["Eclipse War"])
    #expect(catalog().search("eclipse", .Yours).lists.isEmpty)
  }
  @Test("a row says what the list is, how far you are and a reading list's years") func row() {
    let progress: ModelStringMap<ItemProgressSummary> = [readingList.entries[0].itemId: finished()]
    #expect(readingList.rowLine(progress) == "Reading list · 1 of 2 read · 2019–2020")
    #expect(readingList.rowLine(progress, withKind: false) == "1 of 2 read · 2019–2020")
    #expect(readingList.readFraction(progress) == 0.5)
    #expect(collection.rowLine([:]) == "Collection · 1 series")
    #expect(shelf.rowLine([:]) == "Shelf · 3 books")
    #expect(
      readingList.copy {
        $0.startYear = 2021
        $0.endYear = 2021
      }.yearsLabel() == "2021")
    #expect(readingList.placeCaption([:]) == "Kavita · reading list · 2 issues")
    #expect(wantToRead.placeCaption([:]) == "This device · 2 books")
  }
  @Test(
    "the choices read back as written, and a place starts as rows by name or Your lists as covers")
  func choices() {
    let choices = decodeListsChoices([
      "place:server:KAVITA:kind": "ReadingLists", "place:server:KAVITA:sort": "Year",
      "place:server:KAVITA:view": "Covers", "show:hideOthers": "KAVITA,NOPE",
      "show:finished": "Hide",
    ])
    #expect(
      choices.placeChoice(.Server(.KAVITA))
        == ListsPlaceChoice(kind: .ReadingLists, sort: .Year, view: .Covers))
    #expect(
      choices.placeChoice(.Server(.GRIMMORY))
        == ListsPlaceChoice(kind: .All, sort: .Name, view: .Covers))
    #expect(choices.placeChoice(.Yours).view == .Covers)
    #expect(choices.showing.hideOthers == [.KAVITA])
    #expect(choices.showing.finished == .Hide)
  }
  func list(_ id: String, _ name: String, _ kind: UserListKind, _ count: Int = 0) -> UserList {
    testList(
      id, name: name, kind: kind,
      entries: (0..<count).map { i in
        UserListEntry(
          itemId: "\(id):\(i)", position: i, addedAtEpochMillis: 1, sourceType: .LOCAL,
          libraryId: "lib", title: "Book \(i)", primaryText: nil, secondaryText: nil, coverUrl: nil,
          kind: .BOOK, format: .EPUB)
      })
  }
  func server(
    _ id: String, _ name: String, _ kind: UserListKind, _ source: SourceType, _ count: Int = 0
  ) -> UserList {
    list(id, name, kind, count).copy {
      $0.server = ServerListRef(
        sourceType: source, remoteId: String(id.split(separator: ":").last ?? ""), isOwned: true)
      $0.order = kind == .ServerReadingList ? .Custom : .Title
    }
  }
  private func finished() -> ItemProgressSummary {
    ItemProgressSummary(label: "", fraction: 1, isFinished: true)
  }
}

extension ListsBrowseTest {
  @Test func finishedStaysLastWhateverHappensToReadThroughLists() throws {
    let done = list(UserListIds.Finished, "Finished", .Finished, 2)
    let read = ItemProgressSummary(label: "", fraction: 1, isFinished: true)
    let progress = ModelStringMap((done.entries + mine.entries).map { ($0.itemId, read) })
    for setting in ListsFinished.allCases {
      let result = catalog(own: [wantToRead, mine, smart, done], showing: .init(finished: setting), progress: progress)
      let overview = try result.overview()
      #expect(overview.yours.last == done)
      #expect(overview.yours.contains(mine) == (setting == .WithTheRest))
      for sort in ListsSort.allCases {
        let page = result.placePage(.Yours, .init(kind: .All, sort: sort, view: .Rows))
        #expect(page.groups.flatMap(\.lists).last == done)
        #expect(!page.finished.contains(done))
      }
    }
    #expect(catalog(own: [mine, done.copy { $0.entries = [] }]).own == [mine])
  }

  @Test func finishedStandsAfterLettersUnderNoneOfItsOwn() {
    let done = list(UserListIds.Finished, "Finished", .Finished, 1)
    let page = catalog(own: [wantToRead, mine, done]).placePage(.Yours, .init(kind: .All, sort: .Name, view: .Rows))
    #expect(page.groups.map(\.letter) == ["N", "W", nil])
    #expect(page.count == 3)
  }
}
