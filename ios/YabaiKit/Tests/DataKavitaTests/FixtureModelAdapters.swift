import CoreModel

@testable import DataKavita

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
extension KavitaResolvedSeriesChapter: FixtureValue {
  init(fixture: FixtureJSON) throws {
    try fixture.requireType("KavitaResolvedSeriesChapter")
    self.init(
      chapter: try fixture.value("chapter", KavitaChapterDto.self),
      volumeName: try fixture.value("volumeName", String?.self)
    )
  }
  var fixtureJSON: FixtureJSON {
    .record(
      "KavitaResolvedSeriesChapter",
      [
        ("chapter", self.`chapter`.fixtureJSON),
        ("volumeName", self.`volumeName`.fixtureJSON),
      ])
  }
}
extension KavitaSeriesMetadata: FixtureValue {
  init(fixture: FixtureJSON) throws {
    try fixture.requireType("KavitaSeriesMetadata")
    self.init(
      summary: try fixture.value("summary", String?.self),
      genres: try fixture.value("genres", [String].self),
      tags: try fixture.value("tags", [String].self),
      writers: try fixture.value("writers", [String].self),
      pencillers: try fixture.value("pencillers", [String].self),
      publishers: try fixture.value("publishers", [String].self),
      languages: try fixture.value("languages", [String].self)
    )
  }
  var fixtureJSON: FixtureJSON {
    .record(
      "KavitaSeriesMetadata",
      [
        ("summary", self.`summary`.fixtureJSON),
        ("genres", self.`genres`.fixtureJSON),
        ("tags", self.`tags`.fixtureJSON),
        ("writers", self.`writers`.fixtureJSON),
        ("pencillers", self.`pencillers`.fixtureJSON),
        ("publishers", self.`publishers`.fixtureJSON),
        ("languages", self.`languages`.fixtureJSON),
      ])
  }
}
extension KavitaSeriesMetadataDto: FixtureValue {
  init(fixture: FixtureJSON) throws {
    try fixture.requireType("KavitaSeriesMetadataDto")
    self.init(
      summary: try fixture.value("summary", String?.self),
      genres: try fixture.value("genres", [KavitaGenreTagDto]?.self),
      tags: try fixture.value("tags", [KavitaTagDto]?.self),
      writers: try fixture.value("writers", [KavitaPersonDto]?.self),
      pencillers: try fixture.value("pencillers", [KavitaPersonDto]?.self),
      publishers: try fixture.value("publishers", [KavitaPersonDto]?.self),
      language: try fixture.value("language", String?.self)
    )
  }
  var fixtureJSON: FixtureJSON {
    .record(
      "KavitaSeriesMetadataDto",
      [
        ("summary", self.`summary`.fixtureJSON),
        ("genres", self.`genres`.fixtureJSON),
        ("tags", self.`tags`.fixtureJSON),
        ("writers", self.`writers`.fixtureJSON),
        ("pencillers", self.`pencillers`.fixtureJSON),
        ("publishers", self.`publishers`.fixtureJSON),
        ("language", self.`language`.fixtureJSON),
      ])
  }
}
extension KavitaCollection: FixtureValue {
  init(fixture: FixtureJSON) throws {
    try fixture.requireType("KavitaCollection")
    self.init(
      id: try fixture.value("id", String.self),
      title: try fixture.value("title", String.self),
      summary: try fixture.value("summary", String?.self),
      promoted: try fixture.value("promoted", Bool.self),
      coverImageLocked: try fixture.value("coverImageLocked", Bool.self),
      itemCount: try fixture.value("itemCount", Int.self),
      ownerUserName: try fixture.value("ownerUserName", String?.self),
      isFromKavitaPlus: try fixture.value("isFromKavitaPlus", Bool.self)
    )
  }
  var fixtureJSON: FixtureJSON {
    .record(
      "KavitaCollection",
      [
        ("id", self.`id`.fixtureJSON),
        ("title", self.`title`.fixtureJSON),
        ("summary", self.`summary`.fixtureJSON),
        ("promoted", self.`promoted`.fixtureJSON),
        ("coverImageLocked", self.`coverImageLocked`.fixtureJSON),
        ("itemCount", self.`itemCount`.fixtureJSON),
        ("ownerUserName", self.`ownerUserName`.fixtureJSON),
        ("isFromKavitaPlus", self.`isFromKavitaPlus`.fixtureJSON),
      ])
  }
}
extension KavitaCollectionSeries: FixtureValue {
  init(fixture: FixtureJSON) throws {
    try fixture.requireType("KavitaCollectionSeries")
    self.init(
      seriesId: try fixture.value("seriesId", String.self),
      libraryId: try fixture.value("libraryId", String.self)
    )
  }
  var fixtureJSON: FixtureJSON {
    .record(
      "KavitaCollectionSeries",
      [
        ("seriesId", self.`seriesId`.fixtureJSON),
        ("libraryId", self.`libraryId`.fixtureJSON),
      ])
  }
}
extension KavitaCollectionUpdateDto: FixtureValue {
  init(fixture: FixtureJSON) throws {
    try fixture.requireType("KavitaCollectionUpdateDto")
    self.init(
      id: try fixture.value("id", Int.self),
      title: try fixture.value("title", String.self),
      summary: try fixture.value("summary", String.self),
      coverImageLocked: try fixture.value("coverImageLocked", Bool.self),
      promoted: try fixture.value("promoted", Bool.self)
    )
  }
  var fixtureJSON: FixtureJSON {
    .record(
      "KavitaCollectionUpdateDto",
      [
        ("id", self.`id`.fixtureJSON),
        ("title", self.`title`.fixtureJSON),
        ("summary", self.`summary`.fixtureJSON),
        ("coverImageLocked", self.`coverImageLocked`.fixtureJSON),
        ("promoted", self.`promoted`.fixtureJSON),
      ])
  }
}
extension KavitaCollectionSeriesUpdateDto: FixtureValue {
  init(fixture: FixtureJSON) throws {
    try fixture.requireType("KavitaCollectionSeriesUpdateDto")
    self.init(
      tag: try fixture.value("tag", KavitaCollectionUpdateDto.self),
      seriesIdsToRemove: try fixture.value("seriesIdsToRemove", [Int].self)
    )
  }
  var fixtureJSON: FixtureJSON {
    .record(
      "KavitaCollectionSeriesUpdateDto",
      [
        ("tag", self.`tag`.fixtureJSON),
        ("seriesIdsToRemove", self.`seriesIdsToRemove`.fixtureJSON),
      ])
  }
}
extension KavitaLoginRequestDto: FixtureValue {
  init(fixture: FixtureJSON) throws {
    try fixture.requireType("KavitaLoginRequestDto")
    self.init(
      username: try fixture.value("username", String?.self),
      password: try fixture.value("password", String?.self),
      apiKey: try fixture.value("apiKey", String?.self)
    )
  }
  var fixtureJSON: FixtureJSON {
    .record(
      "KavitaLoginRequestDto",
      [
        ("username", self.`username`.fixtureJSON),
        ("password", self.`password`.fixtureJSON),
        ("apiKey", self.`apiKey`.fixtureJSON),
      ])
  }
}
extension KavitaTokenRequestDto: FixtureValue {
  init(fixture: FixtureJSON) throws {
    try fixture.requireType("KavitaTokenRequestDto")
    self.init(
      token: try fixture.value("token", String?.self),
      refreshToken: try fixture.value("refreshToken", String?.self)
    )
  }
  var fixtureJSON: FixtureJSON {
    .record(
      "KavitaTokenRequestDto",
      [
        ("token", self.`token`.fixtureJSON),
        ("refreshToken", self.`refreshToken`.fixtureJSON),
      ])
  }
}
extension KavitaUserDto: FixtureValue {
  init(fixture: FixtureJSON) throws {
    try fixture.requireType("KavitaUserDto")
    self.init(
      id: try fixture.value("id", Int?.self),
      username: try fixture.value("username", String?.self),
      token: try fixture.value("token", String?.self),
      refreshToken: try fixture.value("refreshToken", String?.self),
      apiKey: try fixture.value("apiKey", String?.self)
    )
  }
  var fixtureJSON: FixtureJSON {
    .record(
      "KavitaUserDto",
      [
        ("id", self.`id`.fixtureJSON),
        ("username", self.`username`.fixtureJSON),
        ("token", self.`token`.fixtureJSON),
        ("refreshToken", self.`refreshToken`.fixtureJSON),
        ("apiKey", self.`apiKey`.fixtureJSON),
      ])
  }
}
extension KavitaLibraryDto: FixtureValue {
  init(fixture: FixtureJSON) throws {
    try fixture.requireType("KavitaLibraryDto")
    self.init(
      id: try fixture.value("id", Int?.self),
      name: try fixture.value("name", String?.self),
      type: try fixture.value("type", Int?.self),
      coverImage: try fixture.value("coverImage", String?.self)
    )
  }
  var fixtureJSON: FixtureJSON {
    .record(
      "KavitaLibraryDto",
      [
        ("id", self.`id`.fixtureJSON),
        ("name", self.`name`.fixtureJSON),
        ("type", self.`type`.fixtureJSON),
        ("coverImage", self.`coverImage`.fixtureJSON),
      ])
  }
}
extension KavitaSeriesDto: FixtureValue {
  init(fixture: FixtureJSON) throws {
    try fixture.requireType("KavitaSeriesDto")
    self.init(
      id: try fixture.value("id", Int?.self),
      name: try fixture.value("name", String?.self),
      pages: try fixture.value("pages", Int?.self),
      format: try fixture.value("format", Int?.self),
      libraryId: try fixture.value("libraryId", Int?.self),
      libraryName: try fixture.value("libraryName", String?.self),
      created: try fixture.value("created", String?.self),
      lastChapterAddedUtc: try fixture.value("lastChapterAddedUtc", String?.self),
      coverImage: try fixture.value("coverImage", String?.self),
      writers: try fixture.value("writers", [KavitaPersonDto]?.self),
      pencillers: try fixture.value("pencillers", [KavitaPersonDto]?.self),
      publishers: try fixture.value("publishers", [KavitaPersonDto]?.self),
      genres: try fixture.value("genres", [KavitaGenreTagDto]?.self),
      tags: try fixture.value("tags", [KavitaTagDto]?.self),
      language: try fixture.value("language", String?.self),
      pagesRead: try fixture.value("pagesRead", Int?.self),
      latestReadDate: try fixture.value("latestReadDate", String?.self)
    )
  }
  var fixtureJSON: FixtureJSON {
    .record(
      "KavitaSeriesDto",
      [
        ("id", self.`id`.fixtureJSON),
        ("name", self.`name`.fixtureJSON),
        ("pages", self.`pages`.fixtureJSON),
        ("format", self.`format`.fixtureJSON),
        ("libraryId", self.`libraryId`.fixtureJSON),
        ("libraryName", self.`libraryName`.fixtureJSON),
        ("created", self.`created`.fixtureJSON),
        ("lastChapterAddedUtc", self.`lastChapterAddedUtc`.fixtureJSON),
        ("coverImage", self.`coverImage`.fixtureJSON),
        ("writers", self.`writers`.fixtureJSON),
        ("pencillers", self.`pencillers`.fixtureJSON),
        ("publishers", self.`publishers`.fixtureJSON),
        ("genres", self.`genres`.fixtureJSON),
        ("tags", self.`tags`.fixtureJSON),
        ("language", self.`language`.fixtureJSON),
        ("pagesRead", self.`pagesRead`.fixtureJSON),
        ("latestReadDate", self.`latestReadDate`.fixtureJSON),
      ])
  }
}
extension KavitaGroupedSeriesDto: FixtureValue {
  init(fixture: FixtureJSON) throws {
    try fixture.requireType("KavitaGroupedSeriesDto")
    self.init(
      seriesId: try fixture.value("seriesId", Int?.self),
      libraryId: try fixture.value("libraryId", Int?.self),
      created: try fixture.value("created", String?.self),
      chapterId: try fixture.value("chapterId", Int?.self),
      volumeId: try fixture.value("volumeId", Int?.self),
      count: try fixture.value("count", Int?.self)
    )
  }
  var fixtureJSON: FixtureJSON {
    .record(
      "KavitaGroupedSeriesDto",
      [
        ("seriesId", self.`seriesId`.fixtureJSON),
        ("libraryId", self.`libraryId`.fixtureJSON),
        ("created", self.`created`.fixtureJSON),
        ("chapterId", self.`chapterId`.fixtureJSON),
        ("volumeId", self.`volumeId`.fixtureJSON),
        ("count", self.`count`.fixtureJSON),
      ])
  }
}
extension KavitaSeriesDetailDto: FixtureValue {
  init(fixture: FixtureJSON) throws {
    try fixture.requireType("KavitaSeriesDetailDto")
    self.init(
      specials: try fixture.value("specials", [KavitaChapterDto]?.self),
      chapters: try fixture.value("chapters", [KavitaChapterDto]?.self),
      volumes: try fixture.value("volumes", [KavitaVolumeDto]?.self),
      storylineChapters: try fixture.value("storylineChapters", [KavitaChapterDto]?.self)
    )
  }
  var fixtureJSON: FixtureJSON {
    .record(
      "KavitaSeriesDetailDto",
      [
        ("specials", self.`specials`.fixtureJSON),
        ("chapters", self.`chapters`.fixtureJSON),
        ("volumes", self.`volumes`.fixtureJSON),
        ("storylineChapters", self.`storylineChapters`.fixtureJSON),
      ])
  }
}
extension KavitaVolumeDto: FixtureValue {
  init(fixture: FixtureJSON) throws {
    try fixture.requireType("KavitaVolumeDto")
    self.init(
      id: try fixture.value("id", Int?.self),
      name: try fixture.value("name", String?.self),
      seriesId: try fixture.value("seriesId", Int?.self),
      chapters: try fixture.value("chapters", [KavitaChapterDto]?.self)
    )
  }
  var fixtureJSON: FixtureJSON {
    .record(
      "KavitaVolumeDto",
      [
        ("id", self.`id`.fixtureJSON),
        ("name", self.`name`.fixtureJSON),
        ("seriesId", self.`seriesId`.fixtureJSON),
        ("chapters", self.`chapters`.fixtureJSON),
      ])
  }
}
extension KavitaChapterDto: FixtureValue {
  init(fixture: FixtureJSON) throws {
    try fixture.requireType("KavitaChapterDto")
    self.init(
      id: try fixture.value("id", Int?.self),
      range: try fixture.value("range", String?.self),
      number: try fixture.value("number", String?.self),
      minNumber: try fixture.value("minNumber", Float?.self),
      maxNumber: try fixture.value("maxNumber", Float?.self),
      pages: try fixture.value("pages", Int?.self),
      isSpecial: try fixture.value("isSpecial", Bool?.self),
      title: try fixture.value("title", String?.self),
      pagesRead: try fixture.value("pagesRead", Int?.self),
      lastReadingProgressUtc: try fixture.value("lastReadingProgressUtc", String?.self),
      volumeId: try fixture.value("volumeId", Int?.self),
      summary: try fixture.value("summary", String?.self),
      releaseDate: try fixture.value("releaseDate", String?.self),
      volumeTitle: try fixture.value("volumeTitle", String?.self),
      writers: try fixture.value("writers", [KavitaPersonDto]?.self),
      pencillers: try fixture.value("pencillers", [KavitaPersonDto]?.self),
      publishers: try fixture.value("publishers", [KavitaPersonDto]?.self),
      genres: try fixture.value("genres", [KavitaGenreTagDto]?.self),
      tags: try fixture.value("tags", [KavitaTagDto]?.self),
      locations: try fixture.value("locations", [KavitaPersonDto]?.self),
      language: try fixture.value("language", String?.self),
      files: try fixture.value("files", [KavitaChapterFileDto]?.self)
    )
  }
  var fixtureJSON: FixtureJSON {
    .record(
      "KavitaChapterDto",
      [
        ("id", self.`id`.fixtureJSON),
        ("range", self.`range`.fixtureJSON),
        ("number", self.`number`.fixtureJSON),
        ("minNumber", self.`minNumber`.fixtureJSON),
        ("maxNumber", self.`maxNumber`.fixtureJSON),
        ("pages", self.`pages`.fixtureJSON),
        ("isSpecial", self.`isSpecial`.fixtureJSON),
        ("title", self.`title`.fixtureJSON),
        ("pagesRead", self.`pagesRead`.fixtureJSON),
        ("lastReadingProgressUtc", self.`lastReadingProgressUtc`.fixtureJSON),
        ("volumeId", self.`volumeId`.fixtureJSON),
        ("summary", self.`summary`.fixtureJSON),
        ("releaseDate", self.`releaseDate`.fixtureJSON),
        ("volumeTitle", self.`volumeTitle`.fixtureJSON),
        ("writers", self.`writers`.fixtureJSON),
        ("pencillers", self.`pencillers`.fixtureJSON),
        ("publishers", self.`publishers`.fixtureJSON),
        ("genres", self.`genres`.fixtureJSON),
        ("tags", self.`tags`.fixtureJSON),
        ("locations", self.`locations`.fixtureJSON),
        ("language", self.`language`.fixtureJSON),
        ("files", self.`files`.fixtureJSON),
      ])
  }
}
extension KavitaChapterFileDto: FixtureValue {
  init(fixture: FixtureJSON) throws {
    try fixture.requireType("KavitaChapterFileDto")
    self.init(
      fileName: try fixture.value("fileName", String?.self),
      filePath: try fixture.value("filePath", String?.self),
      extension: try fixture.value("extension", String?.self),
      format: try fixture.value("format", Int?.self)
    )
  }
  var fixtureJSON: FixtureJSON {
    .record(
      "KavitaChapterFileDto",
      [
        ("fileName", self.`fileName`.fixtureJSON),
        ("filePath", self.`filePath`.fixtureJSON),
        ("extension", self.`extension`.fixtureJSON),
        ("format", self.`format`.fixtureJSON),
      ])
  }
}
extension KavitaPersonDto: FixtureValue {
  init(fixture: FixtureJSON) throws {
    try fixture.requireType("KavitaPersonDto")
    self.init(
      name: try fixture.value("name", String?.self)
    )
  }
  var fixtureJSON: FixtureJSON {
    .record(
      "KavitaPersonDto",
      [
        ("name", self.`name`.fixtureJSON)
      ])
  }
}
extension KavitaGenreTagDto: FixtureValue {
  init(fixture: FixtureJSON) throws {
    try fixture.requireType("KavitaGenreTagDto")
    self.init(
      title: try fixture.value("title", String?.self)
    )
  }
  var fixtureJSON: FixtureJSON {
    .record(
      "KavitaGenreTagDto",
      [
        ("title", self.`title`.fixtureJSON)
      ])
  }
}
extension KavitaTagDto: FixtureValue {
  init(fixture: FixtureJSON) throws {
    try fixture.requireType("KavitaTagDto")
    self.init(
      title: try fixture.value("title", String?.self)
    )
  }
  var fixtureJSON: FixtureJSON {
    .record(
      "KavitaTagDto",
      [
        ("title", self.`title`.fixtureJSON)
      ])
  }
}
extension KavitaProgressDto: FixtureValue {
  init(fixture: FixtureJSON) throws {
    try fixture.requireType("KavitaProgressDto")
    self.init(
      volumeId: try fixture.value("volumeId", Int?.self),
      chapterId: try fixture.value("chapterId", Int?.self),
      pageNum: try fixture.value("pageNum", Int?.self),
      seriesId: try fixture.value("seriesId", Int?.self),
      libraryId: try fixture.value("libraryId", Int?.self),
      bookScrollId: try fixture.value("bookScrollId", String?.self),
      lastModifiedUtc: try fixture.value("lastModifiedUtc", String?.self)
    )
  }
  var fixtureJSON: FixtureJSON {
    .record(
      "KavitaProgressDto",
      [
        ("volumeId", self.`volumeId`.fixtureJSON),
        ("chapterId", self.`chapterId`.fixtureJSON),
        ("pageNum", self.`pageNum`.fixtureJSON),
        ("seriesId", self.`seriesId`.fixtureJSON),
        ("libraryId", self.`libraryId`.fixtureJSON),
        ("bookScrollId", self.`bookScrollId`.fixtureJSON),
        ("lastModifiedUtc", self.`lastModifiedUtc`.fixtureJSON),
      ])
  }
}
extension KavitaChapterInfoDto: FixtureValue {
  init(fixture: FixtureJSON) throws {
    try fixture.requireType("KavitaChapterInfoDto")
    self.init(
      chapterNumber: try fixture.value("chapterNumber", String?.self),
      volumeNumber: try fixture.value("volumeNumber", String?.self),
      volumeId: try fixture.value("volumeId", Int?.self),
      seriesName: try fixture.value("seriesName", String?.self),
      seriesFormat: try fixture.value("seriesFormat", Int?.self),
      seriesId: try fixture.value("seriesId", Int?.self),
      libraryId: try fixture.value("libraryId", Int?.self),
      pages: try fixture.value("pages", Int?.self),
      title: try fixture.value("title", String?.self),
      chapterTitle: try fixture.value("chapterTitle", String?.self),
      pageDimensions: try fixture.value("pageDimensions", [KavitaFileDimensionDto]?.self)
    )
  }
  var fixtureJSON: FixtureJSON {
    .record(
      "KavitaChapterInfoDto",
      [
        ("chapterNumber", self.`chapterNumber`.fixtureJSON),
        ("volumeNumber", self.`volumeNumber`.fixtureJSON),
        ("volumeId", self.`volumeId`.fixtureJSON),
        ("seriesName", self.`seriesName`.fixtureJSON),
        ("seriesFormat", self.`seriesFormat`.fixtureJSON),
        ("seriesId", self.`seriesId`.fixtureJSON),
        ("libraryId", self.`libraryId`.fixtureJSON),
        ("pages", self.`pages`.fixtureJSON),
        ("title", self.`title`.fixtureJSON),
        ("chapterTitle", self.`chapterTitle`.fixtureJSON),
        ("pageDimensions", self.`pageDimensions`.fixtureJSON),
      ])
  }
}
extension KavitaChapterDetailPlusDto: FixtureValue {
  init(fixture: FixtureJSON) throws {
    try fixture.requireType("KavitaChapterDetailPlusDto")
    self.init(
      rating: try fixture.value("rating", Float?.self),
      hasBeenRated: try fixture.value("hasBeenRated", Bool?.self)
    )
  }
  var fixtureJSON: FixtureJSON {
    .record(
      "KavitaChapterDetailPlusDto",
      [
        ("rating", self.`rating`.fixtureJSON),
        ("hasBeenRated", self.`hasBeenRated`.fixtureJSON),
      ])
  }
}
extension KavitaFileDimensionDto: FixtureValue {
  init(fixture: FixtureJSON) throws {
    try fixture.requireType("KavitaFileDimensionDto")
    self.init(
      width: try fixture.value("width", Int?.self),
      height: try fixture.value("height", Int?.self),
      pageNumber: try fixture.value("pageNumber", Int?.self),
      fileName: try fixture.value("fileName", String?.self),
      isWide: try fixture.value("isWide", Bool?.self)
    )
  }
  var fixtureJSON: FixtureJSON {
    .record(
      "KavitaFileDimensionDto",
      [
        ("width", self.`width`.fixtureJSON),
        ("height", self.`height`.fixtureJSON),
        ("pageNumber", self.`pageNumber`.fixtureJSON),
        ("fileName", self.`fileName`.fixtureJSON),
        ("isWide", self.`isWide`.fixtureJSON),
      ])
  }
}
extension KavitaUpdateRatingDto: FixtureValue {
  init(fixture: FixtureJSON) throws {
    try fixture.requireType("KavitaUpdateRatingDto")
    self.init(
      seriesId: try fixture.value("seriesId", Int.self),
      chapterId: try fixture.value("chapterId", Int.self),
      userRating: try fixture.value("userRating", Float.self)
    )
  }
  var fixtureJSON: FixtureJSON {
    .record(
      "KavitaUpdateRatingDto",
      [
        ("seriesId", self.`seriesId`.fixtureJSON),
        ("chapterId", self.`chapterId`.fixtureJSON),
        ("userRating", self.`userRating`.fixtureJSON),
      ])
  }
}
extension KavitaUpdateUserReviewDto: FixtureValue {
  init(fixture: FixtureJSON) throws {
    try fixture.requireType("KavitaUpdateUserReviewDto")
    self.init(
      seriesId: try fixture.value("seriesId", Int.self),
      chapterId: try fixture.value("chapterId", Int.self),
      body: try fixture.value("body", String?.self)
    )
  }
  var fixtureJSON: FixtureJSON {
    .record(
      "KavitaUpdateUserReviewDto",
      [
        ("seriesId", self.`seriesId`.fixtureJSON),
        ("chapterId", self.`chapterId`.fixtureJSON),
        ("body", self.`body`.fixtureJSON),
      ])
  }
}
extension KavitaUserReviewDto: FixtureValue {
  init(fixture: FixtureJSON) throws {
    try fixture.requireType("KavitaUserReviewDto")
    self.init(
      id: try fixture.value("id", Int?.self),
      body: try fixture.value("body", String?.self),
      bodyJustText: try fixture.value("bodyJustText", String?.self),
      seriesId: try fixture.value("seriesId", Int?.self),
      chapterId: try fixture.value("chapterId", Int?.self),
      libraryId: try fixture.value("libraryId", Int?.self),
      username: try fixture.value("username", String?.self),
      userId: try fixture.value("userId", Int?.self),
      rating: try fixture.value("rating", Float?.self),
      rawBody: try fixture.value("rawBody", String?.self),
      createdUtc: try fixture.value("createdUtc", String?.self)
    )
  }
  var fixtureJSON: FixtureJSON {
    .record(
      "KavitaUserReviewDto",
      [
        ("id", self.`id`.fixtureJSON),
        ("body", self.`body`.fixtureJSON),
        ("bodyJustText", self.`bodyJustText`.fixtureJSON),
        ("seriesId", self.`seriesId`.fixtureJSON),
        ("chapterId", self.`chapterId`.fixtureJSON),
        ("libraryId", self.`libraryId`.fixtureJSON),
        ("username", self.`username`.fixtureJSON),
        ("userId", self.`userId`.fixtureJSON),
        ("rating", self.`rating`.fixtureJSON),
        ("rawBody", self.`rawBody`.fixtureJSON),
        ("createdUtc", self.`createdUtc`.fixtureJSON),
      ])
  }
}
extension KavitaReadingHistoryItemDto: FixtureValue {
  init(fixture: FixtureJSON) throws {
    try fixture.requireType("KavitaReadingHistoryItemDto")
    self.init(
      sessionDataIds: try fixture.value("sessionDataIds", [Int]?.self),
      sessionId: try fixture.value("sessionId", Int?.self),
      startTimeUtc: try fixture.value("startTimeUtc", String?.self),
      endTimeUtc: try fixture.value("endTimeUtc", String?.self),
      seriesId: try fixture.value("seriesId", Int?.self),
      seriesName: try fixture.value("seriesName", String?.self),
      chapters: try fixture.value("chapters", [KavitaReadingHistoryChapterItemDto]?.self),
      libraryId: try fixture.value("libraryId", Int?.self),
      libraryName: try fixture.value("libraryName", String?.self),
      pagesRead: try fixture.value("pagesRead", Int?.self),
      durationSeconds: try fixture.value("durationSeconds", Int?.self),
      totalPages: try fixture.value("totalPages", Int?.self)
    )
  }
  var fixtureJSON: FixtureJSON {
    .record(
      "KavitaReadingHistoryItemDto",
      [
        ("sessionDataIds", self.`sessionDataIds`.fixtureJSON),
        ("sessionId", self.`sessionId`.fixtureJSON),
        ("startTimeUtc", self.`startTimeUtc`.fixtureJSON),
        ("endTimeUtc", self.`endTimeUtc`.fixtureJSON),
        ("seriesId", self.`seriesId`.fixtureJSON),
        ("seriesName", self.`seriesName`.fixtureJSON),
        ("chapters", self.`chapters`.fixtureJSON),
        ("libraryId", self.`libraryId`.fixtureJSON),
        ("libraryName", self.`libraryName`.fixtureJSON),
        ("pagesRead", self.`pagesRead`.fixtureJSON),
        ("durationSeconds", self.`durationSeconds`.fixtureJSON),
        ("totalPages", self.`totalPages`.fixtureJSON),
      ])
  }
}
extension KavitaReadingHistoryChapterItemDto: FixtureValue {
  init(fixture: FixtureJSON) throws {
    try fixture.requireType("KavitaReadingHistoryChapterItemDto")
    self.init(
      chapterId: try fixture.value("chapterId", Int?.self),
      label: try fixture.value("label", String?.self),
      startTimeUtc: try fixture.value("startTimeUtc", String?.self),
      endTimeUtc: try fixture.value("endTimeUtc", String?.self),
      pagesRead: try fixture.value("pagesRead", Int?.self),
      durationSeconds: try fixture.value("durationSeconds", Int?.self),
      startPage: try fixture.value("startPage", Int?.self),
      endPage: try fixture.value("endPage", Int?.self),
      totalPages: try fixture.value("totalPages", Int?.self),
      completed: try fixture.value("completed", Bool?.self)
    )
  }
  var fixtureJSON: FixtureJSON {
    .record(
      "KavitaReadingHistoryChapterItemDto",
      [
        ("chapterId", self.`chapterId`.fixtureJSON),
        ("label", self.`label`.fixtureJSON),
        ("startTimeUtc", self.`startTimeUtc`.fixtureJSON),
        ("endTimeUtc", self.`endTimeUtc`.fixtureJSON),
        ("pagesRead", self.`pagesRead`.fixtureJSON),
        ("durationSeconds", self.`durationSeconds`.fixtureJSON),
        ("startPage", self.`startPage`.fixtureJSON),
        ("endPage", self.`endPage`.fixtureJSON),
        ("totalPages", self.`totalPages`.fixtureJSON),
        ("completed", self.`completed`.fixtureJSON),
      ])
  }
}
extension KavitaFilterV2Dto: FixtureValue {
  init(fixture: FixtureJSON) throws {
    try fixture.requireType("KavitaFilterV2Dto")
    self.init(
      id: try fixture.value("id", Int?.self),
      name: try fixture.value("name", String?.self),
      statements: try fixture.value("statements", [KavitaFilterStatementDto]?.self),
      combination: try fixture.value("combination", Int?.self),
      sortOptions: try fixture.value("sortOptions", KavitaSortOptionsDto?.self),
      limitTo: try fixture.value("limitTo", Int?.self)
    )
  }
  var fixtureJSON: FixtureJSON {
    .record(
      "KavitaFilterV2Dto",
      [
        ("id", self.`id`.fixtureJSON),
        ("name", self.`name`.fixtureJSON),
        ("statements", self.`statements`.fixtureJSON),
        ("combination", self.`combination`.fixtureJSON),
        ("sortOptions", self.`sortOptions`.fixtureJSON),
        ("limitTo", self.`limitTo`.fixtureJSON),
      ])
  }
}
extension KavitaFilterStatementDto: FixtureValue {
  init(fixture: FixtureJSON) throws {
    try fixture.requireType("KavitaFilterStatementDto")
    self.init(
      comparison: try fixture.value("comparison", Int?.self),
      field: try fixture.value("field", Int?.self),
      value: try fixture.value("value", String?.self)
    )
  }
  var fixtureJSON: FixtureJSON {
    .record(
      "KavitaFilterStatementDto",
      [
        ("comparison", self.`comparison`.fixtureJSON),
        ("field", self.`field`.fixtureJSON),
        ("value", self.`value`.fixtureJSON),
      ])
  }
}
extension KavitaSortOptionsDto: FixtureValue {
  init(fixture: FixtureJSON) throws {
    try fixture.requireType("KavitaSortOptionsDto")
    self.init(
      sortField: try fixture.value("sortField", Int?.self),
      isAscending: try fixture.value("isAscending", Bool?.self)
    )
  }
  var fixtureJSON: FixtureJSON {
    .record(
      "KavitaSortOptionsDto",
      [
        ("sortField", self.`sortField`.fixtureJSON),
        ("isAscending", self.`isAscending`.fixtureJSON),
      ])
  }
}
extension KavitaSession: FixtureValue {
  init(fixture: FixtureJSON) throws {
    try fixture.requireType("KavitaSession")
    self.init(
      accessToken: try fixture.value("accessToken", String.self),
      refreshToken: try fixture.value("refreshToken", String?.self),
      apiKey: try fixture.value("apiKey", String?.self)
    )
  }
  var fixtureJSON: FixtureJSON {
    .record(
      "KavitaSession",
      [
        ("accessToken", self.`accessToken`.fixtureJSON),
        ("refreshToken", self.`refreshToken`.fixtureJSON),
        ("apiKey", self.`apiKey`.fixtureJSON),
      ])
  }
}
extension KavitaSeriesEntry: FixtureValue {
  init(fixture: FixtureJSON) throws {
    try fixture.requireType("KavitaSeriesEntry")
    self.init(
      id: try fixture.value("id", String.self),
      libraryId: try fixture.value("libraryId", String.self),
      title: try fixture.value("title", String.self),
      format: try fixture.value("format", FormatType.self),
      pages: try fixture.value("pages", Int?.self),
      addedAtEpochMillis: try fixture.value("addedAtEpochMillis", Int64?.self),
      lastChapterAddedAtEpochMillis: try fixture.value(
        "lastChapterAddedAtEpochMillis", Int64?.self),
      coverUrl: try fixture.value("coverUrl", String?.self),
      writers: try fixture.value("writers", [String].self),
      pencillers: try fixture.value("pencillers", [String].self),
      publishers: try fixture.value("publishers", [String].self),
      genres: try fixture.value("genres", [String].self),
      tags: try fixture.value("tags", [String].self),
      languages: try fixture.value("languages", [String].self),
      pagesRead: try fixture.value("pagesRead", Int?.self),
      latestReadDate: try fixture.value("latestReadDate", String?.self)
    )
  }
  var fixtureJSON: FixtureJSON {
    .record(
      "KavitaSeriesEntry",
      [
        ("id", self.`id`.fixtureJSON),
        ("libraryId", self.`libraryId`.fixtureJSON),
        ("title", self.`title`.fixtureJSON),
        ("format", self.`format`.fixtureJSON),
        ("pages", self.`pages`.fixtureJSON),
        ("addedAtEpochMillis", self.`addedAtEpochMillis`.fixtureJSON),
        ("lastChapterAddedAtEpochMillis", self.`lastChapterAddedAtEpochMillis`.fixtureJSON),
        ("coverUrl", self.`coverUrl`.fixtureJSON),
        ("writers", self.`writers`.fixtureJSON),
        ("pencillers", self.`pencillers`.fixtureJSON),
        ("publishers", self.`publishers`.fixtureJSON),
        ("genres", self.`genres`.fixtureJSON),
        ("tags", self.`tags`.fixtureJSON),
        ("languages", self.`languages`.fixtureJSON),
        ("pagesRead", self.`pagesRead`.fixtureJSON),
        ("latestReadDate", self.`latestReadDate`.fixtureJSON),
      ])
  }
}
extension KavitaSeriesUpdateEntry: FixtureValue {
  init(fixture: FixtureJSON) throws {
    try fixture.requireType("KavitaSeriesUpdateEntry")
    self.init(
      seriesId: try fixture.value("seriesId", String.self),
      libraryId: try fixture.value("libraryId", String?.self),
      createdAtEpochMillis: try fixture.value("createdAtEpochMillis", Int64?.self),
      chapterId: try fixture.value("chapterId", String?.self),
      volumeId: try fixture.value("volumeId", String?.self),
      count: try fixture.value("count", Int?.self)
    )
  }
  var fixtureJSON: FixtureJSON {
    .record(
      "KavitaSeriesUpdateEntry",
      [
        ("seriesId", self.`seriesId`.fixtureJSON),
        ("libraryId", self.`libraryId`.fixtureJSON),
        ("createdAtEpochMillis", self.`createdAtEpochMillis`.fixtureJSON),
        ("chapterId", self.`chapterId`.fixtureJSON),
        ("volumeId", self.`volumeId`.fixtureJSON),
        ("count", self.`count`.fixtureJSON),
      ])
  }
}
extension KavitaChapterCatalogEntry: FixtureValue {
  init(fixture: FixtureJSON) throws {
    try fixture.requireType("KavitaChapterCatalogEntry")
    self.init(
      item: try fixture.value("item", ReadableItem.self),
      progress: try fixture.value("progress", ReadingProgress?.self),
      isExplicitUnreadReset: try fixture.value("isExplicitUnreadReset", Bool.self)
    )
  }
  var fixtureJSON: FixtureJSON {
    .record(
      "KavitaChapterCatalogEntry",
      [
        ("item", self.`item`.fixtureJSON),
        ("progress", self.`progress`.fixtureJSON),
        ("isExplicitUnreadReset", self.`isExplicitUnreadReset`.fixtureJSON),
      ])
  }
}
extension KavitaProgressUpdate: FixtureValue {
  init(fixture: FixtureJSON) throws {
    try fixture.requireType("KavitaProgressUpdate")
    self.init(
      libraryId: try fixture.value("libraryId", Int.self),
      seriesId: try fixture.value("seriesId", Int.self),
      volumeId: try fixture.value("volumeId", Int.self),
      chapterId: try fixture.value("chapterId", Int.self),
      pageNum: try fixture.value("pageNum", Int.self),
      updatedAtEpochMillis: try fixture.value("updatedAtEpochMillis", Int64.self)
    )
  }
  var fixtureJSON: FixtureJSON {
    .record(
      "KavitaProgressUpdate",
      [
        ("libraryId", self.`libraryId`.fixtureJSON),
        ("seriesId", self.`seriesId`.fixtureJSON),
        ("volumeId", self.`volumeId`.fixtureJSON),
        ("chapterId", self.`chapterId`.fixtureJSON),
        ("pageNum", self.`pageNum`.fixtureJSON),
        ("updatedAtEpochMillis", self.`updatedAtEpochMillis`.fixtureJSON),
      ])
  }
}
extension KavitaReadingList: FixtureValue {
  init(fixture: FixtureJSON) throws {
    try fixture.requireType("KavitaReadingList")
    self.init(
      id: try fixture.value("id", String.self),
      title: try fixture.value("title", String.self),
      itemCount: try fixture.value("itemCount", Int.self),
      promoted: try fixture.value("promoted", Bool.self),
      ownerUserName: try fixture.value("ownerUserName", String?.self),
      startingYear: try fixture.value("startingYear", Int?.self),
      endingYear: try fixture.value("endingYear", Int?.self)
    )
  }
  var fixtureJSON: FixtureJSON {
    .record(
      "KavitaReadingList",
      [
        ("id", self.`id`.fixtureJSON),
        ("title", self.`title`.fixtureJSON),
        ("itemCount", self.`itemCount`.fixtureJSON),
        ("promoted", self.`promoted`.fixtureJSON),
        ("ownerUserName", self.`ownerUserName`.fixtureJSON),
        ("startingYear", self.`startingYear`.fixtureJSON),
        ("endingYear", self.`endingYear`.fixtureJSON),
      ])
  }
}
extension KavitaReadingListEntry: FixtureValue {
  init(fixture: FixtureJSON) throws {
    try fixture.requireType("KavitaReadingListEntry")
    self.init(
      id: try fixture.value("id", String.self),
      order: try fixture.value("order", Int.self),
      chapterId: try fixture.value("chapterId", String.self)
    )
  }
  var fixtureJSON: FixtureJSON {
    .record(
      "KavitaReadingListEntry",
      [
        ("id", self.`id`.fixtureJSON),
        ("order", self.`order`.fixtureJSON),
        ("chapterId", self.`chapterId`.fixtureJSON),
      ])
  }
}
extension KavitaReadingListInfoDto: FixtureValue {
  init(fixture: FixtureJSON) throws {
    try fixture.requireType("KavitaReadingListInfoDto")
    self.init(
      id: try fixture.value("id", Int?.self),
      title: try fixture.value("title", String?.self),
      summary: try fixture.value("summary", String?.self),
      promoted: try fixture.value("promoted", Bool?.self),
      coverImageLocked: try fixture.value("coverImageLocked", Bool?.self),
      itemCount: try fixture.value("itemCount", Int?.self),
      startingMonth: try fixture.value("startingMonth", Int?.self),
      startingYear: try fixture.value("startingYear", Int?.self),
      endingMonth: try fixture.value("endingMonth", Int?.self),
      endingYear: try fixture.value("endingYear", Int?.self),
      ownerUserName: try fixture.value("ownerUserName", String?.self),
      tags: try fixture.value("tags", [KavitaReadingListTagDto]?.self)
    )
  }
  var fixtureJSON: FixtureJSON {
    .record(
      "KavitaReadingListInfoDto",
      [
        ("id", self.`id`.fixtureJSON),
        ("title", self.`title`.fixtureJSON),
        ("summary", self.`summary`.fixtureJSON),
        ("promoted", self.`promoted`.fixtureJSON),
        ("coverImageLocked", self.`coverImageLocked`.fixtureJSON),
        ("itemCount", self.`itemCount`.fixtureJSON),
        ("startingMonth", self.`startingMonth`.fixtureJSON),
        ("startingYear", self.`startingYear`.fixtureJSON),
        ("endingMonth", self.`endingMonth`.fixtureJSON),
        ("endingYear", self.`endingYear`.fixtureJSON),
        ("ownerUserName", self.`ownerUserName`.fixtureJSON),
        ("tags", self.`tags`.fixtureJSON),
      ])
  }
}
extension KavitaReadingListTagDto: FixtureValue {
  init(fixture: FixtureJSON) throws {
    try fixture.requireType("KavitaReadingListTagDto")
    self.init(
      title: try fixture.value("title", String?.self)
    )
  }
  var fixtureJSON: FixtureJSON {
    .record(
      "KavitaReadingListTagDto",
      [
        ("title", self.`title`.fixtureJSON)
      ])
  }
}
extension KavitaReadingListEntryDto: FixtureValue {
  init(fixture: FixtureJSON) throws {
    try fixture.requireType("KavitaReadingListEntryDto")
    self.init(
      id: try fixture.value("id", Int?.self),
      order: try fixture.value("order", Int?.self),
      chapterId: try fixture.value("chapterId", Int?.self)
    )
  }
  var fixtureJSON: FixtureJSON {
    .record(
      "KavitaReadingListEntryDto",
      [
        ("id", self.`id`.fixtureJSON),
        ("order", self.`order`.fixtureJSON),
        ("chapterId", self.`chapterId`.fixtureJSON),
      ])
  }
}
extension KavitaCreateReadingListDto: FixtureValue {
  init(fixture: FixtureJSON) throws {
    try fixture.requireType("KavitaCreateReadingListDto")
    self.init(
      title: try fixture.value("title", String.self)
    )
  }
  var fixtureJSON: FixtureJSON {
    .record(
      "KavitaCreateReadingListDto",
      [
        ("title", self.`title`.fixtureJSON)
      ])
  }
}
extension KavitaUpdateReadingListDto: FixtureValue {
  init(fixture: FixtureJSON) throws {
    try fixture.requireType("KavitaUpdateReadingListDto")
    self.init(
      readingListId: try fixture.value("readingListId", Int.self),
      title: try fixture.value("title", String.self),
      summary: try fixture.value("summary", String.self),
      promoted: try fixture.value("promoted", Bool.self),
      coverImageLocked: try fixture.value("coverImageLocked", Bool.self),
      startingMonth: try fixture.value("startingMonth", Int.self),
      startingYear: try fixture.value("startingYear", Int.self),
      endingMonth: try fixture.value("endingMonth", Int.self),
      endingYear: try fixture.value("endingYear", Int.self),
      tags: try fixture.value("tags", [String].self)
    )
  }
  var fixtureJSON: FixtureJSON {
    .record(
      "KavitaUpdateReadingListDto",
      [
        ("readingListId", self.`readingListId`.fixtureJSON),
        ("title", self.`title`.fixtureJSON),
        ("summary", self.`summary`.fixtureJSON),
        ("promoted", self.`promoted`.fixtureJSON),
        ("coverImageLocked", self.`coverImageLocked`.fixtureJSON),
        ("startingMonth", self.`startingMonth`.fixtureJSON),
        ("startingYear", self.`startingYear`.fixtureJSON),
        ("endingMonth", self.`endingMonth`.fixtureJSON),
        ("endingYear", self.`endingYear`.fixtureJSON),
        ("tags", self.`tags`.fixtureJSON),
      ])
  }
}
extension KavitaReadingListChapterDto: FixtureValue {
  init(fixture: FixtureJSON) throws {
    try fixture.requireType("KavitaReadingListChapterDto")
    self.init(
      readingListId: try fixture.value("readingListId", Int.self),
      chapterId: try fixture.value("chapterId", Int.self),
      seriesId: try fixture.value("seriesId", Int.self)
    )
  }
  var fixtureJSON: FixtureJSON {
    .record(
      "KavitaReadingListChapterDto",
      [
        ("readingListId", self.`readingListId`.fixtureJSON),
        ("chapterId", self.`chapterId`.fixtureJSON),
        ("seriesId", self.`seriesId`.fixtureJSON),
      ])
  }
}
extension KavitaReadingListPositionDto: FixtureValue {
  init(fixture: FixtureJSON) throws {
    try fixture.requireType("KavitaReadingListPositionDto")
    self.init(
      readingListId: try fixture.value("readingListId", Int.self),
      readingListItemId: try fixture.value("readingListItemId", Int.self),
      fromPosition: try fixture.value("fromPosition", Int.self),
      toPosition: try fixture.value("toPosition", Int.self)
    )
  }
  var fixtureJSON: FixtureJSON {
    .record(
      "KavitaReadingListPositionDto",
      [
        ("readingListId", self.`readingListId`.fixtureJSON),
        ("readingListItemId", self.`readingListItemId`.fixtureJSON),
        ("fromPosition", self.`fromPosition`.fixtureJSON),
        ("toPosition", self.`toPosition`.fixtureJSON),
      ])
  }
}
extension KavitaWantToReadRequestDto: FixtureValue {
  init(fixture: FixtureJSON) throws {
    try fixture.requireType("KavitaWantToReadRequestDto")
    self.init(
      seriesIds: try fixture.value("seriesIds", [Int].self)
    )
  }
  var fixtureJSON: FixtureJSON {
    .record(
      "KavitaWantToReadRequestDto",
      [
        ("seriesIds", self.`seriesIds`.fixtureJSON)
      ])
  }
}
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
