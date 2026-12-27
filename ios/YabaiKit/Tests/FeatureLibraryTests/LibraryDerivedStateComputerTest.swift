import CoreModel
import Foundation
import Testing
import YabaiUI

@testable import FeatureLibrary

struct LibraryDerivedStateComputerTest {
  private let computer = LibraryDerivedStateComputer()

  @MainActor @Test func quickReturnsWhileFullComputeIsPaused() async throws {
    let entered = AsyncStream<Void>.makeStream()
    let attemptingQuick = DispatchSemaphore(value: 0)
    let release = DispatchSemaphore(value: 0)
    let computer = LibraryDerivedStateComputer(observeFullStage: { stage in
      guard stage == .indexed else { return }
      entered.continuation.yield(())
      // Other tests may still own the main actor. Arm the deadlock guard only once
      // that actor is actually attempting the synchronous call.
      attemptingQuick.wait()
      if release.wait(timeout: .now() + 5) != .success {
        Issue.record("Full compute had to resume before quick returned")
      }
    })
    let input = LibraryDerivedStateInput(
      selectedSource: .LOCAL, libraries: [], items: [screenItem("first", source: .LOCAL)])
    let other = input.copy { $0.items = [screenItem("second", source: .LOCAL)] }
    let full = Task.detached {
      defer { entered.continuation.finish() }
      return try computer.compute(input)
    }
    var events = entered.stream.makeAsyncIterator()
    try #require(await events.next() != nil)
    attemptingQuick.signal()
    let quick = try computer.computeQuick(other)
    release.signal()
    let result = try await full.value
    #expect(quick == (try LibraryDerivedStateComputer().computeQuick(other)))
    #expect(result == (try LibraryDerivedStateComputer().compute(input)))
    _ = try computer.computeQuick(other)
    #expect(computer.filterFacetsCacheHits == 1)
  }

  @Test func cancelledFullComputeStopsBeforeFacets() async throws {
    let computer = LibraryDerivedStateComputer(observeFullStage: { stage in
      switch stage {
      case .indexed: withUnsafeCurrentTask { $0?.cancel() }
      case .facets: Issue.record("Cancelled compute reached facets")
      }
    })
    let input = LibraryDerivedStateInput(
      selectedSource: .LOCAL, libraries: [], items: [screenItem(source: .LOCAL)])
    let full = Task { try computer.compute(input) }
    do {
      _ = try await full.value
      Issue.record("Cancelled compute returned a full state")
    } catch is CancellationError {}
    _ = try computer.computeQuick(input)
    #expect(computer.filterFacetsCacheHits == 0)
  }

  @MainActor @Test func quickReusesIndexAfterFullComputeIsCancelled() async throws {
    let computer = LibraryDerivedStateComputer(observeFullStage: { stage in
      if stage == .indexed { withUnsafeCurrentTask { $0?.cancel() } }
    })
    let input = LibraryDerivedStateInput(
      selectedSource: .LOCAL, libraries: [], items: [screenItem(source: .LOCAL)])
    let full = Task.detached { try computer.compute(input) }
    await #expect(throws: CancellationError.self) { try await full.value }
    #expect(computer.sourceIndexBuilds == 1)

    let sorted = input.copy { $0.selectedLibrarySortReversed.toggle() }
    let quick = try computer.computeQuick(sorted)
    #expect(computer.sourceIndexBuilds == 1)
    #expect(quick == (try LibraryDerivedStateComputer().computeQuick(sorted)))
  }

