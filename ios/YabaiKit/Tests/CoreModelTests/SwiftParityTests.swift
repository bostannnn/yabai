import Foundation
import Synchronization
import Testing

@testable import CoreModel

struct SwiftParityTests {
  private func book(_ id: String = "b", title: String = "Book", tags: [String] = []) -> ReadableItem
  {
    ReadableItem(
      id: id, sourceType: .LOCAL, libraryId: "local", title: title, format: .EPUB,
      bookMetadata: BookMetadata(tags: tags))
  }

  @Test func metadataUsesRootCaseWithoutCanonicalNormalization() {
    let metadata = BookMetadata(
      author: "  İ  ", authors: ["i\u{0307}", "I", "é", "e\u{0301}", "É", "\u{00A0}"])
    let values = metadata.normalizedAuthors()
    #expect(values.map(textKey) == ["İ", "I", "é", "e\u{0301}"].map(textKey))
    #expect(libraryTagKey(" \u{00A0}Iİı\u{00A0} ") == "ii\u{0307}ı")
    #expect(trimmed("\u{0085}a\u{0085}").utf16.count == 3)
  }

  @Test func dataClassEqualityKeepsRawStringsNaNsAndSignedZeros() {
    let composed = book("é")
    let decomposed = book("e\u{0301}")
    #expect(composed != decomposed)
    #expect(Set([composed, decomposed]).count == 2)
    let nan = ReadingProgress(itemId: "x", locatorType: .PERCENT, percent: .nan)
    #expect(nan == nan)
    #expect(Set([nan, nan]).count == 1)
    #expect(nan.copy { $0.percent = 0.0 } != nan.copy { $0.percent = -0.0 })
  }

