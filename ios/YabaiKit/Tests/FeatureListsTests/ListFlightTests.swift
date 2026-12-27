import CoreModel
import Foundation
import Testing
import YabaiUI
@testable import FeatureLists

@MainActor struct ListFlightTests {
  let bounds = CGRect(x: 0, y: 0, width: 393, height: 730)
  let key = ListFolderKey("list:a", "all")
  let size = AppListFolderDefaults.phone()

  func place(_ y: CGFloat = 240, count: Int = 3) -> ListFolderPlace? {
    ListFolderPlace(slot: CGRect(x: 16, y: y, width: 361, height: 196),
      viewportY: y - 52, line: 0, count: count, slides: true, sinks: true, size: size)
  }

  func page(_ id: String = "list:a") throws -> UserListPageState {
    let list = testList(id, entries: [entry("a", 0), entry("b", 1)])
    return try UserListPageState(list: list, books: list.books(items("a", "b"), [:]),
      onOpenBook: { _ in }, onEdit: {}, onFilters: { _ in })
  }

  func layout(_ places: ListPagePlaces) {
    places.name = CGRect(x: 20, y: 60, width: 164, height: 36)
    places.covers[textKey("a")] = CGRect(x: 16, y: 360, width: 110, height: 165)
    places.covers[textKey("b")] = CGRect(x: 140, y: 360, width: 110, height: 165)
    places.sheetTop = 300
  }

