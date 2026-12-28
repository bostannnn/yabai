#if os(macOS) && DEBUG
import AppKit
import CoreModel
import SwiftUI
import Testing
import YabaiUI
@testable import FeatureLibrary

@MainActor private final class FoldVisit {
  let page = LibraryFoldPage()
  let state: LibraryScreenState
  let mount: ScreenTestMount<AnyView>
  var fold: LibraryFoldState { page.fold }

  init(count: Int = 100, saved: LibraryScrollPosition = .init(), height: CGFloat? = nil) {
    let books = (0..<count).map {
      screenItem(String($0), title: ($0 < 30 ? "Alice " : "Mira ") + String($0), format: .EPUB)
    }
    var input = LibraryScreenInput(source: .KAVITA, browseContextKey: "home", items: books)
    input.foldPage = page
    input.selectAnyItem = true
    input.sortMode = .TITLE
    input.initialScrollPosition = saved
    page.update(.init(books: books.prefix(3).map {
      .init(entry: .init(item: $0, progress: nil, lastReadAtEpochMillis: 1))
    }))
    state = LibraryScreenState(input: input)
    let counts = BodyCounts()
    mount = ScreenTestMount(AnyView(LibraryScreen(state: state)
      .frame(height: height)
      .environment(\._accessibilityReduceMotion, true)
      .environment(\.pileBody, PileBodyProbe { counts.values[$0, default: 0] += 1 })))
    probe = counts
  }

  private final class BodyCounts { var values: [String: Int] = [:] }
  private let probe: BodyCounts
  var evaluations: [String: Int] { probe.values }

  func close() { mount.close() }
  func settle(_ check: () -> Bool) async throws { try await mount.settle(until: check) }

  func at(_ position: LibraryScrollPosition, sourceLocation: SourceLocation = #_sourceLocation) async throws {
    try await settle {
      self.page.metrics.width > 0 && self.state.visibleIndices.contains(position.index)
        && self.state.scrollPosition == position && self.state.pendingScrollRestore == nil
    }
    #expect(state.scrollPosition == position, "Fold offset \(fold.offset) of \(fold.range), held \(fold.held)",
            sourceLocation: sourceLocation)
  }

  func change(_ edit: (inout LibraryScreenInput) -> Void) {
    var input = state.input
    edit(&input)
    state.update(input)
  }

  var lists: [NSScrollView] {
    func found(_ view: NSView) -> [NSScrollView] {
      if let scroll = view as? NSScrollView { return [scroll] }
      return view.subviews.flatMap(found)
    }
    return found(mount.host)
  }

  func move(_ y: CGFloat) throws {
    let scroll = try #require(lists.first)
    let clip = scroll.contentView
    clip.scroll(to: .init(x: 0, y: y))
    scroll.reflectScrolledClipView(clip)
    mount.host.layoutSubtreeIfNeeded()
  }
}

@MainActor struct LibraryFoldViewportTests {
  let up = LibraryScrollPosition(index: 1)

  /// The dock goes away under the finger and the page updates with it.
  @Test func aPageUpdateLeavesTheListUnderTheFinger() async throws {
    let visit = FoldVisit()
    defer { visit.close() }
    try await visit.at(.init())
    let place = visit.fold.range + 300
    try visit.move(place)
    try await visit.settle { visit.state.scrollPosition.index > 1 }
    let seen = visit.state.scrollPosition
    visit.fold.scroll = visit.fold.scroll
    for _ in 0..<10 { try await Task.sleep(for: .milliseconds(20)) }
    #expect(visit.state.scrollPosition == seen)
    #expect(visit.fold.scroll.viewID(type: LibraryRowID.self) == nil, "The row SwiftUI reports became a command")
  }

