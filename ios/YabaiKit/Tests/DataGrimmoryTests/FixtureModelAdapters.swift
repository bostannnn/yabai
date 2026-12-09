import CoreModel

@testable import DataGrimmory

extension ReadableItem: FixtureValue {
  init(fixture: FixtureJSON) throws {
    try fixture.requireType("ReadableItem")
    self.init(
      id: try fixture.value("id", String.self),
      sourceType: try fixture.value("sourceType", SourceType.self),
      libraryId: try fixture.value("libraryId", String.self),
      remoteId: try fixture.value("remoteId", String?.self),
      isLocalImport: try fixture.value("isLocalImport", Bool.self),
      remoteFileId: try fixture.value("remoteFileId", String?.self),
      remoteFileType: try fixture.value("remoteFileType", String?.self),
      title: try fixture.value("title", String.self),
      format: try fixture.value("format", FormatType.self),
      kind: try fixture.value("kind", ReadableItemKind.self),
      pageCount: try fixture.value("pageCount", Int?.self),
      coverUrl: try fixture.value("coverUrl", String?.self),
      seriesCoverUrl: try fixture.value("seriesCoverUrl", String?.self),
      description: try fixture.value("description", String?.self),
      addedAtEpochMillis: try fixture.value("addedAtEpochMillis", Int64?.self),
      publishedYear: try fixture.value("publishedYear", Int?.self),
      issueCount: try fixture.value("issueCount", Int?.self),
      bookMetadata: try fixture.value("bookMetadata", BookMetadata?.self),
      comicMetadata: try fixture.value("comicMetadata", ComicMetadata?.self)
    )
  }
  var fixtureJSON: FixtureJSON {
    .record(
      "ReadableItem",
      [
        ("id", self.id.fixtureJSON),
        ("sourceType", self.sourceType.fixtureJSON),
        ("libraryId", self.libraryId.fixtureJSON),
        ("remoteId", self.remoteId.fixtureJSON),
        ("isLocalImport", self.isLocalImport.fixtureJSON),
        ("remoteFileId", self.remoteFileId.fixtureJSON),
        ("remoteFileType", self.remoteFileType.fixtureJSON),
        ("title", self.title.fixtureJSON),
        ("format", self.format.fixtureJSON),
        ("kind", self.kind.fixtureJSON),
        ("pageCount", self.pageCount.fixtureJSON),
        ("coverUrl", self.coverUrl.fixtureJSON),
        ("seriesCoverUrl", self.seriesCoverUrl.fixtureJSON),
        ("description", self.description.fixtureJSON),
        ("addedAtEpochMillis", self.addedAtEpochMillis.fixtureJSON),
        ("publishedYear", self.publishedYear.fixtureJSON),
        ("issueCount", self.issueCount.fixtureJSON),
        ("bookMetadata", self.bookMetadata.fixtureJSON),
        ("comicMetadata", self.comicMetadata.fixtureJSON),
      ])
  }
}

extension BookMetadata: FixtureValue {
  init(fixture: FixtureJSON) throws {
    try fixture.requireType("BookMetadata")
    self.init(
      author: try fixture.value("author", String?.self),
      authors: try fixture.value("authors", [String].self),
      seriesName: try fixture.value("seriesName", String?.self),
      publishers: try fixture.value("publishers", [String].self),
      genres: try fixture.value("genres", [String].self),
      tags: try fixture.value("tags", [String].self),
      languages: try fixture.value("languages", [String].self),
      moods: try fixture.value("moods", [String].self),
      shelves: try fixture.value("shelves", [String].self)
    )
  }
  var fixtureJSON: FixtureJSON {
    .record(
      "BookMetadata",
      [
        ("author", self.author.fixtureJSON),
        ("authors", self.authors.fixtureJSON),
        ("seriesName", self.seriesName.fixtureJSON),
        ("publishers", self.publishers.fixtureJSON),
        ("genres", self.genres.fixtureJSON),
        ("tags", self.tags.fixtureJSON),
        ("languages", self.languages.fixtureJSON),
        ("moods", self.moods.fixtureJSON),
        ("shelves", self.shelves.fixtureJSON),
      ])
  }
}

