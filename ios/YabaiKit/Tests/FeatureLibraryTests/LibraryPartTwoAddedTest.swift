import CoreDatabase
import CoreModel
import Foundation
import Synchronization
import Testing
import YabaiUI

@testable import FeatureLibrary

struct LibraryPartTwoAddedTest {
  private func book(_ id: String = "one", source: SourceType = .LOCAL, series: String? = nil)
    -> ReadableItem
  {
    ReadableItem(
      id: id, sourceType: source, libraryId: "library", remoteId: id, title: id, format: .EPUB,
      bookMetadata: BookMetadata(seriesName: series))
  }
  @Test("Added: derived cache evicts the least recently accessed entry at 25")
  func derivedEviction() throws {
    let computer = LibraryDerivedStateComputer()
    let input = LibraryDerivedStateInput(selectedSource: .LOCAL, libraries: [], items: [book()])
    for n in 0..<24 {
      _ = try computer.compute(input.copy { $0.selectedLibrarySearchQuery = String(n) })
    }
    _ = try computer.compute(input.copy { $0.selectedLibrarySearchQuery = "0" })
    #expect(computer.derivedStateCacheHits == 1)
    _ = try computer.compute(input.copy { $0.selectedLibrarySearchQuery = "24" })
    _ = try computer.compute(input.copy { $0.selectedLibrarySearchQuery = "0" })
    #expect(computer.derivedStateCacheHits == 2)
    _ = try computer.compute(input.copy { $0.selectedLibrarySearchQuery = "1" })
    #expect(computer.derivedStateCacheHits == 2)
  }
  @Test("Added: facets cache evicts the least recently accessed entry at 25") func facetsEviction()
    throws
  {
    let computer = LibraryDerivedStateComputer()
    let input = LibraryDerivedStateInput(selectedSource: .LOCAL, libraries: [], items: [book()])
    func keyed(_ n: Int) -> LibraryDerivedStateInput {
      input.copy { $0.selectedLibraryFilters.authors = [String(n)] }
    }
    for n in 0..<24 { _ = try computer.computeQuick(keyed(n)) }
    _ = try computer.computeQuick(keyed(0))
    #expect(computer.filterFacetsCacheHits == 1)
    _ = try computer.computeQuick(keyed(24))
    _ = try computer.computeQuick(keyed(0))
    #expect(computer.filterFacetsCacheHits == 2)
    _ = try computer.computeQuick(keyed(1))
    #expect(computer.filterFacetsCacheHits == 2)
  }
  @Test("Added: rebuilding equal collection inputs hits the derived cache") func rebuiltEqual()
    throws
  {
    let computer = LibraryDerivedStateComputer()
    let input = LibraryDerivedStateInput(
      selectedSource: .LOCAL, libraries: [], items: [book()],
      progressByItemId: ["one": ItemProgressSummary(label: "Read", fraction: 0.3)])
    let before = try computer.compute(input)
    let rebuilt = LibraryDerivedStateInput(
      selectedSource: .LOCAL, libraries: [], items: [book()],
      progressByItemId: ModelStringMap([("one", ItemProgressSummary(label: "Read", fraction: 0.3))])
    )
    #expect(try computer.compute(rebuilt) == before)
    #expect(computer.derivedStateCacheHits == 1)
  }
  @Test("Added: keyComponent uses unpadded UTF-8 Base64url") func base64() {
    #expect(libraryKeyComponent("Привет") == "0J_RgNC40LLQtdGC")
  }
  @Test("Added: average rating rounds a decimal half up") func ratingTie() {
    #expect(seriesAverageRatingBadgeState([8, 9])?.label == "Avg 4.3")
    #expect(libraryOneDecimal(Double(Float(4.25))) == "4.3")
  }
  @Test("Added: language regions are named and non-codes survive") func language() {
    #expect(libraryLanguageName("pt-BR", locale: Locale(identifier: "en")) == "Portuguese (Brazil)")
    #expect(libraryLanguageName(" English ", locale: Locale(identifier: "en")) == "English")
  }
  @Test("Added: read day counts calendar days across daylight saving") func daylightSaving() throws
  {
    let zone = try #require(TimeZone(identifier: "America/New_York"))
    let before = libraryTestMillis(2026, 3, 7, 23, 0, zone: zone)
    let after = libraryTestMillis(2026, 3, 9, 0, 30, zone: zone)
    #expect(after - before < 26 * 60 * 60 * 1000)
    #expect(
      libraryLastReadDay(lastReadAtEpochMillis: before, nowMillis: after, zone: zone)
        == LibraryReadDay("2 days ago"))
  }
  @Test("Added: placeholder hash chooses the known Java palette index") func paletteIndex() {
    #expect(kotlinStringHashCode("hello") == 99_162_322)
    // 99162322 floorMod 12 = 10.
    let spec = libraryCoverPlaceholderSpec(book("hello"))
    #expect(spec.palette.container.toArgb() == Int32(bitPattern: 0xFF72_243E))
  }
  @Test("Added: hand-made cover chooses the vivid accent and ignores transparency")
  func handMadeCover() {
    let red = Int32(bitPattern: 0xFFFF_0000)
    let grey = Int32(bitPattern: 0xFF80_8080)
    #expect(
      coverSwatches([grey, grey, red])
        == AppCoverSwatches(ambient: grey, ambientSecond: red, accent: red))
    #expect(coverSwatches([0x00FF_0000, 0x7FFF_FFFF]) == nil)
  }
  @Test("Added: palette disk text round trips with and without accent and with none")
  func storedPalette() async throws {
    let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    defer { try? FileManager.default.removeItem(at: directory) }
    let cases: [([Int32], String)] = [
      ([Int32(bitPattern: 0xFFFF_0000)], "ffff0000,ffff0000,ffff0000"),
      ([Int32(bitPattern: 0xFF80_8080)], "ff808080,ff808080,"), ([0], "none"),
    ]
    for (index, entry) in cases.enumerated() {
      let url = "https://example.com/\(index)"
      let source = AddedPixelSource(entry.0)
      let first = LibraryCoverPalettes(cacheDirectory: directory, pixelSource: source)
      let expected = await first.swatches(url)
      #expect(source.calls == 1)
      #expect(first.inMemory(url) == expected)
      _ = await first.swatches(url)
      #expect(source.calls == 1)
      let files = try FileManager.default.contentsOfDirectory(
        at: directory.appendingPathComponent("cover_palettes"), includingPropertiesForKeys: nil)
      #expect(files.contains { (try? String(contentsOf: $0, encoding: .utf8)) == entry.1 })
      // Names are SHA-1 lowercase hex, 40 characters.
      #expect(
        files.allSatisfy {
          $0.lastPathComponent.count == 40
            && $0.lastPathComponent.allSatisfy { "0123456789abcdef".contains($0) }
        })
      let secondSource = AddedPixelSource(nil)
      let second = LibraryCoverPalettes(cacheDirectory: directory, pixelSource: secondSource)
      #expect(await second.swatches(url) == expected)
      #expect(secondSource.calls == 0)
    }
  }
  @Test("Added: window resolver emits prefix then whole and skips unneeded work")
  func windowPhases() async {
    let items = (0..<31).map { book(String($0)) }
    var sizes: [Int] = []
    var emitted: [LibraryWindowBadges] = []
    await resolveLibraryWindowBadges(
      renderedItems: items,
      resolver: { window in
        sizes.append(window.count)
        return LibraryWindowBadges(locallyAvailableItemIds: ModelStringSet(window.map(\.id)))
      }, emit: { emitted.append($0) })
    #expect(sizes == [30, 31])
    #expect(emitted.map { $0.locallyAvailableItemIds.count } == [30, 31])
    sizes = []
    emitted = []
    await resolveLibraryWindowBadges(
      renderedItems: items,
      resolver: { _ in
        sizes.append(1)
        return LibraryWindowBadges()
      }, isNeeded: false, emit: { emitted.append($0) })
    #expect(sizes.isEmpty)
    #expect(emitted == [LibraryWindowBadges()])
    emitted = []
    await resolveLibraryWindowBadges(
      renderedItems: [],
      resolver: { _ in
        sizes.append(1)
        return LibraryWindowBadges()
      }, emit: { emitted.append($0) })
    #expect(sizes.isEmpty)
    #expect(emitted == [LibraryWindowBadges()])
    #expect(LibraryWindowSignature(items) != LibraryWindowSignature(Array(items.reversed())))
  }
  @Test("Added: book host lookup precedence and source-scoped distinct related pool")
  func bookHostLookup() throws {
    let item = book()
    let sourceVersion = item.copy { $0.title = "source" }
    let shelfVersion = item.copy { $0.title = "shelf" }
    let otherSource = book("remote", source: .GRIMMORY)
    let model = try #require(
      libraryBookPageHostModel(
        itemId: item.id, sourceItems: [sourceVersion], items: [item, otherSource],
        shelfItems: [shelfVersion]))
    #expect(model.item == sourceVersion)
    #expect(model.relatedPool == [sourceVersion])
    #expect(
      libraryBookPageHostModel(
        itemId: item.id, sourceItems: [], items: [item], shelfItems: [shelfVersion])?.item == item)
    #expect(
      libraryBookPageHostModel(
        itemId: item.id, sourceItems: [], items: [], shelfItems: [shelfVersion])?.item
        == shelfVersion)
    #expect(
      libraryBookPageHostModel(itemId: "missing", sourceItems: [], items: [], shelfItems: []) == nil
    )
  }
  @Test("Added: book host resolves Kavita containers from source items")
  func bookHostContainers() throws {
    for source in [SourceType.KAVITA] {
      let issue = ReadableItem(
        id: "issue", sourceType: source, libraryId: "library", remoteId: "1",
        remoteFileType: "series", title: "Issue", format: .CBZ,
        comicMetadata: ComicMetadata(series: "Series"))
      let container =
        try buildSeriesContainer(sourceType: source, seriesKey: "library::series", issues: [issue])
      let model = try #require(
        libraryBookPageHostModel(
          itemId: issue.id, sourceItems: [container], items: [issue], shelfItems: []))
      #expect(model.seriesContainer == container)
      #expect(
        libraryBookPageHostModel(
          itemId: issue.id, sourceItems: [], items: [issue, container], shelfItems: [])?
          .seriesContainer == nil)
      #expect(
        libraryBookPageSeriesAction(
          book: issue, seriesContainer: container, filters: LibraryFilterState(), panels: [],
          isSeriesBrowseActive: true) == .open(container))
    }
  }
  @Test("Added: book host tag taps require a visible panel") func bookHostTag() {
    let chip = LibraryBrowseChip(row: .GENRE, value: "Action")
    let filters = LibraryFilterState()
    #expect(libraryBookPageTagFilter(chip: chip, filters: filters, panels: []) == nil)
    #expect(
      libraryBookPageTagFilter(chip: chip, filters: filters, panels: [.Genre])
        == filters.filteringBy(chip))
  }
  @Test("Added: see all filters the first series only when allowed") func bookHostSeries() {
    let filters = LibraryFilterState(authors: ["Author"])
    let item = book(series: "Series")
    for source in [SourceType.LOCAL, .GRIMMORY] {
      #expect(
        libraryBookPageSeriesAction(
          book: book(source: source, series: "Series"), seriesContainer: nil,
          filters: filters.withView(.InProgress, source: source), panels: [.Series],
          isSeriesBrowseActive: false) == .filter(.init(series: ["Series"])))
    }
    #expect(
      libraryBookPageSeriesAction(
        book: item, seriesContainer: nil, filters: filters, panels: [], isSeriesBrowseActive: false)
        == nil)
    #expect(
      libraryBookPageSeriesAction(
        book: item, seriesContainer: nil, filters: filters, panels: [.Series],
        isSeriesBrowseActive: true) == nil)
    #expect(
      libraryBookPageSeriesAction(
        book: book(), seriesContainer: nil, filters: filters, panels: [.Series],
        isSeriesBrowseActive: false) == nil)
  }
  @Test("Added: search host tag pool placeholder and blank query rules") func searchHostModel() {
    let item = book()
    let normal = librarySearchPanelHostModel(
      sourceItems: [item], visibleItems: [item], isSeriesBrowseActive: false, query: "book",
      contextTitle: nil, source: .LOCAL)
    #expect(normal.tagPool == [item])
    #expect(normal.results == [item])
    #expect(normal.placeholder == "Search \(SourceType.LOCAL.displayName())")
    let series = librarySearchPanelHostModel(
      sourceItems: [item], visibleItems: [item], isSeriesBrowseActive: true, query: " \n",
      contextTitle: "Series", source: .LOCAL)
    #expect(series.tagPool.isEmpty)
    #expect(series.results.isEmpty)
    #expect(series.placeholder == "Title or number")
  }
  @Test("Added: search outcomes restore keep or clear the query and conditionally filter")
  func searchHostOutcomes() {
    let filters = LibraryFilterState(formats: [.CBZ])
    let item = book()
    let chip = LibraryBrowseChip(row: .GENRE, value: "Action")
    func result(_ outcome: LibrarySearchPanelOutcome, panels: [LibraryFilterPanel] = [])
      -> LibrarySearchPanelHostResult
    {
      librarySearchPanelHostResult(
        outcome: outcome, query: "current", queryAtOpen: "old", filters: filters, panels: panels)
    }
    #expect(result(.Cancel).query == "old")
    #expect(result(.Cancel).filters == filters)
    #expect(result(.Cancel).itemToOpen == nil)
    #expect(result(.Open(item)).query == "old")
    #expect(result(.Open(item)).itemToOpen == item)
    #expect(result(.Open(item)).filters == filters)
    #expect(result(.ShowAll).query == "current")
    #expect(result(.ShowAll).filters.isEmpty)
    #expect(result(.ShowAll).itemToOpen == nil)
    #expect(result(.FilterByTag(chip)).query == "")
    #expect(result(.FilterByTag(chip)).filters == filters.filteringBy(chip))
    #expect(result(.FilterByTag(chip), panels: [.Genre]).filters == filters.filteringBy(chip))
    #expect(result(.FilterByTag(chip), panels: [.Genre]).itemToOpen == nil)
  }
}
private final class AddedPixelSource: LibraryCoverPixelSource {
  private let count = Mutex(0)
  let pixels: [Int32]?
  var calls: Int { count.withLock { $0 } }
  init(_ pixels: [Int32]?) { self.pixels = pixels }
  func smallCoverPixels(imageUrl: String, width: Int, height: Int) async -> [Int32]? {
    #expect(width == 60)
    #expect(height == 90)
    count.withLock { $0 += 1 }
    return pixels
  }
}