  @Test("switching back to same source reuses cached derived state") func test0() throws {
    let libraries = [
      Library(
        id: SourceType.KAVITA.remoteLibraryId("k-comics"), sourceType: SourceType.KAVITA,
        title: "Kavita Comics", contentType: LibraryContentType.COMICS),
      Library(
        id: SourceType.GRIMMORY.remoteLibraryId("s-comics"), sourceType: SourceType.GRIMMORY,
        title: "Grimmory Comics", contentType: LibraryContentType.COMICS),
    ]
    let items = [
      issue(
        id: "k-1", sourceType: SourceType.KAVITA,
        libraryId: SourceType.KAVITA.remoteLibraryId("k-comics"), seriesKey: "akira",
        title: "Akira 1"),
      issue(
        id: "s-1", sourceType: SourceType.GRIMMORY,
        libraryId: SourceType.GRIMMORY.remoteLibraryId("s-comics"), seriesKey: "berserk",
        title: "Berserk 1"),
    ]
    let baseInput = LibraryDerivedStateInput(
      selectedSource: SourceType.KAVITA, libraries: libraries, items: items,
      selectedLibraryFilters: LibraryFilterState(), selectedLibrarySearchQuery: "",
      selectedLibrarySortMode: LibrarySortMode.LAST_READ)

    let first = try computer.compute(baseInput)
    _ = try computer.compute(baseInput.copy { $0.selectedSource = SourceType.GRIMMORY })
    let second = try computer.compute(baseInput)

    libraryAssertEqual(first, second)
    #expect(computer.derivedStateCacheHits > 0)
  }

  @Test("progress-only change reuses cached filter facets") func test1() throws {
    let libraries = [
      Library(
        id: SourceType.KAVITA.remoteLibraryId("k-comics"), sourceType: SourceType.KAVITA,
        title: "Kavita Comics", contentType: LibraryContentType.COMICS)
    ]
    let items = [
      issue(
        id: "k-1", sourceType: SourceType.KAVITA,
        libraryId: SourceType.KAVITA.remoteLibraryId("k-comics"), seriesKey: "akira",
        title: "Akira 1"),
      issue(
        id: "k-2", sourceType: SourceType.KAVITA,
        libraryId: SourceType.KAVITA.remoteLibraryId("k-comics"), seriesKey: "berserk",
        title: "Berserk 1"),
    ]
    let baseInput = LibraryDerivedStateInput(
      selectedSource: SourceType.KAVITA, libraries: libraries, items: items,
      selectedLibrarySortMode: LibrarySortMode.LAST_READ,
      progressByItemId: ModelStringMap([
        ("k-1", ItemProgressSummary(label: "Page 1", fraction: 0.1, isFinished: false))
      ]))

    let facetsBefore = try computer.compute(baseInput).selectedLibraryFilterFacets
    let facetsAfter = try computer.compute(
      baseInput.copy {
        $0.progressByItemId = ModelStringMap([
          ("k-1", ItemProgressSummary(label: "Page 2", fraction: 0.2, isFinished: false))
        ])
      }
    ).selectedLibraryFilterFacets

    // Reading progress advanced but read status is unchanged, so the expensive facets are reused.
    libraryAssertEqual(facetsBefore, facetsAfter)
    #expect(computer.filterFacetsCacheHits > 0)
  }

  @Test("equal rating maps reuse cached derived state") func test2() throws {
    let libraries = [
      Library(
        id: SourceType.KAVITA.remoteLibraryId("k-comics"), sourceType: SourceType.KAVITA,
        title: "Kavita Comics", contentType: LibraryContentType.COMICS)
    ]
    let item = issue(
      id: "k-1", sourceType: SourceType.KAVITA,
      libraryId: SourceType.KAVITA.remoteLibraryId("k-comics"), seriesKey: "akira", title: "Akira 1"
    )
    let baseInput = LibraryDerivedStateInput(
      selectedSource: SourceType.KAVITA, libraries: libraries, items: [item],
      progressByItemId: ModelStringMap([
        (item.id, ItemProgressSummary(label: "Finished", fraction: 1, isFinished: true))
      ]), ratingByItemId: ModelStringMap([(item.id, 9)]),
      selectedSeriesKeys: [.KAVITA: item.libraryId + "::akira"])

    let first = try computer.compute(baseInput)
    let second = try computer.compute(
      baseInput.copy { $0.ratingByItemId = ModelStringMap([(item.id, 9)]) })

    libraryAssertEqual(first, second)
    #expect(computer.derivedStateCacheHits > 0)
  }

