import CoreModel
import FeatureLibrary
import SwiftUI
import Testing
@testable import FeatureLists
@testable import YabaiUI

@MainActor struct LoopListPageTests {
  @Test func mangaUsesVolumesInASeriesRow() throws {
    let volume = ReadableItem(id: "v1", sourceType: .KAVITA, libraryId: "library",
      title: "Story", format: .CBZ, comicMetadata: .init(series: "Story", issueNumber: "v1"))
    let series = try buildSeriesContainer(sourceType: .KAVITA, seriesKey: "story", issues: [volume])
    let row = UserListBook(entry: entry("a", 0), item: series, progress: nil)
    #expect(try row.seriesRowLine() == "1 volume")
  }

  @Test func backNeedsDistanceOrForwardSpeedAndNeverReversing() {
    #expect(!appBackCommits(share: 0.5, velocity: 400))
    #expect(appBackCommits(share: 0.51, velocity: 0))
    #expect(appBackCommits(share: 0.1, velocity: 401))
    #expect(!appBackCommits(share: 0.95, velocity: -1))
    #expect(!appBackCommits(share: 0, velocity: -500))
  }

  @Test func drawerAndPageKeepSeparatePlacesAndSelectionGetsBackFirst() throws {
    let f = ListsBrowseTest()
    let drawer = try ListsScreenState(catalog: f.catalog(), actions: listsScreenActions())
    let route = drawer.route
    drawer.reportScroll(index: 2, offset: 19)
    route.openList(f.mine.id)
    drawer.reportScroll(index: 2, offset: 19)
    #expect(!route.scrolled)
    route.scrolled = true
    route.openList(f.mine.id)
    #expect(route.scrolled)
    route.bookSelection = []
    #expect(route.back() && route.bookSelection == nil && route.openListId == f.mine.id)
    #expect(route.back() && route.openListId == nil)
    #expect(route.gridState == ListsGridState(firstVisibleItemIndex: 2, firstVisibleItemScrollOffset: 19))
  }