  /// SwiftUI repeats the last command when the page's edges change, so where a finger leaves the list becomes the command.
  @Test func theListRestsAtItsOwnPlace() async throws {
    let visit = FoldVisit()
    defer { visit.close() }
    try await visit.at(.init())
    let place = visit.fold.range + 300
    try visit.move(place)
    try await visit.settle { visit.state.scrollPosition.index > 1 && visit.fold.y == place }
    let seen = visit.state.scrollPosition
    #expect(visit.fold.scroll.y != place)
    visit.fold.keepPlace()
    #expect(visit.fold.scroll.y == place)
    for _ in 0..<10 { try await Task.sleep(for: .milliseconds(20)) }
    #expect(visit.state.scrollPosition == seen)
  }

  /// The list is built anew when it can be pulled to refresh, and the old one may leave seconds after the new one came.
  @Test func aListThatLeavesLateTakesNothingFromTheOneThatReplacedIt() async throws {
    let visit = FoldVisit()
    defer { visit.close() }
    try await visit.at(.init())
    let old = try #require(visit.lists.first)
    withAnimation(.linear(duration: 0.5)) {
      visit.change { $0.refreshAction = .init(enabled: true, refreshing: false, onRefresh: {}) }
    }
    try await visit.settle { visit.lists.contains { $0 !== old } }
    #expect(visit.lists.contains { $0 === old }, "The old list left at once, so this proves nothing")
    visit.fold.phase = .interacting
    try await visit.settle { !visit.lists.contains { $0 === old } }
    try await Task.sleep(for: .milliseconds(100))
    #expect(visit.fold.phase == .interacting, "The old list let go of the finger on the new one")
    visit.fold.phase = .idle
    try visit.move(visit.fold.range + 300)
    try await visit.settle { visit.state.scrollPosition.index > 1 }
    #expect(!visit.state.visibleIndices.contains(0))
  }

  @Test func refreshUsesTheRestingInsetAndTheHeadingHasNoMovingFrame() async throws {
    let visit = FoldVisit()
    defer { visit.close() }
    try await visit.at(.init())
    let geometry = ScrollGeometry(contentOffset: CGPoint(x: 0, y: -60),
      contentSize: CGSize(width: 393, height: 1500),
      contentInsets: .init(top: 60, leading: 0, bottom: 0, trailing: 0),
      containerSize: CGSize(width: 393, height: 641))
    let id = visit.state.viewportID
    let value = LibraryViewport(id: id, geometry: geometry, folding: true)
    #expect(LibraryViewport(id: id, geometry: geometry, folding: false).offset == 0)
    visit.fold.move(to: value.offset)
    #expect(visit.fold.pulled == 60 && visit.fold.listTop == visit.fold.range + 60)
    let rows = LibraryFoldRows(range: 320, heading: 60, sticky: true, beside: false)
    let frames = [LibraryRowFrame(index: 2, frame: .init(x: 0, y: 390, width: 100, height: 180)),
                  LibraryRowFrame(index: 4, frame: .init(x: 0, y: 592, width: 100, height: 180))]
    for (offset, expected) in [(0, LibraryScrollPosition()), (180, .init(offset: 360)), (320, up)] {
      rows.report(frames, geometry: .init(id: id, offset: CGFloat(offset), height: 641),
                  scale: 2, state: visit.state, moving: true)
      #expect(visit.state.scrollPosition == expected && !visit.state.backToTopVisible)
    }
    rows.report(frames, geometry: .init(id: id, offset: 510, height: 641),
                scale: 2, state: visit.state, moving: false)
    #expect(visit.state.visibleIndices == [4])
    #expect(visit.state.scrollPosition == .init(index: 4))
  }

  @Test func savedPositionsAndALetterLandBelowThePinnedHeading() async throws {
    let saved = LibraryScrollPosition(index: 32, offset: 24)
    let visit = FoldVisit(saved: saved)
    defer { visit.close() }
    try await visit.at(saved)
    #expect(visit.state.activeLetter == "M" && visit.state.backToTopVisible)
    visit.state.requestScroll(up)
    try await visit.at(up)
    #expect(visit.state.activeLetter == "A" && !visit.state.backToTopVisible)
    visit.state.jump(to: "M")
    try await visit.at(.init(index: 32))
    #expect(visit.state.activeLetter == "M")
    visit.state.requestScrollToTop()
    try await visit.at(.init())
    #expect(!visit.state.listAtTop)
  }