  @Test("ordered item scope flattens Kavita issues and preserves scope order") func test3() throws {
    let libraryId = SourceType.KAVITA.remoteLibraryId("k-comics")
    let first = issue(
      id: "1", sourceType: SourceType.KAVITA, libraryId: libraryId, seriesKey: "akira",
      title: "Akira 1")
    let second = issue(
      id: "2", sourceType: SourceType.KAVITA, libraryId: libraryId, seriesKey: "akira",
      title: "Akira 2")

    let derivedState = try computer.compute(
      LibraryDerivedStateInput(
        selectedSource: SourceType.KAVITA, libraries: [], items: [first, second],
        selectedLibrarySortMode: LibrarySortMode.TITLE,
        orderedItemScope: LibraryOrderedItemScope(
          key: "reading-list", itemIds: [second.id, first.id])))

    libraryAssertEqual([second.id, first.id], derivedState.visibleItems.map(\.id))
  }

  @Test("ordered item scope applies reading status filters without changing list order")
  func test4() throws {
    let libraryId = SourceType.KAVITA.remoteLibraryId("k-comics")
    let first = issue(
      id: "1", sourceType: SourceType.KAVITA, libraryId: libraryId, seriesKey: "akira",
      title: "Akira 1")
    let second = issue(
      id: "2", sourceType: SourceType.KAVITA, libraryId: libraryId, seriesKey: "akira",
      title: "Akira 2")
    let finished = issue(
      id: "3", sourceType: SourceType.KAVITA, libraryId: libraryId, seriesKey: "akira",
      title: "Akira 3")

    let derivedState = try computer.compute(
      LibraryDerivedStateInput(
        selectedSource: SourceType.KAVITA, libraries: [], items: [first, second, finished],
        selectedLibraryFilters: LibraryFilterState(
          readingStatuses: ModelOrderedSet([LibraryReadingStatus.NOT_STARTED])),
        progressByItemId: ModelStringMap([
          (finished.id, ItemProgressSummary(label: "Finished", fraction: 1, isFinished: true))
        ]),
        orderedItemScope: LibraryOrderedItemScope(
          key: "reading-list", itemIds: [second.id, finished.id, first.id])))

    libraryAssertEqual([second.id, first.id], derivedState.visibleItems.map(\.id))
  }

  @Test("quick local filter uses known locally available remote ids") func test5() throws {
    let libraryId = SourceType.GRIMMORY.remoteLibraryId("grimmory-books")
    let item = ReadableItem(
      id: SourceType.GRIMMORY.remoteItemId("book-1"), sourceType: SourceType.GRIMMORY,
      libraryId: libraryId, remoteId: "book-1", title: "Remote Book", format: FormatType.EPUB)

    let derivedState = try computer.computeQuick(
      LibraryDerivedStateInput(
        selectedSource: SourceType.GRIMMORY,
        libraries: [
          Library(
            id: libraryId, sourceType: SourceType.GRIMMORY, title: "Grimmory Books",
            contentType: LibraryContentType.BOOKS)
        ], items: [item],
        selectedLibraryFilters: LibraryFilterState(
          fileLocations: ModelOrderedSet([LibraryFileLocation.LOCAL])),
        locallyAvailableRemoteItemIds: ModelStringSet([item.id])))

    libraryAssertEqual([item.id], derivedState.visibleItems.map(\.id))
    libraryAssertEqual(
      [LibraryFileLocation.LOCAL], derivedState.selectedLibraryFilterFacets.fileLocations)
  }

  @Test("reading status filter treats partially read root series as in progress") func test6()
    throws
  {
    let libraryId = SourceType.KAVITA.remoteLibraryId("k-comics")
    let issueOne = issue(
      id: "k-1", sourceType: SourceType.KAVITA, libraryId: libraryId, seriesKey: "akira",
      title: "Akira 1")
    let issueTwo = issue(
      id: "k-2", sourceType: SourceType.KAVITA, libraryId: libraryId, seriesKey: "akira",
      title: "Akira 2")

    let derivedState = try computer.compute(
      LibraryDerivedStateInput(
        selectedSource: SourceType.KAVITA,
        libraries: [
          Library(
            id: libraryId, sourceType: SourceType.KAVITA, title: "Kavita Comics",
            contentType: LibraryContentType.COMICS)
        ], items: [issueOne, issueTwo],
        selectedLibraryFilters: LibraryFilterState(
          readingStatuses: ModelOrderedSet([LibraryReadingStatus.IN_PROGRESS])),
        progressByItemId: ModelStringMap([
          (
            issueOne.id,
            ItemProgressSummary(label: "50%", fraction: 0.5, lastReadAtEpochMillis: 1_000)
          )
        ])))

    libraryAssertEqual(["Akira"], derivedState.visibleItems.map(\.title))
  }