  @Test func pageMenuOrderAndActions() throws {
    let f = ListsBrowseTest()
    let smart = f.smart.copy { $0.smart = .init(rules: .init()) }
    let automatic = ["pin", "hide"]
    let hand = ["add", "edit", "select", "rename", "pin", "hide", "delete"]
    let rules = ["filters", "rename", "pin", "hide", "delete"]
    let cases: [(UserList, [String])] = [
      (f.mine, ["add", "edit", "select", "keep", "rename", "pin", "hide", "delete"]),
      (f.wantToRead, ["add", "edit", "select", "keep", "pin", "hide"]),
      (f.mine.copy { $0.entries = [] }, ["add", "edit", "rename", "pin", "hide", "delete"]),
      (smart, rules), (f.magic.copy { $0.smart = smart.smart }, rules),
      (f.magic, ["rename", "pin", "hide", "delete"]),
      (f.shelf, hand), (f.readingList, hand),
      (f.collection, ["edit", "rename", "pin", "hide", "delete"]),
      (f.readingList.copy { $0.server?.isOwned = false }, automatic),
      (f.emptyStalled, automatic), (testList(kind: .Finished), automatic)
    ]
    for (list, ids) in cases {
      var edited = false
      var keep: Bool?
      let state = try UserListPageState(list: list, books: list.books([:], [:]), canSelect: true,
        allowsBookChanges: { $0.takesBooksByHand }, onOpenBook: { _ in }, onEdit: { edited = true },
        onAddBooks: {}, onFilters: { _ in })
      let line = try list.downloadLine(itemsById: [:], progress: [:], onDevice: [])
      func menu() -> [AppContextAction] {
        state.menu(preference: .init(), keepDownloadedLine: line, onSetKeepDownloaded: { keep = $0 },
                   onPin: { _ in }, onHide: { _ in })
      }
      #expect(menu().map(\.id) == ids, "\(list.kind)")
      if let edit = menu().first(where: { $0.id == "edit" || $0.id == "filters" }) {
        edit.action()
        #expect(edited)
        if edit.id == "edit" { #expect(edit.supporting == "Order and books") }
      }
      if let toggle = menu().first(where: { $0.id == "keep" }) {
        #expect(toggle.supporting == line.map { "Off · " + $0 })
        toggle.action()
        #expect(keep == true)
        try state.update(list: list.copy { $0.keepNextDownloaded = true }, books: state.books)
        let checked = try #require(menu().first { $0.id == "keep" })
        #expect(checked.icon == .Check && checked.supporting == line.map { "On · " + $0 })
        checked.action()
        #expect(keep == false)
      }
    }
  }

  @Test(arguments: UserListKind.allCases) func pageFacts(kind: UserListKind) throws {
    let list = testList(kind: kind, entries: [entry("a", 0), entry("b", 1)])
    var catalog = items("a", "b")
    catalog["a"]?.pageCount = 740
    catalog["b"]?.pageCount = 310
    catalog["a"]?.issueCount = 7
    catalog["b"]?.issueCount = 3
    let page = try ListsPageAndSheetsAddedTest().page(list, list.books(catalog, ["a": finished()]))
    let collection = kind == .ServerCollection
    #expect(page.facts.heading == (collection ? "Series" : "Books"))
    #expect(page.facts.count == (collection ? "2 series" : kind == .ServerReadingList ? "2 issues" : "2 books"))
    let extra = collection ? ["10 issues"] : kind == .Finished ? [] : ["1 read"]
    #expect(page.facts.details == extra + ["1,050 pages"])
    catalog["b"]?.pageCount = nil
    try page.update(list: list, books: list.books(catalog, ["a": finished()]))
    #expect(page.facts.details == extra)
  }

  @Test func mixedFinishedTitlesAndMissingIssues() throws {
    let series = try seriesContainerId(sourceType: .KAVITA, seriesKey: "vol")
    let list = testList(kind: .Finished, entries: [entry(series, 0), entry("b", 1)])
    let page = try ListsPageAndSheetsAddedTest().page(list, list.books(items(series, "b"), [:]))
    #expect(page.facts.heading == "Titles" && page.facts.count == "2 titles")
    #expect(page.facts.details == ["1 book", "1 series"])
    let missing = testList(entries: [entry("cbl:1", 0)])
    try page.update(list: missing, books: missing.books([:], [:]))
    #expect(page.facts.count == "1 book" && page.facts.details == ["1 missing"])
  }

  @Test func resumeAndColumns() {
    var book = UserListBook(entry: entry("a", 0), item: listBook("a"), progress: nil)
    #expect(book.resumeLabel == "Read next")
    book.progress = .init(label: "", fraction: 0.25, pageCount: 48)
    #expect(book.resumeLabel == "Continue · page 12")
    book.progress?.currentPage = 7
    #expect(book.resumeLabel == "Continue · page 7")
    for width: CGFloat in [375, 393, 430, 699, 700, 852, 1080] {
      for size in LibraryCoverSize.allCases {
        let grid = try? libraryGridColumns(availableWidth: Float(width - 2 * appGutter()),
          metrics: .init(cellSizeDp: size.cellSizeDp), pixelsPerPoint: 3)
        #expect(UserListPageDefaults.columns(width: width, cellSizeDp: size.cellSizeDp, scale: 3) == grid?.count)
      }
    }
    #expect(UserListPageDefaults.columns(width: 393, cellSizeDp: 96, scale: 3) == 3)
    #expect(UserListPageDefaults.columns(width: 393, cellSizeDp: 176, scale: 3) == 2)
  }

  @Test func primaryAndSecondaryInkOnDeepAndGlass() {
    for theme in DesignTokens.themes {
      var env = EnvironmentValues()
      env.appTheme = theme
      let colors = env.loopColors
      let inks = [colors.coverInk, colors.coverSecondInk]
      let palette = [loopCoverTones(nil)] + stride(from: 0, to: 360, by: 5).map { loopCoverTonesOf(hue: Float($0)) }
      for tone in palette {
        for opacity in [0.0, 0.08, 0.10] {
          let ground = colors.highContrast ? colors.background : tone.deep.color
          let surface = ground.mix(with: colors.coverInk, by: opacity, in: .device)
          for ink in inks {
            let foreground = ink.resolve(in: env)
            let base = surface.resolve(in: env)
            func over(_ a: Float, _ b: Float) -> Double {
              Double(a * foreground.opacity + b * (1 - foreground.opacity))
            }
            let text = AppRGBA(red: over(foreground.red, base.red), green: over(foreground.green, base.green),
                               blue: over(foreground.blue, base.blue), alpha: 1)
            let bg = AppRGBA(red: Double(base.red), green: Double(base.green), blue: Double(base.blue), alpha: 1)
            #expect(contrastRatio(text, bg) >= 4.5, "\(theme.id) at \(opacity)")
          }
        }
      }
    }
  }
}