  @Test func aPickBringsTheListUpAndThePilesButtonGoesBackToThePile() async throws {
    let visit = FoldVisit()
    defer { visit.close() }
    try await visit.at(.init())
    let left = LibraryFilterState(readingStatuses: [.NOT_STARTED])
    func show(_ filters: LibraryFilterState, _ key: String) {
      visit.change { $0.filters = filters; $0.browseContextKey = key }
    }
    show(.init(readingStatuses: [.IN_PROGRESS]), "reading")
    try await visit.at(up)
    visit.state.requestScrollToTop()
    try await visit.at(.init())
    visit.state.backToPile = left
    show(left, "left")
    try await visit.at(.init())
    #expect(!visit.fold.isUp && visit.state.backToPile == nil)
    show(.init(), "home")
    try await visit.at(up)
  }

  @Test func pileReturnBeatsASavedGenreAndAShorterReadingListStillComesUp() async throws {
    let visit = FoldVisit()
    defer { visit.close() }
    try await visit.at(.init())
    let reading = LibraryFilterState(readingStatuses: [.IN_PROGRESS])
    let saved = LibraryScrollPosition(index: 32, offset: 24)
    let books = visit.state.input.items
    visit.change {
      $0.filters = reading
      $0.browseContextKey = "reading"
      $0.initialScrollPosition = saved
      $0.items = Array(books.prefix(2))
    }
    visit.change { $0.initialScrollPosition = saved }
    try await visit.at(up)
    visit.state.requestScrollToTop()
    try await visit.at(.init())
    let genre = LibraryFilterState(genres: ["Noir"])
    visit.change {
      $0.filters = reading.copy { $0.genres = genre.genres }
      $0.browseContextKey = "reading-noir"
      $0.initialScrollPosition = .init()
    }
    try await visit.at(up)
    visit.state.requestScrollToTop()
    try await visit.at(.init())
    visit.state.backToPile = genre
    visit.change {
      $0.filters = genre
      $0.browseContextKey = "noir"
      $0.initialScrollPosition = saved
      $0.items = books
    }
    visit.change { $0.initialScrollPosition = saved }
    try await visit.at(.init())
    #expect(visit.state.backToPile == nil && !visit.fold.isUp)
    visit.change {
      $0.filters = reading
      $0.browseContextKey = "reading"
    }
    try await visit.at(saved)
  }

  @Test func aMovingViewportCannotCancelTheHeadingWhenPicksChange() async throws {
    var input = LibraryScreenInput(source: .KAVITA, browseContextKey: "home")
    input.foldPage = LibraryFoldPage()
    let state = LibraryScreenState(input: input)
    input.filters = .init(readingStatuses: [.IN_PROGRESS])
    state.update(input)
    input.browseContextKey = "reading"
    state.update(input)
    state.reportViewport(position: .init(), visible: [0], scrolling: true)
    state.update(input)
    try await state.restoreIfReady()
    #expect(state.scrollCommand?.position == up && state.pendingScrollRestore == nil)
  }

  @Test func aScrollNeverStopsHalfWayEvenAfterResize() async throws {
    let visit = FoldVisit(saved: .init(offset: 15))
    defer { visit.close() }
    try await visit.at(.init())
    let range = visit.fold.range
    try visit.move(range * 0.6)
    try await visit.settle { visit.fold.isUp }
    visit.mount.window.setContentSize(.init(width: 393, height: 850))
    try await visit.settle { visit.fold.range != range && visit.fold.isUp }
    try await visit.at(up)
    visit.state.backToTop()
    try await visit.at(.init())
  }

  @Test func aLowWindowStartsWithTheListAndThePileIsAPullAway() async throws {
    let low = FoldVisit(height: 430)
    defer { low.close() }
    try await low.at(up)
    #expect(low.fold.isUp && low.page.metrics.startsUp)
    try low.move(low.fold.range * 0.2)
    try await low.at(.init())
    #expect(!low.fold.isUp)
  }