extension ComicMetadata: FixtureValue {
  init(fixture: FixtureJSON) throws {
    try fixture.requireType("ComicMetadata")
    self.init(
      series: try fixture.value("series", String?.self),
      issueTitle: try fixture.value("issueTitle", String?.self),
      volume: try fixture.value("volume", String?.self),
      issueNumber: try fixture.value("issueNumber", String?.self),
      writers: try fixture.value("writers", [String].self),
      pencillers: try fixture.value("pencillers", [String].self),
      publishers: try fixture.value("publishers", [String].self),
      genres: try fixture.value("genres", [String].self),
      tags: try fixture.value("tags", [String].self),
      languages: try fixture.value("languages", [String].self),
      locations: try fixture.value("locations", [String].self)
    )
  }
  var fixtureJSON: FixtureJSON {
    .record(
      "ComicMetadata",
      [
        ("series", self.series.fixtureJSON),
        ("issueTitle", self.issueTitle.fixtureJSON),
        ("volume", self.volume.fixtureJSON),
        ("issueNumber", self.issueNumber.fixtureJSON),
        ("writers", self.writers.fixtureJSON),
        ("pencillers", self.pencillers.fixtureJSON),
        ("publishers", self.publishers.fixtureJSON),
        ("genres", self.genres.fixtureJSON),
        ("tags", self.tags.fixtureJSON),
        ("languages", self.languages.fixtureJSON),
        ("locations", self.locations.fixtureJSON),
      ])
  }
}

extension SourceType: FixtureEnum {}
extension FormatType: FixtureEnum {}
extension ReadableItemKind: FixtureEnum {}
extension LocatorType: FixtureEnum {}
extension SyncState: FixtureEnum {}
extension LibraryContentType: FixtureEnum {}
extension Library: FixtureValue {
  init(fixture: FixtureJSON) throws {
    try fixture.requireType("Library")
    self.init(
      id: try fixture.value("id", String.self),
      sourceType: try fixture.value("sourceType", SourceType.self),
      title: try fixture.value("title", String.self),
      remoteId: try fixture.value("remoteId", String?.self),
      contentType: try fixture.value("contentType", LibraryContentType.self)
    )
  }
  var fixtureJSON: FixtureJSON {
    .record(
      "Library",
      [
        ("id", self.`id`.fixtureJSON),
        ("sourceType", self.`sourceType`.fixtureJSON),
        ("title", self.`title`.fixtureJSON),
        ("remoteId", self.`remoteId`.fixtureJSON),
        ("contentType", self.`contentType`.fixtureJSON),
      ])
  }
}
extension ReadingProgress: FixtureValue {
  init(fixture: FixtureJSON) throws {
    try fixture.requireType("ReadingProgress")
    self.init(
      itemId: try fixture.value("itemId", String.self),
      locatorType: try fixture.value("locatorType", LocatorType.self),
      page: try fixture.value("page", Int?.self),
      cfi: try fixture.value("cfi", String?.self),
      percent: try fixture.value("percent", Double?.self),
      isFinished: try fixture.value("isFinished", Bool.self),
      syncState: try fixture.value("syncState", SyncState.self),
      updatedAtEpochMillis: try fixture.value("updatedAtEpochMillis", Int64?.self)
    )
  }
  var fixtureJSON: FixtureJSON {
    .record(
      "ReadingProgress",
      [
        ("itemId", self.`itemId`.fixtureJSON),
        ("locatorType", self.`locatorType`.fixtureJSON),
        ("page", self.`page`.fixtureJSON),
        ("cfi", self.`cfi`.fixtureJSON),
        ("percent", self.`percent`.fixtureJSON),
        ("isFinished", self.`isFinished`.fixtureJSON),
        ("syncState", self.`syncState`.fixtureJSON),
        ("updatedAtEpochMillis", self.`updatedAtEpochMillis`.fixtureJSON),
      ])
  }
}
