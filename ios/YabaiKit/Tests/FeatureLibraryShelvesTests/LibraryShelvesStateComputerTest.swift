import CoreModel
import FeatureLibrary
import Testing

@testable import FeatureLibraryShelves

struct LibraryShelvesStateComputerTest {
  let computer = LibraryShelvesStateComputer(
    seriesContinuationResolver: LibrarySeriesContinuationResolver())
  @Test(
    "continue reading keeps all unfinished items ordered by latest activity for selected source")
  func continueReading() {
    let older = shelfIssue(id: "older", issueNumber: "1")
    let newer = shelfIssue(id: "newer", issueNumber: "2")
    let finished = shelfIssue(id: "finished", issueNumber: "4")
    let other = shelfIssue(id: "other", issueNumber: "3", sourceType: .GRIMMORY)
    let state = computer.compute(
      LibraryShelvesInput(
        selectedSource: .KAVITA, items: [older, newer, finished, other],
        progressByItemId: [
          older.id: shelfProgress("Resume on page 2", fraction: 0.2, lastReadAt: 100),
          newer.id: shelfProgress("Resume on page 5", fraction: 0.5, lastReadAt: 200),
          finished.id: shelfProgress("Finished", fraction: 1, lastReadAt: 400, isFinished: true),
          other.id: shelfProgress("Resume on page 8", fraction: 0.8, lastReadAt: 300),
        ]))
    #expect(state.continueReading.map(\.item.id) == [newer.id, older.id])
  }
  @Test("next in series returns one entry per series ordered by latest activity") func nextSeries()
  {
    let a1 = shelfIssue(id: "alpha-1", issueNumber: "1", series: "Alpha", seriesKey: "alpha")
    let a2 = shelfIssue(id: "alpha-2", issueNumber: "2", series: "Alpha", seriesKey: "alpha")
    let b1 = shelfIssue(id: "beta-1", issueNumber: "1", series: "Beta", seriesKey: "beta")
    let b2 = shelfIssue(id: "beta-2", issueNumber: "2", series: "Beta", seriesKey: "beta")
    let state = computer.compute(
      LibraryShelvesInput(
        selectedSource: .KAVITA, items: [b2, a2, b1, a1],
        progressByItemId: [
          a1.id: shelfProgress("Finished", fraction: 1, lastReadAt: 100, isFinished: true),
          b1.id: shelfProgress("Resume on page 10", fraction: 0.4, lastReadAt: 200),
        ]))
    #expect(state.nextInSeries.map(\.item.id) == [b2.id, a2.id])
    #expect(state.nextInSeries.first?.currentItem.id == b1.id)
    #expect(state.pile.map(\.item) == [b1, a2])
    #expect(state.allItems() == [b1, b2, a2, a1])
  }
  @Test("next in series skips an already started successor") func skipsStarted() {
    let one = shelfIssue(id: "1", issueNumber: "1", seriesKey: "gamma")
    let two = shelfIssue(id: "2", issueNumber: "2", seriesKey: "gamma")
    let three = shelfIssue(id: "3", issueNumber: "3", seriesKey: "gamma")
    let state = computer.compute(
      LibraryShelvesInput(
        selectedSource: .KAVITA, items: [three, two, one],
        progressByItemId: [
          one.id: shelfProgress("Finished", fraction: 1, lastReadAt: 100, isFinished: true),
          two.id: shelfProgress("Resume on page 8", fraction: 0.3, lastReadAt: 200),
        ]))
    #expect(state.nextInSeries.map(\.item.id) == [three.id])
  }
  @Test("next in series is not capped to four items") func nextNotCapped() {
    let items = (1...5).flatMap { index in
      [
        shelfIssue(
          id: "series-\(index)-1", issueNumber: "1", series: "Series \(index)",
          seriesKey: "series-\(index)"),
        shelfIssue(
          id: "series-\(index)-2", issueNumber: "2", series: "Series \(index)",
          seriesKey: "series-\(index)"),
      ]
    }
    let state = computer.compute(
      LibraryShelvesInput(
        selectedSource: .KAVITA, items: items,
        progressByItemId: ModelStringMap(
          (1...5).map {
            ("kavita:series-\($0)-1", shelfProgress(fraction: 0.4, lastReadAt: Int64($0)))
          })))
    #expect(state.nextInSeries.count == 5)
  }
  @Test("next in series is empty when series is fully finished") func fullyFinished() {
    let one = shelfIssue(id: "1", issueNumber: "1", seriesKey: "omega")
    let two = shelfIssue(id: "2", issueNumber: "2", seriesKey: "omega")
    let state = computer.compute(
      LibraryShelvesInput(
        selectedSource: .KAVITA, items: [one, two],
        progressByItemId: [
          one.id: shelfProgress("Finished", fraction: 1, lastReadAt: 100, isFinished: true),
          two.id: shelfProgress("Finished", fraction: 1, lastReadAt: 120, isFinished: true),
        ]))
    #expect(state.continueReading.isEmpty && state.nextInSeries.isEmpty)
    // Neither app has a shelf of finished books any more: they live in the list Finished.
    // On iOS completed books belong to Finished, unless needed for a continuation.
    #expect(!state.hasContent && state.pile.isEmpty && state.allItems().isEmpty)
  }
  @Test("compute reuses state when input backing collections are unchanged") func cacheHit() {
    let item = shelfIssue(id: "cached", issueNumber: "1")
    let input = LibraryShelvesInput(
      selectedSource: .KAVITA, items: [item],
      progressByItemId: [item.id: shelfProgress(fraction: 0.4, lastReadAt: 100)])
    let first = computer.compute(input)
    let second = computer.compute(input.copy { _ in })
    #expect(first == second)
    #expect(computer.stateCacheHits == 1)
  }
  @Test("compute invalidates cache when progress backing map changes") func cacheInvalidation() {
    let item = shelfIssue(id: "cache-invalidated", issueNumber: "1")
    let first = computer.compute(
      LibraryShelvesInput(
        selectedSource: .KAVITA, items: [item],
        progressByItemId: [item.id: shelfProgress(fraction: 0.4, lastReadAt: 100)]))
    let second = computer.compute(
      LibraryShelvesInput(
        selectedSource: .KAVITA, items: [item],
        progressByItemId: [item.id: shelfProgress(fraction: 0.6, lastReadAt: 200)]))
    #expect(first != second)
    #expect(computer.stateCacheHits == 0)
    #expect(abs((second.continueReading.first?.progress.fraction ?? -1) - 0.6) < 0.0001)
  }
}