  @Test func loadingKeepsTheHeadersHeightAndRestoringPastHalfWayFinishesTheFold() async throws {
    let visit = FoldVisit(saved: .init(offset: 340))
    defer { visit.close() }
    try await visit.at(up)
    let books = visit.page.books
    let range = visit.fold.range
    visit.page.update(.init(isLoading: true))
    #expect(visit.page.isLoading && visit.fold.range == range)
    visit.page.update(.init(books: books))
    #expect(!visit.page.isLoading && visit.fold.range == range)
    try await visit.at(up)
    visit.page.update(.init())
    try await visit.settle { visit.fold.range < range && abs(visit.fold.offset - visit.fold.range) < 1 }
    try await visit.at(up)
  }

  @Test func aFewBooksCanStillComeAllTheWayUpAndAListCanGetShort() async throws {
    let visit = FoldVisit(count: 2)
    defer { visit.close() }
    try await visit.at(.init())
    visit.state.requestScroll(up)
    try await visit.at(up)
    #expect(abs(visit.fold.offset - visit.fold.range) <= 1)
    visit.change { $0.items = (0..<80).map { screenItem(String($0)) } }
    try await visit.settle { visit.state.visibleIndices.contains(5) }
    try await visit.at(up)
    visit.change { $0.items = [] }
    try await visit.settle { !visit.state.visibleIndices.contains(3) }
    try await visit.at(up)
    #expect(visit.fold.isUp)
  }

  @Test func resultsAndPickingBringTheListUpAndOnlyUndoTheirOwnMove() async throws {
    let visit = FoldVisit()
    defer { visit.close() }
    try await visit.at(.init())
    visit.change { $0.searchQuery = "Alice"; $0.browseContextKey = "results" }
    try await visit.at(up)
    #expect(visit.fold.held)
    try visit.move(0)
    // Give the native clip change a layout pass before asking for the same position again.
    try await Task.sleep(for: .milliseconds(50))
    try await visit.at(up)
    #expect(visit.fold.isUp)
    visit.change { $0.searchQuery = ""; $0.browseContextKey = "home" }
    try await visit.at(.init())
    try await visit.settle { !visit.fold.held && !visit.fold.isUp }
    #expect(!visit.fold.held && !visit.fold.isUp)
    visit.state.startSelection(item: visit.state.item(at: 0))
    try await visit.at(up)
    #expect(visit.fold.held && !visit.state.showsSelectionGridOnly)
    visit.state.closeSelection()
    try await visit.at(.init())
    visit.change { $0.addingToList = "Summer" }
    try await visit.at(up)
    visit.state.requestScroll(.init(index: 32, offset: 12))
    try await visit.at(.init(index: 32, offset: 12))
    visit.change { $0.addingToList = nil }
    try await visit.settle { !visit.fold.held }
    #expect(visit.state.scrollPosition.index == 32)
    visit.state.startSelection()
    try await visit.settle { visit.fold.held }
    #expect(visit.state.scrollPosition == .init(index: 32, offset: 12))
    visit.state.backToTop()
    try await visit.at(up)
    visit.state.closeSelection()
    try await visit.settle { !visit.fold.held }
    #expect(visit.fold.isUp)
  }

  @Test func anotherOrderLeavesTheHeaderAloneAndAPickedViewBringsResultsUp() async throws {
    let visit = FoldVisit()
    defer { visit.close() }
    try await visit.at(.init())
    visit.change { $0.sortMode = .AUTHOR; $0.browseContextKey = "author" }
    try await visit.at(.init())
    visit.change {
      $0.filters = $0.filters.withView(.InProgress, source: $0.source)
      $0.browseContextKey = "reading"
      $0.items = Array($0.items.prefix(2))
    }
    try await visit.at(up)
    #expect(visit.state.itemCount == 2 && !visit.fold.held)
    visit.change { $0.browseContextKey = "added"; $0.sortMode = .DATE_ADDED; $0.scrollToTopRequest += 1 }
    try await visit.at(up)
    visit.change { $0.items.insert(screenItem("new"), at: 0) }
    try await visit.settle { visit.state.scrollCommand?.position == up && visit.fold.isUp }
    visit.state.backToTop()
    try await visit.at(.init())
    visit.change { $0.items.insert(screenItem("another"), at: 0) }
    try await visit.at(.init())
    #expect(visit.state.scrollCommand?.position == .init())
  }

