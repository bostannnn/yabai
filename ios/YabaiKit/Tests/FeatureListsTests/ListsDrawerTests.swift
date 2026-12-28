import CoreModel
import SwiftUI
import Testing
@testable import FeatureLibrary
@testable import FeatureLists
@testable import YabaiUI

@MainActor struct ListsDrawerTests {
  let f = ListsBrowseTest()

  @Test func showingAFolderTwiceReusesItsReadCount() throws {
    let list = testList("a", entries: [entry("a-0", 0), entry("a-1", 1)])
    let catalog = ListsCatalog(own: [list, testList("b", entries: [entry("b-0", 0)])],
      server: [], preferences: [:], showing: .init(finished: .WithTheRest), progressByItemId: ["a-0": finished()])
    let screen = try ListsScreenState(catalog: catalog, actions: listsScreenActions())
    var recomputed = 0
    screen.onCaptionComputation = { if $0 == .tile { recomputed += 1 } }
    for _ in 0..<2 {
      try screen.synchronize()
      #expect(screen.presentations[list.id]?.folderPlaceLine == "1 of 2 read · Your lists")
    }
    #expect(recomputed == 0)
  }

  @Test func columnsAndBandsKeepEachPlaceTogether() throws {
    #expect([393, 651, 652, 971, 972, 1500].map { drawerColumns(width: CGFloat($0)) } == [1, 1, 2, 2, 3, 3])
    let catalog = f.catalog(preferences: [f.magic.id: .init(pinnedAtEpochMillis: 1)])
    let state = try ListsScreenState(catalog: catalog, actions: listsScreenActions())
    for count in 1...3 {
      try state.resizeGrid(columns: count)
      let sections = try catalog.drawer(columns: count)
      let bands = drawerBands(sections, columns: count)
      let piles = state.rows.filter(\.isDrawer)
      #expect(piles.count == bands.count)
      let lists = piles.flatMap(\.cells).compactMap { placed -> UserList? in
        if case .Folder(_, let list, _, _, _, _, _) = placed.cell { return list }
        return nil
      }
      #expect(lists.count == 7)
      #expect(Set(lists) == Set(catalog.visibleOf(.All)))
      #expect(piles.allSatisfy { $0.cells.count == $0.lines * count })
      if count == 1 {
        #expect(lists == [f.magic, f.wantToRead, f.mine, f.smart, f.readingList, f.collection, f.shelf])
        #expect(lists.first == f.magic)
        #expect(state.rows.count == 2)
      } else {
        #expect(sections.last?.lists == [f.magic, f.shelf])
        #expect(bands.map { $0.map(\.width) } == (count == 2 ? [[1, 1], [2]] : [[1, 1, 1]]))
        #expect(state.cells.contains { if case .Blank = $0.cell { true } else { false } })
        #expect(state.rows.filter { $0.cells.first?.cell.isHeading == true }.count == bands.count)
      }
    }
    let pair = Array(try catalog.drawer(columns: 3).prefix(2))
    #expect(drawerBands(pair, columns: 3).first?.map(\.width) == [2, 1])
  }