  @Test("a root series is as long as all its issues for the pages filter, sort and counts")
  func test7() throws {
    let libraryId = SourceType.KAVITA.remoteLibraryId("k-comics")
    let single = issue(
      id: "k-1", sourceType: SourceType.KAVITA, libraryId: libraryId, seriesKey: "akira",
      title: "Akira 1"
    )
    .copy { $0.pageCount = 24 }
    let omnibus = issue(
      id: "k-2", sourceType: SourceType.KAVITA, libraryId: libraryId, seriesKey: "akira",
      title: "Akira 2"
    )
    .copy { $0.pageCount = 220 }
    let unknown = issue(
      id: "k-3", sourceType: SourceType.KAVITA, libraryId: libraryId, seriesKey: "blame",
      title: "Blame 1")
    func compute(range: LibraryPageRange) throws -> LibraryDerivedState {
      return try computer.compute(
        LibraryDerivedStateInput(
          selectedSource: SourceType.KAVITA,
          libraries: [
            Library(
              id: libraryId, sourceType: SourceType.KAVITA, title: "Kavita Comics",
              contentType: LibraryContentType.COMICS)
          ], items: [single, omnibus, unknown],
          selectedLibraryFilters: LibraryFilterState(pages: range)))
    }

    // Akira is 24 + 220:  244 pages: neither issue alone is in 240-300, the series is.
    let total = try compute(range: LibraryPageRange(min: 240, max: 300))
    let longer = try compute(range: LibraryPageRange(min: 300, includeUnknown: true))

    libraryAssertEqual(["Akira"], total.visibleItems.map(\.title))
    libraryAssertEqual(["Blame"], longer.visibleItems.map(\.title))
    let akiraId = total.visibleItems.only().id
    libraryAssertEqual(ModelStringMap([(akiraId, 244)]), total.pageCountByItemId)
    let histogram = total.selectedLibraryFilterFacets.pages
    libraryAssertEqual(1, histogram.bars[libraryPageBarIndex(244)])
    libraryAssertEqual(1, histogram.bars.reduce(0, +))
    libraryAssertEqual(1, histogram.unknown)
  }

  @Test("download availability resolves series containers and raw shelf items") func test8() throws
  {
    let libraries = [
      Library(
        id: SourceType.KAVITA.remoteLibraryId("k-comics"), sourceType: SourceType.KAVITA,
        title: "Kavita Comics", contentType: LibraryContentType.COMICS)
    ]
    let issueOne = issue(
      id: "k-1", sourceType: SourceType.KAVITA,
      libraryId: SourceType.KAVITA.remoteLibraryId("k-comics"), seriesKey: "akira", title: "Akira 1"
    )
    let issueTwo = issue(
      id: "k-2", sourceType: SourceType.KAVITA,
      libraryId: SourceType.KAVITA.remoteLibraryId("k-comics"), seriesKey: "akira", title: "Akira 2"
    )

    let derivedState = try computer.compute(
      LibraryDerivedStateInput(
        selectedSource: SourceType.KAVITA, libraries: libraries, items: [issueOne, issueTwo],
        selectedLibrarySortMode: LibrarySortMode.TITLE,
        downloadedRemoteItemIds: ModelStringSet([issueOne.id])))

    libraryAssertEqual(
      ModelStringSet(["kavita:series:\(issueOne.libraryId)::akira", issueTwo.id]),
      derivedState.remoteDownloadActionAvailability.downloadableItemIds)
    libraryAssertEqual(
      ModelStringSet(["kavita:series:\(issueOne.libraryId)::akira", issueOne.id]),
      derivedState.remoteDownloadActionAvailability.deletableDownloadedItemIds)
  }