  @Test func modelCollectionsKeepCanonicalEquivalentKeysSeparate() {
    let set: ModelStringSet = ["é", "e\u{0301}", "é"]
    #expect(set.count == 2)
    let map: ModelStringMap<Int> = ["é": 1, "e\u{0301}": 2]
    #expect(map.count == 2)
    #expect(map["é"] == 1)
    #expect(map["e\u{0301}"] == 2)
    #expect(map == ModelStringMap([("e\u{0301}", 2), ("é", 1)]))
    #expect(Set([map, ModelStringMap([("e\u{0301}", 2), ("é", 1)])]).count == 1)
    let items = [book("1", tags: ["é"]), book("2", tags: ["e\u{0301}"])]
    let facets = buildContextualLibraryFilterFacets(items: items, filters: LibraryFilterState())
    #expect(facets.tags.count == 2)
    #expect(facets.counts.tags.count == 2)
    #expect(facets.counts.tags["é"] == 1)
    #expect(facets.counts.tags["e\u{0301}"] == 1)
    #expect(
      applyLibraryFilters(items: items, filters: LibraryFilterState(tags: ["é"])).map(\.id) == ["1"]
    )
  }

  @Test func searchNormalizationRankingAndStableTies() {
    let exact = book("exact", title: "ＦＯＯ Ёж")
    let prefix = book("prefix", title: "Foo ежик")
    let contains = book("contains", title: "Xfoo еж")
    let author = book("author").copy { $0.bookMetadata = BookMetadata(author: "foo еж") }
    let metadata = book("metadata").copy { $0.description = "foo еж" }
    let input = [metadata, contains, author, prefix, exact]
    #expect(
      applyLibrarySearch(items: input, query: " foo  еж ").map(\.id) == [
        "exact", "prefix", "contains", "author", "metadata",
      ])
    #expect(applyLibrarySearch(items: input, query: "foo еж", preserveInputOrder: true) == input)
    #expect(applyLibrarySearch(items: input, query: " \t\n") == input)
    let a = book("a", title: "Same")
    let b = book("b", title: "same")
    #expect(applyLibrarySearch(items: [b, a], query: "same", tieBreaker: { _, _ in 0 }) == [b, a])
    #expect(
      applyLibrarySearch(
        items: [b, a], query: "same", tieBreaker: { textLess($0.id, $1.id) ? -1 : 1 }) == [a, b])
    #expect(applyLibrarySearch(items: [book(title: "é")], query: "e\u{0301}").count == 1)
  }

  @Test func sortsUseJavaCaseComparisonAndUTF16AuthorOrder() {
    let items = [
      book("i1", title: "İ"), book("i2", title: "i"), book("i3", title: "ı"),
      book("i4", title: "I"),
    ]
    #expect(applyLibrarySort(items: items, sortMode: .TITLE) == items)
    #expect(caseInsensitiveCompare("ß", "ss") != 0)
    #expect(caseInsensitiveCompare("Σ", "ς") == 0)
    #expect(caseInsensitiveCompare("é", "e\u{0301}") != 0)
    #expect("Ludwig van Beethoven".authorFacetKey() == "van Beethoven")
    #expect(" Gabriel García Márquez ".authorFacetKey() == "Márquez")
    let author = book().copy { $0.bookMetadata = BookMetadata(author: "Ludwig van Beethoven") }
    #expect(author.librarySortIndexKey(.AUTHOR) == "van beethoven")
    #expect(author.librarySortIndexKey(.PAGES) == nil)
  }

  @Test func alphabetUsesFirstUTF16UnitAndSimpleUppercase() {
    let sections = assembleLibraryAlphabetSections([
      LibraryAlphabetBucket(firstChar: nil, count: 2),
      LibraryAlphabetBucket(firstChar: "😀", count: 1),
      LibraryAlphabetBucket(firstChar: "𐐨", count: 1),
      LibraryAlphabetBucket(firstChar: "é", count: 1),
      LibraryAlphabetBucket(firstChar: "e\u{0301}", count: 1),
      LibraryAlphabetBucket(firstChar: "ß", count: 1),
      LibraryAlphabetBucket(firstChar: "ᾀ", count: 1),
    ])
    #expect(sections.first == LibraryAlphabetSection(letter: "#", itemOffset: 2))
    #expect(sections.contains(LibraryAlphabetSection(letter: "É", itemOffset: 4)))
    #expect(sections.contains(LibraryAlphabetSection(letter: "E", itemOffset: 5)))
    #expect(sections.contains(LibraryAlphabetSection(letter: "ß", itemOffset: 6)))
    #expect(sections.contains(LibraryAlphabetSection(letter: "ᾈ", itemOffset: 7)))
  }

  @Test func snippetsUseUTF16AndMergeOverlappingTokens() throws {
    let item = book().copy { $0.description = "😀 Warsaw wars." }
    let snippet = try #require(librarySearchSnippet(item, "war warsaw"))
    #expect(snippet.matches == [3..<9, 10..<13])
    let decomposed = book().copy { $0.description = "e\u{0301} Berlin." }
    #expect(librarySearchSnippet(decomposed, "berlin")?.matches == [3..<9])
    let expansion = book().copy { $0.description = "İ x" }
    // Kotlin indexes the lowercased string too; İ expands, so x's mark is one unit past x.
    #expect(librarySearchSnippet(expansion, "x")?.matches == [3..<4])
    let long = book().copy {
      $0.description =
        String(repeating: "word ", count: 60) + "needle " + String(repeating: "word ", count: 60)
    }
    let window = try #require(librarySearchSnippet(long, "needle"))
    #expect(window.text.hasPrefix("…"))
    #expect(window.text.hasSuffix("…"))
    #expect(window.text.utf16.count <= 222)
    #expect(!window.matches.isEmpty)
  }

  @Test func comicRegexKeepsJavaASCIIWhitespaceAndCaseRules() {
    #expect(comicVolumeNumber("Vol.\t12") == "12")
    #expect(comicVolumeNumber("v\u{00A0}12") == nil)
    #expect(!isGeneratedComicVolumeTitle("İssue v1"))
    #expect(comicVolumeNumber("v１２") == nil)
    #expect(comicVolumeNumber("\u{00A0}v1\u{00A0}") == "1")
  }

  @Test func timestampsKeepMillisecondsOffsetsAndStrictDates() {
    #expect(toServerEpochMillisOrNull("1969-12-31T23:59:59.999999999Z") == -1)
    #expect(toServerEpochMillisOrNull("1970-01-01T00:00:00.000999999Z") == 0)
    #expect(toServerEpochMillisOrNull("1970-01-01T05:30:45+05:30:45") == 0)
    #expect(toServerEpochMillisOrNull("1970-01-01T00:00") == 0)
    #expect(toServerEpochMillisOrNull("1969-12-31T24:00:00Z") == 0)
    #expect(
      toServerEpochMillisOrNull("2016-12-31T23:59:60Z")
        == toServerEpochMillisOrNull("2016-12-31T23:59:59Z"))
    for invalid in [
      "2025-02-29T00:00:00Z", "2026-04-31T00:00:00Z", "2026-01-01T00:00:00+18:01",
      "2026-01-01T24:00", "2026-01-01T00:00:00.1234567890Z",
    ] {
      #expect(toServerEpochMillisOrNull(invalid) == nil)
    }
    #expect(toServerEpochMillisOrNull("2024-02-29T00:00:00Z") != nil)
    #expect(toServerEpochMillisOrNull("0000-01-01T00:00:00Z") == -62_167_219_200_000)
    #expect(toServerEpochMillisOrNull("1582-10-15T00:00:00Z") == -12_219_292_800_000)
    #expect(toServerEpochMillisOrNull("1500-02-29T00:00:00Z") == nil)
    #expect(toServerEpochMillisOrNull("+0001-01-01T00:00:00Z") == nil)
    #expect(toServerEpochMillisOrNull("10000-01-01T00:00:00Z") == nil)
    #expect(toServerEpochMillisOrNull("+10000-01-01T00:00:00Z") == 253_402_300_800_000)
    #expect(toServerEpochMillisOrNull("-292275055-05-16T16:47:04.192Z") == Int64.min)
    #expect(toServerEpochMillisOrNull("+292278994-08-17T07:12:55.807Z") == Int64.max)
    #expect(toServerEpochMillisOrNull("-292275055-05-16T16:47:04.191Z") == nil)
    #expect(toServerEpochMillisOrNull("+292278994-08-17T07:12:55.808Z") == nil)
  }

  @Test func dateLabelsRespectYearBoundariesAndZones() throws {
    let instant = try #require(toServerEpochMillisOrNull("2025-12-31T23:30:00Z"))
    let now = try #require(toServerEpochMillisOrNull("2026-01-01T12:00:00Z"))
    #expect(shortDayLabel(instant, now, .gmt) == "31 Dec 2025")
    #expect(
      shortDayLabel(instant, now, try #require(TimeZone(identifier: "Europe/Moscow"))) == "1 Jan")
    #expect(publishedYearOf(" 1000anything") == 1000)
    #expect(publishedYearOf("9999") == 9999)
    #expect(publishedYearOf("२०२१-01-01") == 2021)
    #expect(kotlinIntOrNull("-२१४७४८३६४८") == -2_147_483_648)
    #expect(kotlinIntOrNull("2147483648") == nil)
    #expect(!isPlausiblePublishedYear(999))
    #expect(!isPlausiblePublishedYear(10000))
  }

  @Test func hashUsesOriginalUTF8WithoutNormalization() {
    #expect("é".sha256Hex() != "e\u{0301}".sha256Hex())
    #expect("é".sha256Hex() == "4a99557e4033c3539de2eb65472017cad5f9557f7a0625a09f1c3f6e2ba69c4c")
    #expect(Array("é".utf8).sha256().toLowerHex() == "é".sha256Hex())
  }

  @Test func ruleEncodingMatchesJavaFormEncodingAndFailures() throws {
    let rule = ListRule(field: .Tag, operator: .AnyOf, values: ["a b+*~é,|=\n"])
    let text = ListRules(rules: [rule]).encode()
    #expect(text == "rules=2\nmatch=all\nrule=Tag|AnyOf|a+b%2B*%7E%C3%A9%2C%7C%3D%0A|||")
    #expect(try decodeListRules(text)?.rules == [rule])
    #expect(throws: ListRulesDecodingError.self) {
      try decodeListRules("rules=2\nrule=Tag|AnyOf|%Q0|||")
    }
    let tolerant = try #require(
      try decodeListRules(
        "rules=999\r\nmatch=any\rgroup=all\nrule=Pages|Under|||12|\nrule=Unknown|AnyOf|a|||"))
    #expect(!tolerant.matchAll)
    #expect(tolerant.groups.count == 1)
    #expect(tolerant.groups[0].rules.count == 1)
    #expect(
      try decodeListRules("rules=2\nrule=Pages|Under|||2147483648|")?.rules.first?.high == nil)
  }

  @Test func ruleCompletenessOperatorsAndStrictNumericBounds() {
    #expect(!ListRule(field: .Tag, operator: .AnyOf).isComplete)
    #expect(!ListRule(field: .Pages, operator: .Between, low: 2, high: 1).isComplete)
    #expect(ListRule(field: .Pages, operator: .Between, low: 1, high: 1).isComplete)
    #expect(!ListRule(field: .Added, operator: .InLast, low: 0, unit: .Days).isComplete)
    #expect(ListRule(field: .Downloaded, operator: .IsNot).isComplete)
    #expect(ListRuleField.Tag.operators() == [.AnyOf, .AllOf, .NoneOf])
    #expect(ListRuleField.Series.operators() == [.AnyOf, .NoneOf])
    #expect(ListRuleField.Published.operators() == [.Under, .Over, .Between])
    #expect(ListRuleField.Added.operators() == [.InLast, .NotInLast])
    #expect(ListRuleField.Downloaded.operators() == [.Is, .IsNot])
    #expect(ListRuleOperator.Under.label(.Published) == "Before")
    #expect(ListRuleField.Source.valueLabel("GRIMMORY") == "Grimmory")
    #expect(ListRuleField.Library.isPickable == false)
    #expect(ListRules(groups: [ListRuleGroup()]).isEmpty)
    #expect(
      ListRules(rules: [ListRule(field: .Library, operator: .AnyOf, values: ["x"])]).fitsMagicShelf
        == false)
  }

  @Test func seriesContainersPreserveSourceSpecificCoversAndAggregates() throws {
    let a = ReadableItem(
      id: "a", sourceType: .KAVITA, libraryId: "l", remoteFileType: "12", title: "Issue A",
      format: .CBZ,
      coverUrl: "https://server/api/Image/chapter-cover?id=1&apiKey=key&x=2", description: " ",
      addedAtEpochMillis: 100,
      publishedYear: 2005,
      comicMetadata: ComicMetadata(
        series: "Series", publishers: ["Pub"], tags: ["tag"], locations: ["Tokyo"]))
    let b = a.copy {
      $0.id = "b"
      $0.addedAtEpochMillis = 300
      $0.publishedYear = 2001
      $0.description = "Description"
    }
    let container = try buildSeriesContainer(sourceType: .KAVITA, seriesKey: "l::12", issues: [a, b])
    #expect(container.coverUrl == "https://server/api/Image/series-cover?seriesId=12&apiKey=key")
    #expect(container.description == "Description")
    #expect(container.addedAtEpochMillis == 300)
    #expect(container.publishedYear == 2001)
    #expect(container.comicMetadata?.locations == ["Tokyo"])
    #expect(container.comicMetadata?.issueTitle == "2 issues")
    #expect(!container.supportsManualReadStatusAction())
    #expect(a.kavitaCatalogSeriesKey() == "l::12")
    #expect(container.comicSeriesPreferenceKey() == "l::12")
  }

  @Test func rootsDownloadsAndFacetEntriesKeepMembership() throws {
    let a = ReadableItem(
      id: "a", sourceType: .KAVITA, libraryId: "l", remoteFileType: "s", title: "A", format: .CBZ)
    let b = a.copy { $0.id = "b" }
    let roots = try deriveGridRootsWithMembers(sourceType: .KAVITA, sourceItems: [a, b])
    let root = try #require(roots.first)
    #expect(root.memberItemIds == ["a", "b"])
    #expect(resolveRemoteDownloadActionItems(selectedItem: root.root, items: [a, b]) == [a, b])
    #expect(
      trackedRemoteDownloadItemIds(selectedItem: a, items: [a, b]) == ["a", "kavita:series:l::s"])
    #expect(
      trackedRemoteDownloadItemIds(selectedItem: root.root, items: [a, b]) == [
        "a", "b", "kavita:series:l::s",
      ])
    #expect(
      try deriveGridRootsWithMembers(sourceType: .LOCAL, sourceItems: [a]).first?.memberItemIds == ["a"]
    )
    let entries = a.libraryRootFacetEntries()
    #expect(
      entries == [
        LibraryRootFacetEntry(dimension: .FORMAT, value: "CBZ"),
        LibraryRootFacetEntry(dimension: .LIBRARY, value: "l"),
      ])
    #expect(remoteItemSourceType("grimmory:item:12") == .GRIMMORY)
    #expect(remoteItemSourceType("GRIMMORY:item:12") == nil)
    #expect(SourceType.GRIMMORY.displayName() == "Grimmory")
  }

  @Test func facetAggregationKeepsAndroidOmissions() {
    let item = book(tags: ["t"]).copy {
      $0.bookMetadata?.moods = ["Dark"]
      $0.bookMetadata?.shelves = ["Shelf"]
    }
    #expect(item.facetMetadata().moods == ["Dark"])
    #expect([item].aggregateFacetMetadata().moods.isEmpty)
    #expect([item].aggregateFacetMetadata().shelves.isEmpty)
    let base = buildLibraryFilterFacets(items: [item])
    #expect(base.moods.isEmpty)
    let tagged = buildLibraryTagFilterFacets(
      items: [item], filters: LibraryFilterState(), tagKindOf: { _ in .THEME })
    #expect(base.withTagFacets(tagged).moods == ["Dark"])
    #expect(
      resolveLibraryFilterPanels(sourceType: .LOCAL, preferredPanels: [.Mood])
        == availableLibraryFilterPanels(.LOCAL))
    #expect(
      resolveLibraryFilterPanels(sourceType: .LOCAL, preferredPanels: [.Pages, .Pages, .Author])
        == [.Pages, .Author])
  }

  @Test func journalDerivedValuesAndFinishBounds() throws {
    let item = book().copy {
      $0.pageCount = 100
      $0.remoteId = "remote"
    }
    let finish = item.finishedProgressJournalEvent(
      sourceKey: "local", occurredAtEpochMillis: 500, toPercent: 1.2, toPage: 100)
    #expect(finish.id == "local:progress:b:500")
    #expect(finish.toPercent == 1)
    #expect(finish.remoteEventId == "remote")
    let start = finish.copy {
      $0.eventType = .STARTED
      $0.occurredAtEpochMillis = 100
      $0.toPage = 1
    }
    let laterFinish = finish.copy { $0.occurredAtEpochMillis = 1000 }
    let entry = item.toJournalEntry(
      rating: 20, reviewText: "Review", reviewedAtEpochMillis: nil, updatedAtEpochMillis: 2000)
    #expect(entry.rating == 10)
    #expect(
      entry.toItemRef().toJournalEntry(
        rating: 0, reviewText: "", reviewedAtEpochMillis: nil, updatedAtEpochMillis: 0
      ).rating == 1)
    let ref = finish.toItemRef().copy {
      $0.itemPrimaryText = "Display"
      $0.itemSecondaryText = "Display"
    }
    #expect(ref.displayTitle == "Display")
    #expect(ref.displaySubtitle == nil)
    let summary = JournalItemSummary(item: ref, events: [finish, start, laterFinish], entry: entry)
    #expect(summary.startedAtEpochMillis == 100)
    #expect(summary.finishedAtEpochMillis == 1000)
    #expect(summary.finishedAtWithin(startEpochMillis: 500, endEpochMillis: 1000) == 500)
    #expect(summary.lastActivityAtEpochMillis == 2000)
    #expect(summary.latestProgressLabel == "100 / 100")
    #expect(summary.isFinished)
    #expect(summary.sessionCount == 0)
    #expect(summary.totalReadingTimeMillis == 0)
    #expect(
      JournalSnapshot(entries: [entry, entry.copy { $0.reviewText = "last" }]).entryByItemId["b"]?
        .reviewText == "last")
    #expect(classifyJournalMedia(sourceType: .KAVITA, itemKind: .BOOK, format: .CBZ) == .BOOK)
    #expect(item.journalMediaType() == .BOOK)
    #expect(JournalFacetRow(label: "x", itemIds: ["a", "a"]).count == 2)
  }

  @Test func journalPeriodsUseGregorianDeviceTimeZone() throws {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = .current
    func millis(_ month: Int, _ day: Int) throws -> Int64 {
      Int64(
        try #require(calendar.date(from: DateComponents(year: 2024, month: month, day: day)))
          .timeIntervalSince1970 * 1000)
    }
    let bounds = periodBounds(period: .MONTH, nowEpochMillis: try millis(2, 15))
    #expect(bounds.0 == (try millis(2, 1)))
    #expect(bounds.1 == (try millis(3, 1)))
    let year = periodBounds(period: .YEAR, nowEpochMillis: try millis(2, 15))
    #expect(year.0 == (try millis(1, 1)))
    #expect(
      calendar.component(.year, from: Date(timeIntervalSince1970: Double(year.1) / 1000)) == 2025)
  }

  @Test func progressTimestampDefaultIsCurrentAndKindDefaultIsNotRecomputedOnCopy() {
    let before = currentEpochMillis()
    let snapshot = ProgressSyncSnapshot(itemId: "i", locatorType: .PAGE)
    #expect(snapshot.updatedAtEpochMillis >= before)
    #expect(snapshot.updatedAtEpochMillis <= currentEpochMillis())
    #expect(snapshot.syncState == .CLEAN)
    #expect(!snapshot.isExplicitUnreadReset)
    #expect(book().kind == .BOOK)
    #expect(book().copy { $0.format = .CBZ }.kind == .BOOK)
    #expect(
      ReadableItem(id: "c", sourceType: .LOCAL, libraryId: "l", title: "C", format: .CBR).kind
        == .COMIC)
  }

  @Test func coldFlowHasIndependentCollectorsAndPropagatesFailure() async throws {
    let flow = ModelFlow<Int> {
      AsyncThrowingStream { c in
        c.yield(1)
        c.yield(2)
        c.finish()
      }
    }
    var first: [Int] = []
    var second: [Int] = []
    for try await value in flow { first.append(value) }
    for try await value in flow { second.append(value) }
    #expect(first == [1, 2])
    #expect(second == first)
    let failing = ModelFlow<Int> { AsyncThrowingStream { $0.finish(throwing: ProbeError.failure) } }
    await #expect(throws: ProbeError.self) { for try await _ in failing {} }
  }

  @Test func suspendCatchingReturnsValuesAndRethrowsCancellation() async throws {
    let value = try await runSuspendCatching { 42 }
    #expect(try value.get() == 42)
    let failure: Result<Int, any Error> = try await runSuspendCatching { throw ProbeError.failure }
    #expect(throws: ProbeError.self) { try failure.get() }
    await #expect(throws: CancellationError.self) {
      let _: Result<Int, any Error> = try await runSuspendCatching { throw CancellationError() }
    }
  }

  @Test func fixRound1SuspendCatchingRethrowsCancelledURLRequest() async {
    await #expect(throws: CancellationError.self) {
      let _: Result<Int, any Error> = try await runSuspendCatching { throw URLError(.cancelled) }
    }
    #expect(!Task.isCancelled)
  }

  @Test func fixRound1SuspendCatchingReturnsTimeoutAsFailure() async throws {
    let result: Result<Int, any Error> = try await runSuspendCatching { throw URLError(.timedOut) }
    guard case .failure(let error) = result else {
      Issue.record("Expected failure")
      return
    }
    #expect((error as? URLError)?.code == .timedOut)
  }

  @Test func atomicWriteReplacesAndCleansUpOnFailureOrCancellation() async throws {
    let directory = URL(fileURLWithPath: #filePath).deletingLastPathComponent()
      .deletingLastPathComponent().deletingLastPathComponent()
      .appendingPathComponent(".build/atomic-tests/\(UUID().uuidString)")
    let target = directory.appendingPathComponent("cover")
    let temp = directory.appendingPathComponent("cover.tmp")
    defer { try? FileManager.default.removeItem(at: directory) }
    try await writeFileAtomically(destination: target, targetDescription: "the cover") {
      try Data("old".utf8).write(to: $0)
    }
    try await writeFileAtomically(destination: target, targetDescription: "the cover") {
      try Data("new".utf8).write(to: $0)
    }
    #expect(try String(contentsOf: target, encoding: .utf8) == "new")
    #expect(!FileManager.default.fileExists(atPath: temp.path))
    await #expect(throws: ProbeError.self) {
      try await writeFileAtomically(destination: target, targetDescription: "the cover") {
        try Data("partial".utf8).write(to: $0)
        throw ProbeError.failure
      }
    }
    #expect(try String(contentsOf: target, encoding: .utf8) == "new")
    #expect(!FileManager.default.fileExists(atPath: temp.path))
    await #expect(throws: CancellationError.self) {
      try await writeFileAtomically(destination: target, targetDescription: "the cover") { _ in
        throw CancellationError()
      }
    }
    do {
      try await writeFileAtomically(destination: target, targetDescription: "the cover") { _ in }
      Issue.record("Missing temporary file should fail finalization")
    } catch let error as AtomicFileFinalizationError {
      #expect(error.errorDescription == "Unable to finalize the cover.")
    }
    #expect(try String(contentsOf: target, encoding: .utf8) == "new")
    #expect(!FileManager.default.fileExists(atPath: temp.path))
  }

  @Test func repositoryDefaultArgumentsDispatchToOverrides() async throws {
    let probe = JournalProbe()
    let repository: any JournalRepository = probe
    try await repository.replaceCleanSourceJournalCache(sourceType: .LOCAL, events: [], entries: [])
    #expect(await probe.replacements == 1)
    #expect(try await repository.getDirtyJournalEntriesForSource(sourceType: .LOCAL).isEmpty)
    var count = 0
    for try await _ in repository.observeWriteState() { count += 1 }
    #expect(count == 1)
    let store = ProgressProbe()
    let contract: any ProgressSyncStore = store
    contract.saveProgress(item: book(), locator: ProgressSyncLocator(locatorType: .PERCENT))
    #expect(store.saves.withLock { $0 } == 1)
  }
}

