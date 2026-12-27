import CoreModel
import Foundation
import Synchronization
import Testing
@testable import FeatureLibrary

func stackIssues(_ size: Int = 5) -> [ReadableItem] {
  (1...size).map { number in
    ReadableItem(id: "\(number)", sourceType: .KAVITA, libraryId: "library",
                 title: "Story \(number)", format: .CBZ, coverUrl: "cover-\(number)",
                 comicMetadata: .init(series: "Story", issueNumber: "\(number)"))
  }
}

func stackRoot(_ number: Int) throws -> ReadableItem {
  try buildSeriesContainer(sourceType: .KAVITA, seriesKey: "series-\(number)",
                           issues: Array(stackIssues().prefix(number)))
}

struct LibrarySeriesStacksTest {
  private let issues = stackIssues()
  private let finished = ItemProgressSummary(label: "Finished", fraction: 1, isFinished: true)
  private let reading = ItemProgressSummary(label: "Resume", fraction: 0.4, lastReadAtEpochMillis: 10)

  @Test func untouchedSeriesShowsFirstThree() {
    #expect(librarySeriesStack(issues: issues, progressByItemId: [:]) ==
            LibrarySeriesStack(front: issues[0], behind: Array(issues[1...2])))
  }

  @Test func mostRecentUnfinishedLeadsBehindKeepsFinishedInOrder() {
    let progress: ModelStringMap<ItemProgressSummary> = [
      "1": reading.copy { $0.lastReadAtEpochMillis = 5 }, "2": reading, "3": finished]
    #expect(librarySeriesStack(issues: issues, progressByItemId: progress) ==
            LibrarySeriesStack(front: issues[1], behind: Array(issues[2...3])))
  }

  @Test func afterLastReadWithJustOneBehind() {
    #expect(librarySeriesStack(issues: issues, progressByItemId: ["3": finished]) ==
            LibrarySeriesStack(front: issues[3], behind: [issues[4]]))
  }

  @Test func finishedReturnsToFirstWithoutReadingCard() {
    let read = ModelStringMap(issues.map { ($0.id, finished) })
    #expect(librarySeriesNextIssue(issues: issues, progressByItemId: read) == nil)
    #expect(librarySeriesStack(issues: issues, progressByItemId: read) ==
            LibrarySeriesStack(front: issues[0], behind: Array(issues[1...2])))
  }

  @Test func lastNeverWraps() {
    #expect(librarySeriesStack(issues: issues, progressByItemId: ["5": reading]) ==
            LibrarySeriesStack(front: issues[4], behind: []))
  }

  @Test func oneOrNoneHasNoPile() {
    #expect(librarySeriesStack(issues: [issues[0]], progressByItemId: [:]) == nil)
    #expect(librarySeriesStack(issues: [], progressByItemId: [:]) == nil)
  }

  @Test func generatedCountOnlyInMetadataEvenOnLargestTiles() throws {
    let series = try stackRoot(1)
    let three = try stackRoot(3)
    #expect(series.gridByline(variant: .GridLarge, title: series.title) == nil)
    #expect(three.gridByline(variant: .GridExtraLarge, title: series.title) == nil)
    let labels = gridLabels(coverSize: .Large, progress: nil, lengthLabel: nil, seriesCount: series.seriesCountLabel(), rating: nil)
    #expect(labels.metadata == "1 issue" && labels.countOnCover == nil)
    for size in LibraryCoverSize.allCases {
      let result = gridLabels(coverSize: size, progress: reading, lengthLabel: nil, seriesCount: three.seriesCountLabel(), rating: nil)
      #expect(result.countOnCover == (size == .Tiny ? "3 issues" : nil))
      #expect(result.metadata == (size == .Small || size == .Tiny ? "3 issues" : "3 issues · 40%"))
    }
  }

  @Test func volumeCaptionAndDetailsAgree() throws {
    let volumes = issues.map { item in item.copy { $0.comicMetadata?.issueNumber = "v" + item.id } }
    let series = try buildSeriesContainer(sourceType: .KAVITA, seriesKey: "story", issues: volumes)
    let labels = gridLabels(coverSize: .Tiny, progress: nil, lengthLabel: nil,
                            seriesCount: series.seriesCountLabel(), rating: nil)
    #expect(labels.countOnCover == "5 volumes")
    #expect(series.gridByline(variant: .GridExtraLarge, title: series.title) == nil)
    #expect(try libraryBookPageText(item: series, progress: nil, seriesPosition: nil).seriesLine == "5 volumes")
  }

  @MainActor @Test func firstIssueAloneInheritsSeriesJacket() {
    let jacket = LibraryJacketIdentity()
    #expect(jacket.of(rootID: "series", frontID: nil) == "series")
    #expect(jacket.of(rootID: "series", frontID: "1") == "series")
    #expect(jacket.of(rootID: "series", frontID: "2") == "2")
    #expect(jacket.of(rootID: "series", frontID: "3") == "3")
    #expect(LibraryJacketIdentity().of(rootID: "series", frontID: "2") == "series")
  }

  @Test func spokenNextKeepsAvailabilityAndOmitsLongTitle() {
    let named = issues[1].copy { $0.comicMetadata?.issueTitle = "The Wind" }
    #expect(coverStateDescription(outOfReach: true, front: named) == "Not on this device, next: Issue 2")
    #expect(coverStateDescription(outOfReach: false, front: issues[0]) == "next: Issue 1")
    #expect(coverStateDescription(outOfReach: false, front: nil) == nil)
  }

  @Test func visibleRootsAndOneMoreScreenAfterHeader() throws {
    let roots = try (1...9).map(stackRoot)
    func targets(_ indices: [Int]) -> [ReadableItem] {
      librarySeriesStackTargets(visibleIndices: indices, leadingCount: 3, itemCount: roots.count) { roots[$0] }
    }
    #expect(targets([5, 6]) == Array(roots[2...5]))
    #expect(targets([0, 1, 2]).isEmpty)
    #expect(targets([11, 12]) == [roots[8]])
  }

  @Test func gapBetweenMovingCardsDoesNotScanCatalogue() throws {
    let roots = try (1...500).map(stackRoot)
    var visits = [Int]()
    let result = librarySeriesStackTargets(visibleIndices: [0, 490], leadingCount: 0, itemCount: roots.count) {
      visits.append($0)
      return roots[$0]
    }
    #expect(visits == [0, 490, 491, 492])
    #expect(result == [roots[0], roots[490], roots[491], roots[492]])
  }

  @MainActor @Test func pagingHolesStayInPlaceAndBooksIssuesAndKnownRootsCostNoLookup() async throws {
    let roots = try (1...5).map(stackRoot)
    let items: [ReadableItem?] = [nil, roots[0], roots[1], issues[0], roots[2].copy { $0.format = .EPUB },
                                  nil, roots[3], roots[4]]
    let cache = LibrarySeriesStacks()
    let record = StackRequests()
    for indices in [[2], [0, 1, 2], [4, 5]] {
      let targets = librarySeriesStackTargets(visibleIndices: indices, leadingCount: 0, itemCount: items.count) { items[$0] }
      try await cache.update(targets: targets, generation: 1, resolve: record.resolve, current: { true })
    }
    #expect(record.calls == [[roots[1]], [roots[0]], [roots[3], roots[4]]])
  }

  @MainActor @Test func knownRootsAreAskedAgainAfterProgressMembershipOrGenerationChanges() async throws {
    let root = try stackRoot(3)
    let changed = root.copy { $0.issueCount = 4 }
    var input = LibraryScreenInput(source: .KAVITA, browseContextKey: "A", items: [root])
    let screen = LibraryScreenState(input: input)
    let cache = screen.seriesStacks
    let record = StackRequests()
    func lookup(_ item: ReadableItem, _ generation: Int64 = 1) async throws {
      try await cache.update(targets: [item], generation: generation, resolve: record.resolve, current: { true })
    }
    try await lookup(root)
    try await lookup(root)
    input.actionContext.progressByItemId["1"] = reading
    screen.update(input)
    try await lookup(root)
    try await lookup(changed)
    try await lookup(changed, 2)
    #expect(record.calls == [[root], [root], [changed], [changed]])
  }

  @MainActor @Test func evictsInBatchAfter256KeepingTheWholeWindow() async throws {
    let roots = try (1...257).map(stackRoot)
    let cache = LibrarySeriesStacks()
    let record = StackRequests()
    try await cache.update(targets: Array(roots.prefix(256)), generation: 0, resolve: record.resolve, current: { true })
    #expect(cache.count == 256)
    try await cache.update(targets: Array(roots.suffix(2)), generation: 0, resolve: record.resolve, current: { true })
    #expect(cache.count == 2 && cache.entry(for: roots[0].id).stack == nil)
    #expect(cache.entry(for: roots[255].id).stack != nil && cache.entry(for: roots[256].id).stack != nil)
    #expect(record.calls.last == [roots[256]])
  }

  @MainActor @Test func errorAndLateResponseKeepTheOldJacket() async throws {
    let root = try stackRoot(3)
    let screen = LibraryScreenState(input: .init(source: .KAVITA, browseContextKey: "A", items: [root]))
    let slot = screen.seriesStacks.entry(for: root.id)
    let record = StackRequests()
    try await screen.seriesStacks.update(targets: [root], generation: 1, resolve: record.resolve, current: { true })
    let original = try #require(slot.stack)
    struct Failed: Error {}
    try await screen.seriesStacks.update(targets: [root], generation: 2, resolve: { _ in throw Failed() }, current: { true })
    #expect(slot.stack == original)
    let gate = AsyncStream<Void>.makeStream()
    let entered = AsyncStream<Void>.makeStream()
    let resolver: LibrarySeriesStackResolver = { _ in
      entered.continuation.finish()
      for await _ in gate.stream {}
      return [root.id: .init(front: root, behind: [])]
    }
    screen.reportViewport(position: .init(), visible: [screen.leadingCount], scrolling: false)
    let task = Task { try await screen.resolveSeriesWindow(generation: 2, resolve: resolver) }
    for await _ in entered.stream {}
    #expect(slot.stack == original)
    screen.update(.init(source: .KAVITA, browseContextKey: "B", items: []))
    gate.continuation.finish()
    try await task.value
    #expect(slot.stack == original)
  }

  @MainActor @Test func flingCoalescesReportsIntoOneWindow() async throws {
    let roots = try (1...12).map(stackRoot)
    let screen = LibraryScreenState(input: .init(source: .KAVITA, browseContextKey: "A", items: roots))
    let record = StackRequests()
    screen.seriesStackResolver = record.resolve
    let first = screen.leadingCount
    screen.reportViewport(position: .init(), visible: [first], scrolling: true)
    let task = Task { try await screen.observeSeriesStacks(generation: 0) }
    for index in 1...4 {
      try await Task.sleep(for: .milliseconds(5))
      screen.reportViewport(position: .init(index: first + index), visible: [first + index], scrolling: true)
    }
    #expect(record.calls.isEmpty)
    for _ in 0..<100 where record.calls.isEmpty { try await Task.sleep(for: .milliseconds(10)) }
    task.cancel()
    _ = try? await task.value
    #expect(record.calls == [[roots[4], roots[5]]])
  }
}

private final class StackRequests: Sendable {
  private let log = Mutex<[[ReadableItem]]>([])
  var calls: [[ReadableItem]] { log.withLock { $0 } }
  func resolve(_ roots: [ReadableItem]) async throws -> ModelStringMap<LibrarySeriesStack> {
    log.withLock { $0.append(roots) }
    let stack = LibrarySeriesStack(front: stackIssues()[0], behind: [])
    return ModelStringMap(roots.map { ($0.id, stack) })
  }
}