  @Test func fewCoveredHalfVisibleAndEmpty() throws {
    let places = ListPagePlaces()
    layout(places)
    func plan(_ y: CGFloat, _ ids: [String] = ["a", "b"]) throws -> ListFlightPlan? {
      places.plan(key: key, from: try #require(place(y)), inside: bounds, items: ids)
    }
    let full = try #require(try plan(240))
    #expect(full.folder == CGRect(x: 16, y: 240, width: 361, height: 196))
    #expect(full.covers.map(\.index) == [0, 1])
    #expect(full.covers.first?.from == CGRect(x: 283, y: 260, width: 76, height: 114))
    #expect(full.name?.from.minX == 16 + AppLayout.inset)
    #expect(full.sheetTravel == 430)
    let covered = try #require(try plan(-52))
    #expect(covered.folder.minY == 52)
    #expect(abs(covered.folder.width - 361 * 0.966) < 0.001)
    #expect(abs(covered.covers[1].from.minY - (52 + 29 * 0.966)) < 0.001)
    #expect(place(-550, count: 10) == nil)
    #expect(try plan(632) != nil)
    #expect(try plan(671) != nil)
    #expect(try plan(672) == nil)
    #expect(try plan(240, [])?.covers.isEmpty == true)
    places.covers[textKey("a")] = nil
    places.covers[textKey("c")] = CGRect(x: 20, y: 731, width: 100, height: 150)
    #expect(try plan(240, ["a", "b", "c"])?.covers.map(\.index) == [1])
    places.scrolled = true
    #expect(try plan(240) == nil)
  }

  func opening() throws -> ListFlight {
    let flight = ListFlight()
    flight.bounds = bounds
    flight.folders[key] = place()
    flight.tap(key)
    flight.folders[key] = place(400)
    flight.request(try page())
    layout(flight.page)
    flight.layoutChanged()
    #expect(flight.ready)
    flight.measured()
    #expect(flight.plan?.folder.minY == 240)
    #expect(flight.hidesCover("a") && flight.hidesCover("b"))
    #expect(flight.isFlying && flight.spring?.stiffness == 78)
    return flight
  }

  func landed(_ flight: ListFlight, open: Bool) throws {
    flight.land(try #require(flight.spring))
    #expect(!flight.isFlying && !flight.measuring && flight.plan == nil && flight.spring == nil)
    #expect(!flight.hidesCover("a") && !flight.hidesCover("b"))
    #expect((flight.shown != nil) == open)
    #expect(flight.progress == (open ? 1 : 0))
  }

  @Test func openAndBackUseDifferentMeasurements() throws {
    let flight = try opening()
    try landed(flight, open: true)
    #expect(flight.focus == .name)
    flight.request(nil)
    #expect(flight.plan?.folder.minY == 400 && flight.spring?.stiffness == 125)
    try landed(flight, open: false)
    #expect(flight.focus == .folder(key))
  }

  @Test func cancelledAndCommittedSwipe() throws {
    let flight = try opening()
    try landed(flight, open: true)
    flight.swipe(1, reduced: false)
    #expect(abs(flight.progress - 0.4) < 0.0001)
    flight.release(commit: false, velocity: -393, reduced: false) { Issue.record("Unexpected Back") }
    #expect(flight.spring?.speed == 0.6)
    try landed(flight, open: true)
    flight.swipe(0.5, reduced: false)
    #expect(flight.progress == 0.7)
    flight.release(commit: true, velocity: 786, reduced: false) { flight.request(nil) }
    #expect(flight.spring?.speed == -1.2)
    try landed(flight, open: false)
  }

  @Test func interruptedBothWaysAndAnotherList() throws {
    let flight = try opening()
    let opening = try #require(flight.spring)
    let first = try #require(flight.shown)
    flight.request(nil)
    let back = try #require(flight.spring)
    flight.land(opening)
    #expect(flight.spring == back && flight.isFlying)
    flight.tap(key)
    flight.request(first)
    flight.land(back)
    #expect(flight.shown === first && flight.plan?.folder.minY == 240)
    try landed(flight, open: true)
    flight.request(nil)
    let next = try page("other")
    flight.request(next)
    #expect(flight.shown === first)
    flight.land(try #require(flight.spring))
    #expect(flight.shown === next && flight.measuring)
    layout(flight.page)
    flight.measured()
    #expect(flight.plan == nil)
    try landed(flight, open: true)
  }

  @Test func gestureTakesOverAtTheVisibleProgress() throws {
    let flight = try opening()
    let previous = try #require(flight.spring)
    flight.presentedProgress = 0.65
    flight.swipe(0.25, reduced: false)
    #expect(abs(flight.progress - 0.5) < 0.001)
    flight.land(previous)
    #expect(flight.isFlying)
    flight.release(commit: false, velocity: -50, reduced: false) { Issue.record("Unexpected Back") }
    try landed(flight, open: true)
  }

  @Test func windowLandingIgnoresAStaleCompletion() throws {
    let flight = try opening()
    let opening = try #require(flight.spring)
    try landed(flight, open: true)
    flight.request(nil)
    let closing = try #require(flight.spring)
    // A viewless withAnimation completes synchronously. Drive the model and
    // presentation separately here. The hosted test exercises SwiftUI.
    flight.target(closing)
    flight.presented(1, during: opening)
    flight.presented(0.001, during: closing)
    #expect(flight.isFlying)
    flight.presented(0.0004, during: closing)
    #expect(!flight.isFlying && flight.shown == nil && flight.plan == nil)
  }

  @Test func deletedScrolledAndRestored() throws {
    for deleted in [false, true] {
      let flight = try opening()
      try landed(flight, open: true)
      if deleted { flight.folders[key] = nil } else { flight.page.scrolled = true }
      flight.request(nil)
      #expect(flight.plan == nil)
      try landed(flight, open: false)
      flight.settle(try page())
      #expect(!flight.isFlying && flight.progress == 1)
      flight.request(nil)
      #expect(flight.plan == nil)
      try landed(flight, open: false)
    }
  }

  @Test func reducedMotionChangesOnlyOnCommit() throws {
    let flight = ListFlight()
    flight.tap(key)
    flight.request(try page(), reduced: true)
    flight.swipe(1, reduced: true)
    #expect(flight.progress == 1 && !flight.isFlying && flight.plan == nil)
    flight.release(commit: false, velocity: 0, reduced: true) { Issue.record("Unexpected Back") }
    #expect(flight.shown != nil)
    flight.release(commit: true, velocity: 0, reduced: true) { flight.request(nil, reduced: true) }
    #expect(flight.shown == nil && !flight.isFlying && flight.progress == 0)
    #expect(flight.focus == .folder(key))
  }
}

extension ListFlightTests {
  @Test func clockFollowsThePresentedWindowBothWays() throws {
    let flight = try opening()
    flight.clock = 24
    flight.colorAtTop = true
    let spring = try #require(flight.spring)
    flight.target(spring)
    #expect(!flight.colorUnderClock)
    flight.presented(0.89, during: spring)
    #expect(!flight.colorUnderClock)
    flight.presented(0.91, during: spring)
    #expect(flight.colorUnderClock && flight.isFlying)
    try landed(flight, open: true)
    flight.swipe(0.05, reduced: false)
    #expect(flight.colorUnderClock)
    flight.swipe(0.2, reduced: false)
    #expect(!flight.colorUnderClock)
    flight.swipe(0, reduced: false)
    #expect(flight.colorUnderClock)
    flight.release(commit: true, velocity: 0, reduced: false) { flight.request(nil) }
    let closing = try #require(flight.spring)
    flight.target(closing)
    #expect(flight.colorUnderClock)
    flight.presented(0.9, during: closing)
    #expect(!flight.colorUnderClock)
  }

  @Test func fadingPageChangesTheClockOnlyPastHalfway() throws {
    let flight = ListFlight()
    flight.request(try page())
    layout(flight.page)
    flight.measured()
    flight.colorAtTop = true
    let move = try #require(flight.spring)
    flight.presented(0.5, during: move)
    #expect(!flight.colorUnderClock)
    flight.presented(0.51, during: move)
    #expect(flight.colorUnderClock)
    flight.colorAtTop = false
    #expect(!flight.colorUnderClock)
  }
}