  @Test func aSearchCanRotateToABesidePileAndOnlyOrdinarySelectionLocksIt() async throws {
    let visit = FoldVisit()
    defer { visit.close() }
    try await visit.at(.init())
    visit.change { $0.searchQuery = "Alice"; $0.browseContextKey = "results" }
    try await visit.at(up)
    #expect(visit.fold.held)
    visit.mount.window.setContentSize(.init(width: 1150, height: 760))
    try await visit.settle { visit.fold.apart && !visit.fold.held && !visit.fold.isUp }
    visit.change { $0.searchQuery = ""; $0.filterListMode = .init(
      title: "Books", primaryLabel: "Save", onPrimary: {}, onCancel: {}) }
    visit.state.startSelection()
    try await visit.settle { visit.fold.held }
    visit.state.closeSelection()
    try await visit.settle { !visit.fold.held }
    visit.change { $0.filterListMode = nil; $0.addingToList = "Summer" }
    visit.state.startSelection()
    visit.mount.host.layoutSubtreeIfNeeded()
    #expect(visit.state.selectionMode && !visit.fold.held && !visit.fold.isUp)
    visit.state.closeSelection()
    visit.change { $0.addingToList = nil; $0.searchQuery = "Alice" }
    visit.mount.window.setContentSize(.init(width: 393, height: 700))
    try await visit.settle { !visit.fold.apart && visit.fold.held && visit.fold.isUp }
    try await visit.at(up)
  }

  @Test func paneAndLowWindowUseTheWholeWindowAndKeepTheBook() async throws {
    let visit = FoldVisit()
    defer { visit.close() }
    try await visit.at(.init())
    let page = visit.page
    page.pile.show(1)
    visit.mount.window.setContentSize(.init(width: 1150, height: 760))
    try await visit.settle { page.metrics.width < 500 && page.metrics.width > 393 && !page.fold.isUp }
    visit.state.shelvesHidden = true
    try await visit.settle { page.fold.isUp && page.metrics.width == 1150 }
    visit.state.shelvesHidden = false
    try await visit.settle { !page.fold.isUp && page.metrics.width < 500 }
    #expect(page.pile.settled == 1)
    let low = LibraryFoldWindow(size: .init(width: 844, height: 400), status: 30, scale: 1)
    #expect(low.pane == nil)
    low.measure(page, hidden: false)
    #expect(page.metrics.startsUp)
    let portrait = LibraryFoldWindow(size: .init(width: 820, height: 1100), status: 40, scale: 1)
    portrait.measure(page, hidden: false)
    #expect(portrait.pane == nil && page.metrics.cover == CGSize(width: 200, height: 300))
  }
}

extension LibraryScrollWorkTests {
  @Test func aScrollThroughTheListDoesNotRebuildTheGridOrThePile() async throws {
    let visit = FoldVisit(count: 240)
    defer { visit.close() }
    try await visit.at(.init())
    let start = visit.fold.range + 600
    try visit.move(start)
    try await visit.settle { visit.state.scrollPosition.index > 2 }
    let before = visit.evaluations
    let first = visit.state.scrollPosition
    #expect(before["grid"] != nil && before["layer"] != nil)
    for step in 1...12 {
      let last = visit.state.scrollPosition
      try visit.move(start + CGFloat(step * 100))
      try await visit.settle { visit.state.scrollPosition != last }
    }
    #expect(visit.state.scrollPosition.index > first.index)
    #expect(before == visit.evaluations)
  }
}
#endif