  @Test("root browse does not synthesize aggregate series progress") func test9() throws {
    let libraries = [
      Library(
        id: SourceType.KAVITA.remoteLibraryId("k-comics"), sourceType: SourceType.KAVITA,
        title: "Kavita Comics", contentType: LibraryContentType.COMICS)
    ]
    let issueOne = issue(
      id: "k-1", sourceType: SourceType.KAVITA,
      libraryId: SourceType.KAVITA.remoteLibraryId("k-comics"), seriesKey: "akira", title: "Akira 1"
    )
    let issueTwo = issue(
      id: "k-2", sourceType: SourceType.KAVITA,
      libraryId: SourceType.KAVITA.remoteLibraryId("k-comics"), seriesKey: "akira", title: "Akira 2"
    )
    let progressByItemId = ModelStringMap([
      (
        issueOne.id,
        ItemProgressSummary(label: "Continue", fraction: 0.4, lastReadAtEpochMillis: 42)
      )
    ])

    let derivedState = try computer.compute(
      LibraryDerivedStateInput(
        selectedSource: SourceType.KAVITA, libraries: libraries, items: [issueOne, issueTwo],
        selectedLibrarySortMode: LibrarySortMode.TITLE, progressByItemId: progressByItemId))

    libraryAssertEqual(progressByItemId, derivedState.displayProgressByItemId)
    libraryAssertEqual(1, derivedState.visibleItems.count)
    libraryAssertNil(derivedState.displayProgressByItemId[derivedState.visibleItems.only().id])
  }

  @Test("root series containers expose read progress when every issue is finished") func test10()
    throws
  {
    let libraryId = SourceType.KAVITA.remoteLibraryId("k-comics")
    let libraries = [
      Library(
        id: libraryId, sourceType: SourceType.KAVITA, title: "Kavita Comics",
        contentType: LibraryContentType.COMICS)
    ]
    let issueOne = issue(
      id: "k-1", sourceType: SourceType.KAVITA, libraryId: libraryId, seriesKey: "akira",
      title: "Akira 1")
    let issueTwo = issue(
      id: "k-2", sourceType: SourceType.KAVITA, libraryId: libraryId, seriesKey: "akira",
      title: "Akira 2")

    let derivedState = try computer.compute(
      LibraryDerivedStateInput(
        selectedSource: SourceType.KAVITA, libraries: libraries, items: [issueOne, issueTwo],
        selectedLibrarySortMode: LibrarySortMode.TITLE,
        progressByItemId: ModelStringMap([
          (
            issueOne.id,
            ItemProgressSummary(
              label: "Finished", fraction: 1, lastReadAtEpochMillis: 10, isFinished: true)
          ),
          (
            issueTwo.id,
            ItemProgressSummary(
              label: "Finished", fraction: 1, lastReadAtEpochMillis: 20, isFinished: true)
          ),
        ])))

    let seriesProgress = derivedState.displayProgressByItemId["kavita:series:\(libraryId)::akira"]
    #expect(seriesProgress?.isComplete == true)
    libraryAssertEqual(20, seriesProgress?.lastReadAtEpochMillis)
  }

  @Test("root last read sort still follows issue activity for series containers") func test12()
    throws
  {
    let libraryId = SourceType.KAVITA.remoteLibraryId("k-comics")
    let libraries = [
      Library(
        id: libraryId, sourceType: SourceType.KAVITA, title: "Kavita Comics",
        contentType: LibraryContentType.COMICS)
    ]
    let akiraIssue = issue(
      id: "k-1", sourceType: SourceType.KAVITA, libraryId: libraryId, seriesKey: "akira",
      title: "Akira 1")
    let blameIssue = issue(
      id: "k-2", sourceType: SourceType.KAVITA, libraryId: libraryId, seriesKey: "blame",
      title: "Blame 1")

    let derivedState = try computer.compute(
      LibraryDerivedStateInput(
        selectedSource: SourceType.KAVITA, libraries: libraries, items: [akiraIssue, blameIssue],
        selectedLibrarySortMode: LibrarySortMode.LAST_READ,
        progressByItemId: ModelStringMap([
          (
            akiraIssue.id,
            ItemProgressSummary(label: "Continue", fraction: 0.1, lastReadAtEpochMillis: 10)
          ),
          (
            blameIssue.id,
            ItemProgressSummary(label: "Continue", fraction: 0.2, lastReadAtEpochMillis: 20)
          ),
        ])))

    libraryAssertEqual(
      ["kavita:series:\(libraryId)::blame", "kavita:series:\(libraryId)::akira"],
      derivedState.visibleItems.map(\.id))
  }

