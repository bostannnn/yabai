import Foundation
import Testing

@testable import CoreModel

struct ReviewFindingsTest {
  private func book(_ id: String = "b", title: String = "Book") -> ReadableItem {
    ReadableItem(id: id, sourceType: .LOCAL, libraryId: "local", title: title, format: .EPUB)
  }

  // review finding 1
  @Test func finding1DecomposedYoKeepsHighlightOffsets() {
    let item = book().copy { $0.description = "Е\u{308}жик в тумане" }
    #expect(librarySearchSnippet(item, "тумане")?.matches == [8..<14])
    #expect(librarySearchSnippet(item, "ежик") == nil)
    #expect(
      librarySearchSnippet(book().copy { $0.description = "Ёжик в тумане" }, "ежик")?.matches == [
        0..<4
      ])
  }

  // review finding 2: both consumers of the shared NFKC helper.
  @Test func finding2HalfwidthVoicingMarksCompose() {
    let item = book(title: "ｶﾞﾝﾀﾞﾑ").copy { $0.bookMetadata = BookMetadata(tags: ["ｶﾞﾝﾀﾞﾑ"]) }
    #expect(applyLibrarySearch(items: [item], query: "ガンダム") == [item])
    let context = ListRuleContext(
      nowEpochMillis: 0, readingStatus: { _ in .NOT_STARTED },
      lastReadAtEpochMillis: { _ in nil }, isDownloaded: { _ in false })
    #expect(ListRule(field: .Tag, operator: .AnyOf, values: ["ガンダム"]).matches(item, context))
  }

  // review finding 3: run separately against the old implementation, which terminates the process.
  @Test func finding3EmptyKavitaContainerThrows() {
    #expect(throws: (any Error).self) { try buildKavitaSeriesContainer(seriesKey: "s", issues: []) }
  }
  @Test func finding3EmptyStumpContainerThrows() {
    #expect(throws: (any Error).self) { try buildStumpSeriesContainer(seriesKey: "s", issues: []) }
  }
  @Test func finding3NegativeSuggestionLimitThrows() throws {
    #expect(throws: (any Error).self) {
      try librarySearchTagSuggestions([], "ja", LibraryTagSorting(), limit: -1)
    }
    // Kotlin returns before take(limit) for a one-character query.
    #expect(try librarySearchTagSuggestions([], "j", LibraryTagSorting(), limit: -1).isEmpty)
  }

  // review finding 4
  @Test func finding4FacetMapsUseEnumOrdinal() {
    let items = [FormatType.EPUB, .CBR, .PDF, .CBZ].enumerated().map { index, format in
      book(String(index)).copy {
        $0.format = format
        $0.isLocalImport = index == 0
      }
    }
    let counts = buildContextualLibraryFilterFacets(items: items, filters: LibraryFilterState())
      .counts
    #expect(Array(counts.formats.keys) == [.CBZ, .CBR, .PDF, .EPUB])
    #expect(Array(counts.fileLocations.keys) == [.SERVER, .LOCAL])
    #expect(Array(counts.readingStatuses.keys) == [.NOT_STARTED, .IN_PROGRESS, .FINISHED])
    let direct = tallyEnumFacet([], domain: [FormatType.EPUB, .CBR, .EPUB, .CBZ]) { $0.format }
    #expect(Array(direct.keys) == [.CBZ, .CBR, .EPUB])
    #expect(Array(direct.values) == [0, 0, 0])
  }
  @Test func finding4SelectionsAndReaderFormatsKeepInsertionOrder() {
    #expect(Array(BookReaderFormats) == [.EPUB, .PDF])
    #expect(Array(ComicReaderFormats) == [.CBZ, .CBR])
    #expect(Array(AppReadableFormats) == [.EPUB, .PDF, .CBZ, .CBR])
    let filters = LibraryFilterState(
      formats: [.EPUB, .CBZ, .PDF, .CBR, .EPUB],
      fileLocations: [.LOCAL, .SERVER], readingStatuses: [.FINISHED, .NOT_STARTED, .IN_PROGRESS])
    #expect(Array(filters.formats) == [.EPUB, .CBZ, .PDF, .CBR])
    #expect(Array(filters.fileLocations) == [.LOCAL, .SERVER])
    #expect(Array(filters.readingStatuses) == [.FINISHED, .NOT_STARTED, .IN_PROGRESS])
    #expect(Array(filters.visibleInPanels([.Format]).formats) == [.EPUB, .CBZ, .PDF, .CBR])
  }
  @Test func finding4JournalMapsKeepInsertionOrder() {
    let stats = JournalStats(
      sourceCounts: [.LOCAL: 1, .STUMP: 2, .KAVITA: 3, .GRIMMORY: 4],
      formatCounts: [.PDF: 1, .CBZ: 2, .EPUB: 3, .CBR: 4],
      ratingCountsByMediaType: [.COMIC: [10: 1, 2: 2, 7: 3], .BOOK: [4: 1, 1: 2]])
    #expect(Array(stats.sourceCounts.keys) == [.LOCAL, .STUMP, .KAVITA, .GRIMMORY])
    #expect(Array(stats.formatCounts.keys) == [.PDF, .CBZ, .EPUB, .CBR])
    #expect(Array(stats.ratingCountsByMediaType.keys) == [.COMIC, .BOOK])
    #expect(stats.ratingCountsByMediaType[.COMIC].map { Array($0.keys) } == [10, 2, 7])
  }

  // review finding 5
  @Test func finding5SelectedDownloadIdComesFirst() {
    for source in [SourceType.KAVITA, .STUMP] {
      let issue = ReadableItem(
        id: "issue1", sourceType: source, libraryId: "l", remoteFileType: "s",
        title: "Issue", format: .CBZ)
      let second = issue.copy { $0.id = "issue2" }
      let containerId =
        source == .KAVITA ? kavitaSeriesContainerId("l::s") : stumpSeriesContainerId("l::s")
      let container = issue.copy {
        $0.id = containerId
        $0.remoteId = "l::s"
      }
      #expect(
        Array(trackedRemoteDownloadItemIds(selectedItem: container, items: [issue, second, issue]))
          == [containerId, "issue1", "issue2"])
      #expect(
        Array(trackedRemoteDownloadItemIds(selectedItem: second, items: [issue, second])) == [
          "issue2", containerId,
        ])
    }
  }

  // review finding 6
  @Test func finding6RegexMustConsumeWholeInput() {
    #expect(comicVolumeNumber("v1\u{85}") == nil)
    #expect(toServerEpochMillisOrNull("2026-11-05T10:42:00Z\u{85}") == nil)
    #expect(libraryEraSlot("1930s\u{85}") == nil)
    #expect(!isGeneratedComicVolumeTitle("Chapter v1\u{85}"))
    #expect(comicVolumeNumber("v1") == "1")
    #expect(libraryEraSlot("5th century BCE")?.label == "Ancient")
  }

  // review finding 7
  @Test func finding7MonthRetainsNormalizedMidnightGapHour() throws {
    let zone = try #require(TimeZone(identifier: "America/Asuncion"))
    let now = try #require(toServerEpochMillisOrNull("2017-10-15T12:00:00Z"))
    let bounds = periodBounds(period: .MONTH, nowEpochMillis: now, timeZone: zone)
    #expect(bounds.0 == 1_506_830_400_000)
    #expect(bounds.1 == 1_509_508_800_000)
  }

  // review finding 8
  @Test func finding8ListRuleTextUsesUTF16Identity() throws {
    let source = "\u{212A}AVITA"
    #expect(textKey(ListRuleField.Source.valueLabel(source)) == textKey(source))
    #expect(try decodeListRules("rules=\u{301}2\nmatch=any") == ListRules(matchAll: false))
    #expect(try decodeListRules("rules=2\nmatch=\u{301}any") == ListRules(matchAll: true))
    #expect(
      try decodeListRules("rules=2\ngroup=\u{301}all\nend")?.groups == [
        ListRuleGroup(matchAll: false)
      ])
  }

  // review finding 9: retained buffers prove that a second access did not rebuild the index.
  @Test func finding9EntryIndexReusesStorage() {
    let entries = (0..<16).map {
      book(String($0)).toJournalEntry(
        rating: nil, reviewText: "",
        reviewedAtEpochMillis: nil, updatedAtEpochMillis: 0)
    }
    let snapshot = JournalSnapshot(entries: entries)
    let first = snapshot.entryByItemId.keys
    let second = snapshot.entryByItemId.keys
    first.withUnsafeBufferPointer { a in
      second.withUnsafeBufferPointer { b in #expect(a.baseAddress == b.baseAddress) }
    }
    let copy = snapshot.copy { $0.entries.append(entries[0].copy { $0.reviewText = "changed" }) }
    #expect(copy.entryByItemId["0"]?.reviewText == "changed")
    #expect(snapshot.entryByItemId["0"]?.reviewText == "")
    #expect(snapshot == JournalSnapshot(entries: entries))
    #expect(Set([snapshot, JournalSnapshot(entries: entries)]).count == 1)
  }

  // review finding 10
  @Test func finding10DateLabelsUseProlepticGregorianAndExtendedYears() throws {
    let now = try #require(toServerEpochMillisOrNull("2026-11-06T00:00:00Z"))
    for (date, label) in [
      ("1500-03-01T00:00:00Z", "1 Mar 1500"),
      ("+10000-01-01T00:00:00Z", "1 Jan +10000"),
    ] {
      #expect(shortDayLabel(try #require(toServerEpochMillisOrNull(date)), now, .gmt) == label)
    }
  }
  @Test func finding10RoundToLongKeepsLargeOddIntegers() throws {
    let millis: Int64 = 4_503_599_627_370_497  // 2^52 + 1; adding 0.5 rounds to the next integer.
    let session = JournalReadingSession(
      id: "s", itemId: "b", sourceType: .LOCAL, libraryId: "l",
      itemTitle: "Book", coverUrl: nil, itemKind: .BOOK, format: .EPUB, mediaType: .BOOK,
      startedAtEpochMillis: 0, endedAtEpochMillis: millis, durationMillis: millis,
      fromPercent: 0, toPercent: 1, fromPage: nil, toPage: nil, pageCount: nil)
    #expect(
      try JournalSnapshot(sessions: [session]).readingTimeLeftMillis("b", fraction: 0) == millis)
  }
}
