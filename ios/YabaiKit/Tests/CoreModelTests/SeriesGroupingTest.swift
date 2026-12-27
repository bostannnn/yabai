import Testing
@testable import CoreModel

struct SeriesGroupingTest {
  @Test("kavita preserves group key fallbacks and container recognition")
  func keysAndRecognition() throws {
    for source in groupedSources {
      let issue = seriesIssue(source)
      let key = "library::series-id"
      let container = try buildSeriesContainer(sourceType: source, seriesKey: key, issues: [issue])
      #expect(issue.seriesGroupKey() == key)
      #expect(issue.belongsToSeries(key))
      #expect(!issue.belongsToSeries("other::\(key)"))
      #expect(issue.comicSeriesPreferenceKey() == key)
      #expect(!issue.isSeriesContainer())
      #expect(container.id == "\(rootLower(source.rawValue)):series:\(key)")
      #expect(container.isSeriesContainer())
      #expect(container.copy { $0.kind = .BOOK }.isSeriesContainer())
      #expect(container.seriesGroupKey() == nil)
      #expect(!container.belongsToSeries(key))
      #expect(container.comicSeriesPreferenceKey() == key)
      #expect(container.copy { $0.remoteId = " " }.comicSeriesPreferenceKey() == nil)
      #expect(issue.copy { $0.remoteFileType = " " }.seriesGroupKey() == "library::Series")
      #expect(issue.copy { $0.remoteFileType = nil; $0.comicMetadata = nil }.seriesGroupKey() == "library::Issue")
      #expect(issue.copy { $0.remoteFileType = nil; $0.comicMetadata = nil; $0.title = " " }.seriesGroupKey() == nil)
      #expect(issue.copy { $0.kind = .BOOK }.seriesGroupKey() == nil)
      #expect(issue.copy { $0.kind = .BOOK }.comicSeriesPreferenceKey() == nil)
      #expect(!container.copy { $0.id = "other:series:\(key)" }.isSeriesContainer())
    }
  }
  @Test("kavita container keeps its exact field shape")
  func kavitaShape() throws {
    let issues = seriesIssues(.KAVITA)
    let expected = expectedContainer(.KAVITA).copy {
      $0.coverUrl = "https://example.test/api/Image/series-cover?seriesId=series-id&apiKey=test-key"
      $0.comicMetadata = expectedMetadata.copy { $0.locations = ["Tokyo", "Osaka"] }
    }
    #expect(try buildSeriesContainer(sourceType: .KAVITA, seriesKey: "library::series-id", issues: issues) == expected)
  }
  @Test("kavita cover fallback and single issue wording are preserved")
  func coversAndWording() throws {
    let kavita = seriesIssue(.KAVITA).copy { $0.coverUrl = "https://example.test/fallback" }
    #expect(try buildSeriesContainer(sourceType: .KAVITA, seriesKey: "key", issues: [kavita]).coverUrl == kavita.coverUrl)
    for source in groupedSources {
      let container = try buildSeriesContainer(sourceType: source, seriesKey: "key", issues: [seriesIssue(source)])
      #expect(container.comicMetadata?.issueTitle == "1 issue")
      #expect(container.issueCount == 1)
      #expect(container.seriesCountLabel() == "1 issue")
    }
  }