  @Test func wordsAndMarksForEveryKind() throws {
    let values: [(UserList, String)] = [
      (f.mine, "2 books"), (f.wantToRead, "2 books"), (f.smart, "Empty · Smart list"),
      (f.collection, "1 series · Collection"), (f.readingList, "2 issues · Reading list"),
      (f.magic, "1 book · Magic shelf"), (f.shelf, "3 books · Shelf"),
      (f.list("s", "Stalled", .Stalled, 1), "1 book · Fills itself"),
      (f.list("f", "Finished", .Finished, 2), "2 books · Fills itself")
    ]
    for (list, expected) in values { #expect(list.folderLine([:], withPlace: false) == expected) }
    #expect(f.smart.folderLine([:], withPlace: true) == "Empty · Your lists")
    #expect(f.readingList.folderLine(["kavita:shelf:1:0": finished()], withPlace: true) == "1 of 2 read · Kavita")
    #expect(f.server("k", "One", .ServerReadingList, .KAVITA, 1).folderLine([:], withPlace: false) == "1 issue · Reading list")
    let series = entry(try seriesContainerId(sourceType: .KAVITA, seriesKey: "a"), 0)
    #expect(testList(entries: [series]).folderLine([:], withPlace: false) == "1 title")
    #expect(testList(entries: [entry("b", 1), series]).folderLine([:], withPlace: false) == "2 titles")
    let marks = f.magic.folderMarks(pinned: true)
    #expect(AppListFolderWords(name: "List", line: "1 book", marks: marks).value == "1 book, Pinned, Updates itself")
  }

  @Test func newestFinishedBooksAndPinChanges() throws {
    let done = testList("done", kind: .Finished, entries: (1...4).map { entry(String($0), $0, added: Int64($0)) })
      .copy { $0.order = .DateAdded }
    let state = try ListsScreenState(catalog: f.catalog(own: [done]), actions: listsScreenActions())
    #expect(state.presentations["done"]?.folderBooks.map(\.id) == ["4", "3", "2"])
    #expect(state.presentations["done"]?.folderPlaceLine == "4 books · Fills itself")
    try state.update(catalog: f.catalog(own: [done], preferences: ["done": .init(pinnedAtEpochMillis: 1)]),
                     underWay: nil, itemsById: [:], choices: .init())
    #expect(state.presentations["done"]?.marks == [.pinned, .updatesItself])
  }

  @Test(arguments: [200, 1000]) func largeDrawerAndPositionRoundTrip(count: Int) throws {
    let lists = (0..<count).map { f.list("id\($0)", "List \($0)", .User, 3) }
    let catalog = f.catalog(own: lists, servers: [])
    let start = ContinuousClock.now
    let state = try ListsScreenState(catalog: catalog, actions: listsScreenActions())
    #expect(start.duration(to: .now) < .seconds(2))
    for columns in 1...3 {
      try state.resizeGrid(columns: columns)
      let firstPile = state.rows.first { $0.isDrawer }
      let pile = try #require(firstPile)
      let size = columns == 1 ? AppListFolderDefaults.phone() : AppListFolderDefaults.tablet()
      #expect(pile.lines == rowsIn(count, columns))
      for line in 0..<pile.lines {
        let index = pile.firstCellIndex + line * columns
        for offset in [0, 17, Int(size.pitch) - 1] {
          let y = pile.y(index: index, offset: offset, size: size)
          #expect(pile.position(y: y, size: size) == ListsGridState(firstVisibleItemIndex: index, firstVisibleItemScrollOffset: offset))
          let range = size.drawer.range(scrolled: y - pile.top, viewport: 730, count: pile.lines, height: size.height)
          #expect(range.contains(line) && range.count <= Int(730 / size.pitch) + 10)
        }
        #expect(pile.front(y: pile.jump(index: index, size: size), size: size) == index)
      }
    }
  }

  @Test func thePageEndsWithTheLastFolderInFront() throws {
    let size = AppListFolderDefaults.phone()
    for count in [2, 5, 30] {
      let lists = (0..<count).map { f.list("id\($0)", "List \($0)", .User) }
      let state = try ListsScreenState(catalog: f.catalog(own: lists, servers: []), actions: listsScreenActions())
      let pile = try #require(state.rows.last)
      let room = try #require(pile.roomBelow(viewport: 730, size: size))
      let end = pile.top + pile.height(size) + room - 730
      let last = pile.lines - 1
      #expect(end == pile.jump(index: pile.firstCellIndex + last, size: size))
      #expect(pile.front(y: end, size: size) == pile.firstCellIndex + last)
      #expect(pile.front(y: end - 1, size: size) == pile.firstCellIndex + last - 1)
      try state.resizeGrid(columns: 2)
      #expect(state.rows.last?.roomBelow(viewport: 730, size: size) == nil)
    }
    let one = try ListsScreenState(catalog: f.catalog(own: [f.list("a", "A", .User)], servers: []), actions: listsScreenActions())
    #expect(one.rows.last?.roomBelow(viewport: 730, size: size) == nil)
  }

  @Test func resizeKeepsTheFolderAndLetterUsesTheFront() throws {
    let lists = (0..<30).map { f.list("id\($0)", $0 < 16 ? "A \($0)" : "B \($0)", .User) }
    let state = try ListsScreenState(catalog: f.catalog(own: lists, servers: []), actions: listsScreenActions())
    try state.setFilter(.Yours)
    try state.setChoice(.init(kind: .All, sort: .Name, view: .Covers))
    let target = try #require(state.letterTargets["B"])
    let row = try #require(state.rows.last)
    let size = AppListFolderDefaults.phone()
    let y = row.jump(index: target, size: size)
    let saved = row.position(y: y, size: size)
    #expect(saved.firstVisibleItemIndex == target - 1)
    state.reportScroll(index: saved.firstVisibleItemIndex, offset: saved.firstVisibleItemScrollOffset, front: row.front(y: y, size: size))
    #expect(state.currentLetter == "B")
    state.reportScroll(index: target + 1, offset: saved.firstVisibleItemScrollOffset)
    try state.resizeGrid(columns: 3)
    #expect(state.route.gridState.firstVisibleItemIndex == row.firstCellIndex + 15)
    #expect(state.route.gridState.firstVisibleItemScrollOffset == saved.firstVisibleItemScrollOffset)
    try state.resizeGrid(columns: 1, overlaps: false)
    #expect(state.rows.filter(\.isDrawer).count == 30)
  }

  @Test func resizingAllFindsTheSameListAcrossDifferentBands() throws {
    let own = (0..<7).map { f.list("id\($0)", "My list \($0)", .User, 1) }
    let state = try ListsScreenState(catalog: f.catalog(own: own), actions: listsScreenActions())
    state.reportScroll(index: 6, offset: 23)
    try state.resizeGrid(columns: 3)
    let grid = state.route.gridState
    let restored = try #require(state.cells.dropFirst(grid.firstVisibleItemIndex).first)
    if case .Folder("yours", let list, _, _, _, _, _) = restored.cell {
      #expect(list.id == "id5")
    } else { Issue.record("Lost the first visible folder") }
    #expect(grid.firstVisibleItemScrollOffset == 23)
    try state.resizeGrid(columns: 1)
    #expect(state.route.gridState.firstVisibleItemIndex == 6)
    #expect(state.route.gridState.firstVisibleItemScrollOffset == 23)
  }

  @Test func jacketMatchesTheLibraryAndUsesASmallVariant() {
    let request = LibraryCoverImageRequest(imageURL: "test", variant: ListFolderArt.variant, density: 3)
    #expect(request.size.width >= 240 && request.size.height >= 360)
    for variant in LibraryCoverImageVariant.allCases {
      let size = LibraryCoverImageRequest(imageURL: "test", variant: variant, density: 3).size
      #expect(size.width < 240 || size.width >= request.size.width)
    }
    for item in [listBook("title"), listBook("x").copy { $0.title = " The__ Blue\nRose " },
                 listBook("y").copy { $0.comicMetadata = .init(series: " Blue_Rose ", issueNumber: "2") }] {
      #expect(folderJacketTones(item) == loopCoverTones(libraryReadingSwatches(item, artwork: nil)))
    }
  }

  @Test func geometryAndLargeText() {
    let phone = AppListFolderDefaults.phone()
    #expect(phone.cover(0, width: 361) == CGRect(x: 267, y: 20, width: 76, height: 114))
    #expect(phone.cover(2, width: 361) == CGRect(x: 219, y: 38, width: 76, height: 114))
    #expect(phone.name(width: 361).maxX == 211)
    let large = AppListFolderDefaults.phone(textScale: 3, accessibility: true)
    #expect(large.height == 260 && large.pitch == 176 && !large.overlaps)
    #expect(large.name(width: 361).width == 321)
    #expect(AppListFolderDefaults.tablet().cover(0, width: 300).width == 80)
  }

  @Test func nameAndLineContrastAcrossThemes() {
    let palette = [loopCoverTones(nil)] + stride(from: 0, to: 360, by: 10).map { loopCoverTonesOf(hue: Float($0)) }
    for theme in DesignTokens.themes {
      var env = EnvironmentValues()
      env.appTheme = theme
      let colors = env.loopColors
      func ratio(_ ink: Color, _ ground: Color) -> Float {
        let bg = ground.resolve(in: env)
        let fg = ink.resolve(in: env)
        let a = fg.opacity
        func over(_ value: Float, _ base: Float) -> Double { Double(value * a + base * (1 - a)) }
        let text = AppRGBA(red: over(fg.red, bg.red), green: over(fg.green, bg.green),
                           blue: over(fg.blue, bg.blue), alpha: 1)
        return contrastRatio(text, AppRGBA(red: Double(bg.red), green: Double(bg.green), blue: Double(bg.blue), alpha: 1))
      }
      #expect(ratio(colors.onBackground, colors.raised) >= 4.5, "\(theme.id)")
      #expect(ratio(colors.muted, colors.raised) >= 4.5, "\(theme.id)")
      let grounds = colors.highContrast ? [colors.raised] : palette.flatMap { [$0.deep.color, $0.glow.color, $0.night.color] }
      for ground in grounds {
        #expect(ratio(colors.coverInk, ground) >= 4.5, "\(theme.id)")
        #expect(ratio(colors.coverSecondInk, ground) >= 4.5, "\(theme.id)")
      }
    }
  }
}