  @Test("paged grid leaves visibleItems as the unsorted source set and skips the last-read sort")
  func test13() throws {
    let libraryId = SourceType.KAVITA.remoteLibraryId("k-comics")
    let libraries = [
      Library(
        id: libraryId, sourceType: SourceType.KAVITA, title: "Kavita Comics",
        contentType: LibraryContentType.COMICS)
    ]
    let akiraIssue = issue(
      id: "k-1", sourceType: SourceType.KAVITA, libraryId: libraryId, seriesKey: "akira",
      title: "Akira 1")
    let blameIssue = issue(
      id: "k-2", sourceType: SourceType.KAVITA, libraryId: libraryId, seriesKey: "blame",
      title: "Blame 1")
    let input = LibraryDerivedStateInput(
      selectedSource: SourceType.KAVITA, libraries: libraries, items: [akiraIssue, blameIssue],
      selectedLibrarySortMode: LibrarySortMode.LAST_READ,
      progressByItemId: ModelStringMap([
        (
          akiraIssue.id,
          ItemProgressSummary(label: "Continue", fraction: 0.1, lastReadAtEpochMillis: 10)
        ),
        (
          blameIssue.id,
          ItemProgressSummary(label: "Continue", fraction: 0.2, lastReadAtEpochMillis: 20)
        ),
      ]))

    let paged = try computer.compute(input.copy { $0.pagedGridActive = true })
    let inMemory = try computer.compute(input.copy { $0.pagedGridActive = false })

    // Same membership as the in-memory (sorted) view: the paged view drops nothing.
    libraryAssertEqual(
      inMemory.visibleItems.map(\.id).asModelSet(),
      paged.visibleItems.map(\.id).asModelSet())
    // The paged view leaves visibleItems as the raw source set (Room paging sorts the grid).
    libraryAssertEqual(paged.sourceItems, paged.visibleItems)
    // The in-memory view is last-read desc (blame @20 before akira @10); the paged view skips that
    // sort, so their orders differ — proving the per-progress-update re-sort no longer runs.
    libraryAssertEqual(
      ["kavita:series:\(libraryId)::blame", "kavita:series:\(libraryId)::akira"],
      inMemory.visibleItems.map(\.id))
    #expect(inMemory.visibleItems.map(\.id) != paged.visibleItems.map(\.id))
  }

  @Test("root date added sort puts newest series containers first") func test14() throws {
    let libraryId = SourceType.KAVITA.remoteLibraryId("k-comics")
    let libraries = [
      Library(
        id: libraryId, sourceType: SourceType.KAVITA, title: "Kavita Comics",
        contentType: LibraryContentType.COMICS)
    ]
    let olderIssue = issue(
      id: "k-1", sourceType: SourceType.KAVITA, libraryId: libraryId, seriesKey: "akira",
      title: "Akira 1"
    ).copy { $0.addedAtEpochMillis = 100 }
    let newerIssue = issue(
      id: "k-2", sourceType: SourceType.KAVITA, libraryId: libraryId, seriesKey: "blame",
      title: "Blame 1"
    ).copy { $0.addedAtEpochMillis = 300 }

    let derivedState = try computer.compute(
      LibraryDerivedStateInput(
        selectedSource: SourceType.KAVITA, libraries: libraries, items: [olderIssue, newerIssue],
        selectedLibrarySortMode: LibrarySortMode.DATE_ADDED))

    libraryAssertEqual(
      ["kavita:series:\(libraryId)::blame", "kavita:series:\(libraryId)::akira"],
      derivedState.visibleItems.map(\.id))
  }