  @Test func mangaContainerCountsVolumes() throws {
    for source in groupedSources {
      let volumes = (1...4).map { number in
        seriesIssue(source).copy {
          $0.id = "v\(number)"
          $0.comicMetadata?.issueNumber = "v\(number)"
        }
      }
      #expect(try buildSeriesContainer(sourceType: source, seriesKey: "key", issues: volumes).seriesCountLabel() == "4 volumes")
      #expect(try buildSeriesContainer(sourceType: source, seriesKey: "key", issues: Array(volumes.prefix(1))).seriesCountLabel() == "1 volume")
      #expect(volumes.first?.seriesCountLabel() == nil)
    }
  }
  @Test("grouping preserves direct roots issue order and existing containers")
  func rootsAndOrder() throws {
    for source in groupedSources {
      let issues = seriesIssues(source)
      let book = issues[0].copy { $0.id = "book"; $0.kind = .BOOK }
      let container = try buildSeriesContainer(sourceType: source, seriesKey: "library::series-id", issues: issues)
      let items = [issues[0], book, issues[1], container]
      let grouping = try deriveSeriesGrouping(sourceType: source, items: items)
      #expect(grouping.rootItems == [book, container, container])
      #expect(grouping.issuesBySeriesKey == ["library::series-id": issues])
      #expect(try deriveGridRootsWithMembers(sourceType: source, sourceItems: [book] + issues) == [
        LibraryGridRoot(root: book, memberItemIds: ["book"]),
        LibraryGridRoot(root: container, memberItemIds: issues.map(\.id)),
      ])
    }
  }
  @Test("grimmory and local have no grouping even for comics or container shaped ids")
  func ungroupedSources() throws {
    for source in [SourceType.GRIMMORY, .LOCAL] {
      let item = seriesIssue(source).copy { $0.id = "\(rootLower(source.rawValue)):series:library::series-id" }
      let items = [item]
      #expect(source.profile.seriesGrouping == nil)
      #expect(item.seriesGroupKey() == nil)
      #expect(item.comicSeriesPreferenceKey() == nil)
      #expect(!item.isSeriesContainer())
      #expect(!item.belongsToSeries("library::series-id"))
      let grouping = try deriveSeriesGrouping(sourceType: source, items: items)
      // Swift arrays are values; Kotlin's assertSame is represented by unchanged contents.
      #expect(grouping.rootItems == items)
      #expect(grouping.issuesBySeriesKey.isEmpty)
      #expect(try deriveGridRootsWithMembers(sourceType: source, sourceItems: items) == [LibraryGridRoot(root: item, memberItemIds: [item.id])])
    }
  }
  @Test("same group key on different servers never mixes download members")
  func downloadMembers() throws {
    let kavita = seriesIssue(.KAVITA)
    let grimmory = seriesIssue(.GRIMMORY)
    let items = [kavita, grimmory]
    for source in groupedSources {
      let issue = try #require(items.first { $0.sourceType == source })
      let container = try buildSeriesContainer(sourceType: source, seriesKey: "library::series-id", issues: [issue])
      #expect(resolveRemoteDownloadActionItems(selectedItem: container, items: items) == [issue])
      #expect(trackedRemoteDownloadItemIds(selectedItem: issue, items: items) == [issue.id, container.id])
      let grouping = try deriveSeriesGrouping(sourceType: source, items: items)
      #expect(grouping.issuesBySeriesKey["library::series-id"] == [issue])
    }
  }
  @Test("kavita catalog series key still accepts books")
  func catalogBooks() {
    let book = seriesIssue(.KAVITA).copy { $0.kind = .BOOK }
    #expect(book.seriesGroupKey() == nil)
    #expect(book.kavitaCatalogSeriesKey() == "library::series-id")
    #expect(book.copy { $0.sourceType = .GRIMMORY }.kavitaCatalogSeriesKey() == nil)
  }
}

private let groupedSources: [SourceType] = [.KAVITA]
private let expectedMetadata = ComicMetadata(
  series: "Series", issueTitle: "2 issues", publishers: ["Publisher", "Other"],
  genres: ["Adventure"], tags: ["Tag"], languages: ["en"])
private func seriesIssue(_ source: SourceType) -> ReadableItem {
  ReadableItem(
    id: "\(rootLower(source.rawValue)):item:1", sourceType: source, libraryId: "library", remoteId: "1",
    remoteFileId: "file-1", remoteFileType: "series-id", title: "Issue", format: .CBZ, kind: .COMIC,
    coverUrl: "https://example.test/api/Image/chapter-cover?chapterId=1&apiKey=test-key&extra=ignored",
    seriesCoverUrl: "https://example.test/series-cover", description: " ", addedAtEpochMillis: 10, publishedYear: 2000,
    comicMetadata: ComicMetadata(series: "Series", writers: ["Writer"], publishers: [" Publisher "],
      genres: ["Adventure"], tags: ["Tag"], languages: ["en"], locations: ["Tokyo"]))
}
private func seriesIssues(_ source: SourceType) -> [ReadableItem] {
  let first = seriesIssue(source)
  return [first, first.copy {
    $0.id = "\(rootLower(source.rawValue)):item:2"
    $0.description = "Description"
    $0.addedAtEpochMillis = 20
    $0.publishedYear = 1999
    $0.comicMetadata = first.comicMetadata?.copy { $0.publishers = ["publisher", "Other"]; $0.locations = ["Osaka"] }
  }]
}
private func expectedContainer(_ source: SourceType) -> ReadableItem {
  ReadableItem(id: "\(rootLower(source.rawValue)):series:library::series-id", sourceType: source,
    libraryId: "library", remoteId: "library::series-id", title: "Series", format: .CBZ, kind: .COMIC,
    description: "Description", addedAtEpochMillis: 20, publishedYear: 1999, issueCount: 2,
    comicMetadata: expectedMetadata)
}