private enum ProbeError: Error { case failure }

private actor JournalProbe: JournalRepository {
  var replacements = 0
  nonisolated func observeSnapshot() -> ModelFlow<JournalSnapshot> {
    ModelFlow {
      AsyncThrowingStream {
        $0.yield(JournalSnapshot())
        $0.finish()
      }
    }
  }
  func recordReaderProgress(input: JournalProgressInput) async throws {}
  func saveJournalEntry(item: ReadableItem, rating: Int?, reviewText: String) async throws {}
  func saveJournalEntry(item: JournalItemRef, rating: Int?, reviewText: String) async throws {}
  func deleteItemJournal(itemId: String) async throws {}
  func replaceCleanSourceJournalCache(
    sourceType: SourceType, events: [JournalReadingEvent], entries: [ItemJournalEntry],
    sessions: [JournalReadingSession], preserveReviewFieldsWhenIncomingBlank: Bool,
    preserveRatingWhenIncomingBlank: Bool, preserveReadingEventsWhenIncomingIncomplete: Bool,
    preserveReadingSessionsWhenIncomingIncomplete: Bool,
    readingEventReplacementItemIds: ModelStringSet?,
    readingSessionReplacementItemIds: ModelStringSet?,
    journalEntryReplacementItemIds: ModelStringSet?,
    preserveRatingOnlyEntriesWhenIncomingMissing: Bool,
    ratingOnlyPreservationExcludedItemIds: ModelStringSet?
  ) async throws { replacements += 1 }
}
private final class ProgressProbe: ProgressSyncStore {
  let saves = Mutex(0)
  var isHydratedFlow: ModelFlow<Bool> {
    ModelFlow {
      AsyncThrowingStream {
        $0.yield(true)
        $0.finish()
      }
    }
  }
  var progressByItemIdFlow: ModelFlow<ModelStringMap<ProgressSyncSnapshot>> {
    ModelFlow { AsyncThrowingStream { $0.finish() } }
  }
  func currentProgressByItemId() -> ModelStringMap<ProgressSyncSnapshot> { [:] }
  func getProgress(item: ReadableItem) -> ProgressSyncSnapshot? { nil }
  func saveProgress(
    item: ReadableItem, locator: ProgressSyncLocator, isFinished: Bool, isExplicitUnreadReset: Bool,
    syncState: SyncState, pageCount: Int?, updatedAtEpochMillis: Int64
  ) { saves.withLock { $0 += 1 } }
  func replaceProgressIfCurrent(expected: ProgressSyncSnapshot, replacement: ProgressSyncSnapshot?)
    async throws -> Bool
  { false }
  func clearProgress(itemId: String) {}
  func clearItem(itemId: String) {}
}