  @Test("read rated items expose rating badge state") func test15() throws {
    let item = issue(
      id: "k-1", sourceType: SourceType.KAVITA,
      libraryId: SourceType.KAVITA.remoteLibraryId("k-comics"), seriesKey: "akira", title: "Akira 1"
    )

    let derivedState = try computer.compute(
      LibraryDerivedStateInput(
        selectedSource: SourceType.KAVITA, libraries: [], items: [item],
        progressByItemId: ModelStringMap([
          (item.id, ItemProgressSummary(label: "Finished", fraction: 1, isFinished: true))
        ]), ratingByItemId: ModelStringMap([(item.id, 9)]),
        selectedSeriesKeys: [.KAVITA: item.libraryId + "::akira"]))

    libraryAssertEqual("4.5", derivedState.displayRatingByItemId[item.id]?.label)
  }

  @Test("root series containers expose average rating from rated issues") func test16() throws {
    let libraryId = SourceType.KAVITA.remoteLibraryId("k-comics")
    let libraries = [
      Library(
        id: libraryId, sourceType: SourceType.KAVITA, title: "Kavita Comics",
        contentType: LibraryContentType.COMICS)
    ]
    let issueOne = issue(
      id: "k-1", sourceType: SourceType.KAVITA, libraryId: libraryId, seriesKey: "akira",
      title: "Akira 1")
    let issueTwo = issue(
      id: "k-2", sourceType: SourceType.KAVITA, libraryId: libraryId, seriesKey: "akira",
      title: "Akira 2")

    let derivedState = try computer.compute(
      LibraryDerivedStateInput(
        selectedSource: SourceType.KAVITA, libraries: libraries, items: [issueOne, issueTwo],
        ratingByItemId: ModelStringMap([(issueOne.id, 8), (issueTwo.id, 10)])))

    libraryAssertEqual(
      "Avg 4.5",
      derivedState.displayRatingByItemId["kavita:series:\(libraryId)::akira"]?.label)
  }
}

private func issue(
  id: String,
  sourceType: SourceType,
  libraryId: String,
  seriesKey: String,
  title: String
) -> ReadableItem {
  return ReadableItem(
    id: "\(sourceType.rawValue.lowercased()):item:\(id)", sourceType: sourceType,
    libraryId: libraryId, remoteId: id, remoteFileType: seriesKey, title: title,
    format: FormatType.CBZ,
    comicMetadata: ComicMetadata(series: seriesKey.capitalized, issueTitle: title))
}

extension LibraryDerivedStateComputerTest {
  @Test func seriesCountsOnceInMenuGridAndFilters() throws {
    let id = SourceType.KAVITA.remoteLibraryId("k-comics")
    let items = ["read", "read", "begun", "begun", "opened", "new"].enumerated().map { index, key in
      issue(id: String(index + 1), sourceType: .KAVITA, libraryId: id, seriesKey: key, title: "\(key) \(index + 1)")
    }
    let read = ItemProgressSummary(label: "", fraction: 1, isFinished: true)
    let progress: ModelStringMap<ItemProgressSummary> = [
      items[0].id: read, items[1].id: read, items[2].id: read, items[4].id: .init(label: "", fraction: 0.004)
    ]
    func compute(_ filters: LibraryFilterState) throws -> LibraryDerivedState {
      try computer.compute(.init(selectedSource: .KAVITA,
        libraries: [.init(id: id, sourceType: .KAVITA, title: "Kavita Comics", contentType: .COMICS)],
        items: items, selectedLibraryFilters: filters, progressByItemId: progress))
    }
    let views = try compute(.init()).selectedLibraryFilterFacets.counts.views
    #expect(views[.All] == 4 && views[.InProgress] == 1 && views[.NotStarted] == 2)
    for view in [LibraryView.InProgress, .NotStarted, .Library(id)] {
      let shown = try compute(LibraryFilterState().withView(view, source: .KAVITA))
      #expect(views[view] == shown.visibleItems.count)
      #expect(Set(shown.readingStatusByItemId.values) == Set(LibraryReadingStatus.allCases))
    }
  }
}
