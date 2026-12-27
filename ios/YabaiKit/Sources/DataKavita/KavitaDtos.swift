import CoreModel
import CoreNetwork
// Port of KavitaDtos.kt.
import Foundation

public struct KavitaLoginRequestDto: Hashable, Sendable, ModelCopying, Codable, KavitaWireValue {
  public var `username`: String?
  public var `password`: String?
  public var `apiKey`: String?
  public init(username: String? = nil, password: String? = nil, apiKey: String? = nil) {
    self.`username` = `username`
    self.`password` = `password`
    self.`apiKey` = `apiKey`
  }
  func kavitaWireJSON() throws -> String {
    try kavitaObject([
      ("username", try `username`.map { try $0.kavitaWireJSON() }),
      ("password", try `password`.map { try $0.kavitaWireJSON() }),
      ("apiKey", try `apiKey`.map { try $0.kavitaWireJSON() }),
    ])
  }
  public static func == (lhs: Self, rhs: Self) -> Bool {
    lhs.`username`.map(textKey) == rhs.`username`.map(textKey)
      && lhs.`password`.map(textKey) == rhs.`password`.map(textKey)
      && lhs.`apiKey`.map(textKey) == rhs.`apiKey`.map(textKey)
  }
  public func hash(into hasher: inout Hasher) {
    hasher.combine(self.`username`.map(textKey))
    hasher.combine(self.`password`.map(textKey))
    hasher.combine(self.`apiKey`.map(textKey))
  }
}

public struct KavitaTokenRequestDto: Hashable, Sendable, ModelCopying, Codable, KavitaWireValue {
  public var `token`: String?
  public var `refreshToken`: String?
  public init(token: String? = nil, refreshToken: String? = nil) {
    self.`token` = `token`
    self.`refreshToken` = `refreshToken`
  }
  func kavitaWireJSON() throws -> String {
    try kavitaObject([
      ("token", try `token`.map { try $0.kavitaWireJSON() }),
      ("refreshToken", try `refreshToken`.map { try $0.kavitaWireJSON() }),
    ])
  }
  public static func == (lhs: Self, rhs: Self) -> Bool {
    lhs.`token`.map(textKey) == rhs.`token`.map(textKey)
      && lhs.`refreshToken`.map(textKey) == rhs.`refreshToken`.map(textKey)
  }
  public func hash(into hasher: inout Hasher) {
    hasher.combine(self.`token`.map(textKey))
    hasher.combine(self.`refreshToken`.map(textKey))
  }
}

public struct KavitaUserDto: Hashable, Sendable, ModelCopying, Codable, KavitaWireValue {
  public var `id`: Int?
  public var `username`: String?
  public var `token`: String?
  public var `refreshToken`: String?
  public var `apiKey`: String?
  public init(
    id: Int? = nil, username: String? = nil, token: String? = nil, refreshToken: String? = nil,
    apiKey: String? = nil
  ) {
    self.`id` = `id`
    self.`username` = `username`
    self.`token` = `token`
    self.`refreshToken` = `refreshToken`
    self.`apiKey` = `apiKey`
  }
  func kavitaWireJSON() throws -> String {
    try kavitaObject([
      ("id", try `id`.map { try $0.kavitaWireJSON() }),
      ("username", try `username`.map { try $0.kavitaWireJSON() }),
      ("token", try `token`.map { try $0.kavitaWireJSON() }),
      ("refreshToken", try `refreshToken`.map { try $0.kavitaWireJSON() }),
      ("apiKey", try `apiKey`.map { try $0.kavitaWireJSON() }),
    ])
  }
  public static func == (lhs: Self, rhs: Self) -> Bool {
    lhs.`id` == rhs.`id`
      && lhs.`username`.map(textKey) == rhs.`username`.map(textKey)
      && lhs.`token`.map(textKey) == rhs.`token`.map(textKey)
      && lhs.`refreshToken`.map(textKey) == rhs.`refreshToken`.map(textKey)
      && lhs.`apiKey`.map(textKey) == rhs.`apiKey`.map(textKey)
  }
  public func hash(into hasher: inout Hasher) {
    hasher.combine(self.`id`)
    hasher.combine(self.`username`.map(textKey))
    hasher.combine(self.`token`.map(textKey))
    hasher.combine(self.`refreshToken`.map(textKey))
    hasher.combine(self.`apiKey`.map(textKey))
  }
}

public struct KavitaLibraryDto: Hashable, Sendable, ModelCopying, Codable, KavitaWireValue {
  public var `id`: Int?
  public var `name`: String?
  public var `type`: Int?
  public var `coverImage`: String?
  public init(id: Int? = nil, name: String? = nil, type: Int? = nil, coverImage: String? = nil) {
    self.`id` = `id`
    self.`name` = `name`
    self.`type` = `type`
    self.`coverImage` = `coverImage`
  }
  func kavitaWireJSON() throws -> String {
    try kavitaObject([
      ("id", try `id`.map { try $0.kavitaWireJSON() }),
      ("name", try `name`.map { try $0.kavitaWireJSON() }),
      ("type", try `type`.map { try $0.kavitaWireJSON() }),
      ("coverImage", try `coverImage`.map { try $0.kavitaWireJSON() }),
    ])
  }
  public static func == (lhs: Self, rhs: Self) -> Bool {
    lhs.`id` == rhs.`id`
      && lhs.`name`.map(textKey) == rhs.`name`.map(textKey)
      && lhs.`type` == rhs.`type`
      && lhs.`coverImage`.map(textKey) == rhs.`coverImage`.map(textKey)
  }
  public func hash(into hasher: inout Hasher) {
    hasher.combine(self.`id`)
    hasher.combine(self.`name`.map(textKey))
    hasher.combine(self.`type`)
    hasher.combine(self.`coverImage`.map(textKey))
  }
}

public struct KavitaSeriesDto: Hashable, Sendable, ModelCopying, Codable, KavitaWireValue {
  public var `id`: Int?
  public var `name`: String?
  public var `pages`: Int?
  public var `format`: Int?
  public var `libraryId`: Int?
  public var `libraryName`: String?
  public var `created`: String?
  public var `lastChapterAddedUtc`: String?
  public var `coverImage`: String?
  public var `writers`: [KavitaPersonDto]?
  public var `pencillers`: [KavitaPersonDto]?
  public var `publishers`: [KavitaPersonDto]?
  public var `genres`: [KavitaGenreTagDto]?
  public var `tags`: [KavitaTagDto]?
  public var `language`: String?
  public var `pagesRead`: Int?
  public var `latestReadDate`: String?
  public init(
    id: Int? = nil, name: String? = nil, pages: Int? = nil, format: Int? = nil,
    libraryId: Int? = nil, libraryName: String? = nil, created: String? = nil,
    lastChapterAddedUtc: String? = nil, coverImage: String? = nil,
    writers: [KavitaPersonDto]? = nil, pencillers: [KavitaPersonDto]? = nil,
    publishers: [KavitaPersonDto]? = nil, genres: [KavitaGenreTagDto]? = nil,
    tags: [KavitaTagDto]? = nil, language: String? = nil, pagesRead: Int? = nil,
    latestReadDate: String? = nil
  ) {
    self.`id` = `id`
    self.`name` = `name`
    self.`pages` = `pages`
    self.`format` = `format`
    self.`libraryId` = `libraryId`
    self.`libraryName` = `libraryName`
    self.`created` = `created`
    self.`lastChapterAddedUtc` = `lastChapterAddedUtc`
    self.`coverImage` = `coverImage`
    self.`writers` = `writers`
    self.`pencillers` = `pencillers`
    self.`publishers` = `publishers`
    self.`genres` = `genres`
    self.`tags` = `tags`
    self.`language` = `language`
    self.`pagesRead` = `pagesRead`
    self.`latestReadDate` = `latestReadDate`
  }
  func kavitaWireJSON() throws -> String {
    try kavitaObject([
      ("id", try `id`.map { try $0.kavitaWireJSON() }),
      ("name", try `name`.map { try $0.kavitaWireJSON() }),
      ("pages", try `pages`.map { try $0.kavitaWireJSON() }),
      ("format", try `format`.map { try $0.kavitaWireJSON() }),
      ("libraryId", try `libraryId`.map { try $0.kavitaWireJSON() }),
      ("libraryName", try `libraryName`.map { try $0.kavitaWireJSON() }),
      ("created", try `created`.map { try $0.kavitaWireJSON() }),
      ("lastChapterAddedUtc", try `lastChapterAddedUtc`.map { try $0.kavitaWireJSON() }),
      ("coverImage", try `coverImage`.map { try $0.kavitaWireJSON() }),
      ("writers", try `writers`.map { try $0.kavitaWireJSON() }),
      ("pencillers", try `pencillers`.map { try $0.kavitaWireJSON() }),
      ("publishers", try `publishers`.map { try $0.kavitaWireJSON() }),
      ("genres", try `genres`.map { try $0.kavitaWireJSON() }),
      ("tags", try `tags`.map { try $0.kavitaWireJSON() }),
      ("language", try `language`.map { try $0.kavitaWireJSON() }),
      ("pagesRead", try `pagesRead`.map { try $0.kavitaWireJSON() }),
      ("latestReadDate", try `latestReadDate`.map { try $0.kavitaWireJSON() }),
    ])
  }
  public static func == (lhs: Self, rhs: Self) -> Bool {
    lhs.`id` == rhs.`id`
      && lhs.`name`.map(textKey) == rhs.`name`.map(textKey)
      && lhs.`pages` == rhs.`pages`
      && lhs.`format` == rhs.`format`
      && lhs.`libraryId` == rhs.`libraryId`
      && lhs.`libraryName`.map(textKey) == rhs.`libraryName`.map(textKey)
      && lhs.`created`.map(textKey) == rhs.`created`.map(textKey)
      && lhs.`lastChapterAddedUtc`.map(textKey) == rhs.`lastChapterAddedUtc`.map(textKey)
      && lhs.`coverImage`.map(textKey) == rhs.`coverImage`.map(textKey)
      && lhs.`writers` == rhs.`writers`
      && lhs.`pencillers` == rhs.`pencillers`
      && lhs.`publishers` == rhs.`publishers`
      && lhs.`genres` == rhs.`genres`
      && lhs.`tags` == rhs.`tags`
      && lhs.`language`.map(textKey) == rhs.`language`.map(textKey)
      && lhs.`pagesRead` == rhs.`pagesRead`
      && lhs.`latestReadDate`.map(textKey) == rhs.`latestReadDate`.map(textKey)
  }
  public func hash(into hasher: inout Hasher) {
    hasher.combine(self.`id`)
    hasher.combine(self.`name`.map(textKey))
    hasher.combine(self.`pages`)
    hasher.combine(self.`format`)
    hasher.combine(self.`libraryId`)
    hasher.combine(self.`libraryName`.map(textKey))
    hasher.combine(self.`created`.map(textKey))
    hasher.combine(self.`lastChapterAddedUtc`.map(textKey))
    hasher.combine(self.`coverImage`.map(textKey))
    hasher.combine(self.`writers`)
    hasher.combine(self.`pencillers`)
    hasher.combine(self.`publishers`)
    hasher.combine(self.`genres`)
    hasher.combine(self.`tags`)
    hasher.combine(self.`language`.map(textKey))
    hasher.combine(self.`pagesRead`)
    hasher.combine(self.`latestReadDate`.map(textKey))
  }
}

public struct KavitaGroupedSeriesDto: Hashable, Sendable, ModelCopying, Codable, KavitaWireValue {
  public var `seriesId`: Int?
  public var `libraryId`: Int?
  public var `created`: String?
  public var `chapterId`: Int?
  public var `volumeId`: Int?
  public var `count`: Int?
  public init(
    seriesId: Int? = nil, libraryId: Int? = nil, created: String? = nil, chapterId: Int? = nil,
    volumeId: Int? = nil, count: Int? = nil
  ) {
    self.`seriesId` = `seriesId`
    self.`libraryId` = `libraryId`
    self.`created` = `created`
    self.`chapterId` = `chapterId`
    self.`volumeId` = `volumeId`
    self.`count` = `count`
  }
  func kavitaWireJSON() throws -> String {
    try kavitaObject([
      ("seriesId", try `seriesId`.map { try $0.kavitaWireJSON() }),
      ("libraryId", try `libraryId`.map { try $0.kavitaWireJSON() }),
      ("created", try `created`.map { try $0.kavitaWireJSON() }),
      ("chapterId", try `chapterId`.map { try $0.kavitaWireJSON() }),
      ("volumeId", try `volumeId`.map { try $0.kavitaWireJSON() }),
      ("count", try `count`.map { try $0.kavitaWireJSON() }),
    ])
  }
  public static func == (lhs: Self, rhs: Self) -> Bool {
    lhs.`seriesId` == rhs.`seriesId`
      && lhs.`libraryId` == rhs.`libraryId`
      && lhs.`created`.map(textKey) == rhs.`created`.map(textKey)
      && lhs.`chapterId` == rhs.`chapterId`
      && lhs.`volumeId` == rhs.`volumeId`
      && lhs.`count` == rhs.`count`
  }
  public func hash(into hasher: inout Hasher) {
    hasher.combine(self.`seriesId`)
    hasher.combine(self.`libraryId`)
    hasher.combine(self.`created`.map(textKey))
    hasher.combine(self.`chapterId`)
    hasher.combine(self.`volumeId`)
    hasher.combine(self.`count`)
  }
}

public struct KavitaSeriesDetailDto: Hashable, Sendable, ModelCopying, Codable, KavitaWireValue {
  public var `specials`: [KavitaChapterDto]?
  public var `chapters`: [KavitaChapterDto]?
  public var `volumes`: [KavitaVolumeDto]?
  public var `storylineChapters`: [KavitaChapterDto]?
  public init(
    specials: [KavitaChapterDto]? = nil, chapters: [KavitaChapterDto]? = nil,
    volumes: [KavitaVolumeDto]? = nil, storylineChapters: [KavitaChapterDto]? = nil
  ) {
    self.`specials` = `specials`
    self.`chapters` = `chapters`
    self.`volumes` = `volumes`
    self.`storylineChapters` = `storylineChapters`
  }
  func kavitaWireJSON() throws -> String {
    try kavitaObject([
      ("specials", try `specials`.map { try $0.kavitaWireJSON() }),
      ("chapters", try `chapters`.map { try $0.kavitaWireJSON() }),
      ("volumes", try `volumes`.map { try $0.kavitaWireJSON() }),
      ("storylineChapters", try `storylineChapters`.map { try $0.kavitaWireJSON() }),
    ])
  }
  public static func == (lhs: Self, rhs: Self) -> Bool {
    lhs.`specials` == rhs.`specials`
      && lhs.`chapters` == rhs.`chapters`
      && lhs.`volumes` == rhs.`volumes`
      && lhs.`storylineChapters` == rhs.`storylineChapters`
  }
  public func hash(into hasher: inout Hasher) {
    hasher.combine(self.`specials`)
    hasher.combine(self.`chapters`)
    hasher.combine(self.`volumes`)
    hasher.combine(self.`storylineChapters`)
  }
}

public struct KavitaVolumeDto: Hashable, Sendable, ModelCopying, Codable, KavitaWireValue {
  public var `id`: Int?
  public var `name`: String?
  public var `seriesId`: Int?
  public var `chapters`: [KavitaChapterDto]?
  public init(
    id: Int? = nil, name: String? = nil, seriesId: Int? = nil, chapters: [KavitaChapterDto]? = nil
  ) {
    self.`id` = `id`
    self.`name` = `name`
    self.`seriesId` = `seriesId`
    self.`chapters` = `chapters`
  }
  func kavitaWireJSON() throws -> String {
    try kavitaObject([
      ("id", try `id`.map { try $0.kavitaWireJSON() }),
      ("name", try `name`.map { try $0.kavitaWireJSON() }),
      ("seriesId", try `seriesId`.map { try $0.kavitaWireJSON() }),
      ("chapters", try `chapters`.map { try $0.kavitaWireJSON() }),
    ])
  }
  public static func == (lhs: Self, rhs: Self) -> Bool {
    lhs.`id` == rhs.`id`
      && lhs.`name`.map(textKey) == rhs.`name`.map(textKey)
      && lhs.`seriesId` == rhs.`seriesId`
      && lhs.`chapters` == rhs.`chapters`
  }
  public func hash(into hasher: inout Hasher) {
    hasher.combine(self.`id`)
    hasher.combine(self.`name`.map(textKey))
    hasher.combine(self.`seriesId`)
    hasher.combine(self.`chapters`)
  }
}

public struct KavitaChapterDto: Hashable, Sendable, ModelCopying, Codable, KavitaWireValue {
  public var `id`: Int?
  public var `range`: String?
  public var `number`: String?
  public var `minNumber`: Float?
  public var `maxNumber`: Float?
  public var `pages`: Int?
  public var `isSpecial`: Bool?
  public var `title`: String?
  public var `pagesRead`: Int?
  public var `lastReadingProgressUtc`: String?
  public var `volumeId`: Int?
  public var `summary`: String?
  public var `releaseDate`: String?
  public var `volumeTitle`: String?
  public var `writers`: [KavitaPersonDto]?
  public var `pencillers`: [KavitaPersonDto]?
  public var `publishers`: [KavitaPersonDto]?
  public var `genres`: [KavitaGenreTagDto]?
  public var `tags`: [KavitaTagDto]?
  public var `locations`: [KavitaPersonDto]?
  public var `language`: String?
  public var `files`: [KavitaChapterFileDto]?
  public init(
    id: Int? = nil, range: String? = nil, number: String? = nil, minNumber: Float? = nil,
    maxNumber: Float? = nil, pages: Int? = nil, isSpecial: Bool? = nil, title: String? = nil,
    pagesRead: Int? = nil, lastReadingProgressUtc: String? = nil, volumeId: Int? = nil,
    summary: String? = nil, releaseDate: String? = nil, volumeTitle: String? = nil,
    writers: [KavitaPersonDto]? = nil, pencillers: [KavitaPersonDto]? = nil,
    publishers: [KavitaPersonDto]? = nil, genres: [KavitaGenreTagDto]? = nil,
    tags: [KavitaTagDto]? = nil, locations: [KavitaPersonDto]? = nil, language: String? = nil,
    files: [KavitaChapterFileDto]? = nil
  ) {
    self.`id` = `id`
    self.`range` = `range`
    self.`number` = `number`
    self.`minNumber` = `minNumber`
    self.`maxNumber` = `maxNumber`
    self.`pages` = `pages`
    self.`isSpecial` = `isSpecial`
    self.`title` = `title`
    self.`pagesRead` = `pagesRead`
    self.`lastReadingProgressUtc` = `lastReadingProgressUtc`
    self.`volumeId` = `volumeId`
    self.`summary` = `summary`
    self.`releaseDate` = `releaseDate`
    self.`volumeTitle` = `volumeTitle`
    self.`writers` = `writers`
    self.`pencillers` = `pencillers`
    self.`publishers` = `publishers`
    self.`genres` = `genres`
    self.`tags` = `tags`
    self.`locations` = `locations`
    self.`language` = `language`
    self.`files` = `files`
  }
  func kavitaWireJSON() throws -> String {
    try kavitaObject([
      ("id", try `id`.map { try $0.kavitaWireJSON() }),
      ("range", try `range`.map { try $0.kavitaWireJSON() }),
      ("number", try `number`.map { try $0.kavitaWireJSON() }),
      ("minNumber", try `minNumber`.map { try $0.kavitaWireJSON() }),
      ("maxNumber", try `maxNumber`.map { try $0.kavitaWireJSON() }),
      ("pages", try `pages`.map { try $0.kavitaWireJSON() }),
      ("isSpecial", try `isSpecial`.map { try $0.kavitaWireJSON() }),
      ("title", try `title`.map { try $0.kavitaWireJSON() }),
      ("pagesRead", try `pagesRead`.map { try $0.kavitaWireJSON() }),
      ("lastReadingProgressUtc", try `lastReadingProgressUtc`.map { try $0.kavitaWireJSON() }),
      ("volumeId", try `volumeId`.map { try $0.kavitaWireJSON() }),
      ("summary", try `summary`.map { try $0.kavitaWireJSON() }),
      ("releaseDate", try `releaseDate`.map { try $0.kavitaWireJSON() }),
      ("volumeTitle", try `volumeTitle`.map { try $0.kavitaWireJSON() }),
      ("writers", try `writers`.map { try $0.kavitaWireJSON() }),
      ("pencillers", try `pencillers`.map { try $0.kavitaWireJSON() }),
      ("publishers", try `publishers`.map { try $0.kavitaWireJSON() }),
      ("genres", try `genres`.map { try $0.kavitaWireJSON() }),
      ("tags", try `tags`.map { try $0.kavitaWireJSON() }),
      ("locations", try `locations`.map { try $0.kavitaWireJSON() }),
      ("language", try `language`.map { try $0.kavitaWireJSON() }),
      ("files", try `files`.map { try $0.kavitaWireJSON() }),
    ])
  }
  public static func == (lhs: Self, rhs: Self) -> Bool {
    lhs.`id` == rhs.`id`
      && lhs.`range`.map(textKey) == rhs.`range`.map(textKey)
      && lhs.`number`.map(textKey) == rhs.`number`.map(textKey)
      && lhs.`minNumber` == rhs.`minNumber`
      && lhs.`maxNumber` == rhs.`maxNumber`
      && lhs.`pages` == rhs.`pages`
      && lhs.`isSpecial` == rhs.`isSpecial`
      && lhs.`title`.map(textKey) == rhs.`title`.map(textKey)
      && lhs.`pagesRead` == rhs.`pagesRead`
      && lhs.`lastReadingProgressUtc`.map(textKey) == rhs.`lastReadingProgressUtc`.map(textKey)
      && lhs.`volumeId` == rhs.`volumeId`
      && lhs.`summary`.map(textKey) == rhs.`summary`.map(textKey)
      && lhs.`releaseDate`.map(textKey) == rhs.`releaseDate`.map(textKey)
      && lhs.`volumeTitle`.map(textKey) == rhs.`volumeTitle`.map(textKey)
      && lhs.`writers` == rhs.`writers`
      && lhs.`pencillers` == rhs.`pencillers`
      && lhs.`publishers` == rhs.`publishers`
      && lhs.`genres` == rhs.`genres`
      && lhs.`tags` == rhs.`tags`
      && lhs.`locations` == rhs.`locations`
      && lhs.`language`.map(textKey) == rhs.`language`.map(textKey)
      && lhs.`files` == rhs.`files`
  }
  public func hash(into hasher: inout Hasher) {
    hasher.combine(self.`id`)
    hasher.combine(self.`range`.map(textKey))
    hasher.combine(self.`number`.map(textKey))
    hasher.combine(self.`minNumber`)
    hasher.combine(self.`maxNumber`)
    hasher.combine(self.`pages`)
    hasher.combine(self.`isSpecial`)
    hasher.combine(self.`title`.map(textKey))
    hasher.combine(self.`pagesRead`)
    hasher.combine(self.`lastReadingProgressUtc`.map(textKey))
    hasher.combine(self.`volumeId`)
    hasher.combine(self.`summary`.map(textKey))
    hasher.combine(self.`releaseDate`.map(textKey))
    hasher.combine(self.`volumeTitle`.map(textKey))
    hasher.combine(self.`writers`)
    hasher.combine(self.`pencillers`)
    hasher.combine(self.`publishers`)
    hasher.combine(self.`genres`)
    hasher.combine(self.`tags`)
    hasher.combine(self.`locations`)
    hasher.combine(self.`language`.map(textKey))
    hasher.combine(self.`files`)
  }
}

public struct KavitaChapterFileDto: Hashable, Sendable, ModelCopying, Codable, KavitaWireValue {
  public var `fileName`: String?
  public var `filePath`: String?
  public var `extension`: String?
  public var `format`: Int?
  public init(
    fileName: String? = nil, filePath: String? = nil, extension: String? = nil, format: Int? = nil
  ) {
    self.`fileName` = `fileName`
    self.`filePath` = `filePath`
    self.`extension` = `extension`
    self.`format` = `format`
  }
  func kavitaWireJSON() throws -> String {
    try kavitaObject([
      ("fileName", try `fileName`.map { try $0.kavitaWireJSON() }),
      ("filePath", try `filePath`.map { try $0.kavitaWireJSON() }),
      ("extension", try `extension`.map { try $0.kavitaWireJSON() }),
      ("format", try `format`.map { try $0.kavitaWireJSON() }),
    ])
  }
  public static func == (lhs: Self, rhs: Self) -> Bool {
    lhs.`fileName`.map(textKey) == rhs.`fileName`.map(textKey)
      && lhs.`filePath`.map(textKey) == rhs.`filePath`.map(textKey)
      && lhs.`extension`.map(textKey) == rhs.`extension`.map(textKey)
      && lhs.`format` == rhs.`format`
  }
  public func hash(into hasher: inout Hasher) {
    hasher.combine(self.`fileName`.map(textKey))
    hasher.combine(self.`filePath`.map(textKey))
    hasher.combine(self.`extension`.map(textKey))
    hasher.combine(self.`format`)
  }
}

public struct KavitaPersonDto: Hashable, Sendable, ModelCopying, Codable, KavitaWireValue {
  public var `name`: String?
  public init(name: String? = nil) {
    self.`name` = `name`
  }
  func kavitaWireJSON() throws -> String {
    try kavitaObject([
      ("name", try `name`.map { try $0.kavitaWireJSON() })
    ])
  }
  public static func == (lhs: Self, rhs: Self) -> Bool {
    lhs.`name`.map(textKey) == rhs.`name`.map(textKey)
  }
  public func hash(into hasher: inout Hasher) {
    hasher.combine(self.`name`.map(textKey))
  }
}

public struct KavitaGenreTagDto: Hashable, Sendable, ModelCopying, Codable, KavitaWireValue {
  public var `title`: String?
  public init(title: String? = nil) {
    self.`title` = `title`
  }
  func kavitaWireJSON() throws -> String {
    try kavitaObject([
      ("title", try `title`.map { try $0.kavitaWireJSON() })
    ])
  }
  public static func == (lhs: Self, rhs: Self) -> Bool {
    lhs.`title`.map(textKey) == rhs.`title`.map(textKey)
  }
  public func hash(into hasher: inout Hasher) {
    hasher.combine(self.`title`.map(textKey))
  }
}

public struct KavitaTagDto: Hashable, Sendable, ModelCopying, Codable, KavitaWireValue {
  public var `title`: String?
  public init(title: String? = nil) {
    self.`title` = `title`
  }
  func kavitaWireJSON() throws -> String {
    try kavitaObject([
      ("title", try `title`.map { try $0.kavitaWireJSON() })
    ])
  }
  public static func == (lhs: Self, rhs: Self) -> Bool {
    lhs.`title`.map(textKey) == rhs.`title`.map(textKey)
  }
  public func hash(into hasher: inout Hasher) {
    hasher.combine(self.`title`.map(textKey))
  }
}

public struct KavitaProgressDto: Hashable, Sendable, ModelCopying, Codable, KavitaWireValue {
  public var `volumeId`: Int?
  public var `chapterId`: Int?
  public var `pageNum`: Int?
  public var `seriesId`: Int?
  public var `libraryId`: Int?
  public var `bookScrollId`: String?
  public var `lastModifiedUtc`: String?
  public init(
    volumeId: Int? = nil, chapterId: Int? = nil, pageNum: Int? = nil, seriesId: Int? = nil,
    libraryId: Int? = nil, bookScrollId: String? = nil, lastModifiedUtc: String? = nil
  ) {
    self.`volumeId` = `volumeId`
    self.`chapterId` = `chapterId`
    self.`pageNum` = `pageNum`
    self.`seriesId` = `seriesId`
    self.`libraryId` = `libraryId`
    self.`bookScrollId` = `bookScrollId`
    self.`lastModifiedUtc` = `lastModifiedUtc`
  }
  func kavitaWireJSON() throws -> String {
    try kavitaObject([
      ("volumeId", try `volumeId`.map { try $0.kavitaWireJSON() }),
      ("chapterId", try `chapterId`.map { try $0.kavitaWireJSON() }),
      ("pageNum", try `pageNum`.map { try $0.kavitaWireJSON() }),
      ("seriesId", try `seriesId`.map { try $0.kavitaWireJSON() }),
      ("libraryId", try `libraryId`.map { try $0.kavitaWireJSON() }),
      ("bookScrollId", try `bookScrollId`.map { try $0.kavitaWireJSON() }),
      ("lastModifiedUtc", try `lastModifiedUtc`.map { try $0.kavitaWireJSON() }),
    ])
  }
  public static func == (lhs: Self, rhs: Self) -> Bool {
    lhs.`volumeId` == rhs.`volumeId`
      && lhs.`chapterId` == rhs.`chapterId`
      && lhs.`pageNum` == rhs.`pageNum`
      && lhs.`seriesId` == rhs.`seriesId`
      && lhs.`libraryId` == rhs.`libraryId`
      && lhs.`bookScrollId`.map(textKey) == rhs.`bookScrollId`.map(textKey)
      && lhs.`lastModifiedUtc`.map(textKey) == rhs.`lastModifiedUtc`.map(textKey)
  }
  public func hash(into hasher: inout Hasher) {
    hasher.combine(self.`volumeId`)
    hasher.combine(self.`chapterId`)
    hasher.combine(self.`pageNum`)
    hasher.combine(self.`seriesId`)
    hasher.combine(self.`libraryId`)
    hasher.combine(self.`bookScrollId`.map(textKey))
    hasher.combine(self.`lastModifiedUtc`.map(textKey))
  }
}

public struct KavitaChapterInfoDto: Hashable, Sendable, ModelCopying, Codable, KavitaWireValue {
  public var `chapterNumber`: String?
  public var `volumeNumber`: String?
  public var `volumeId`: Int?
  public var `seriesName`: String?
  public var `seriesFormat`: Int?
  public var `seriesId`: Int?
  public var `libraryId`: Int?
  public var `pages`: Int?
  public var `title`: String?
  public var `chapterTitle`: String?
  public var `pageDimensions`: [KavitaFileDimensionDto]?
  public init(
    chapterNumber: String? = nil, volumeNumber: String? = nil, volumeId: Int? = nil,
    seriesName: String? = nil, seriesFormat: Int? = nil, seriesId: Int? = nil,
    libraryId: Int? = nil, pages: Int? = nil, title: String? = nil, chapterTitle: String? = nil,
    pageDimensions: [KavitaFileDimensionDto]? = nil
  ) {
    self.`chapterNumber` = `chapterNumber`
    self.`volumeNumber` = `volumeNumber`
    self.`volumeId` = `volumeId`
    self.`seriesName` = `seriesName`
    self.`seriesFormat` = `seriesFormat`
    self.`seriesId` = `seriesId`
    self.`libraryId` = `libraryId`
    self.`pages` = `pages`
    self.`title` = `title`
    self.`chapterTitle` = `chapterTitle`
    self.`pageDimensions` = `pageDimensions`
  }
  func kavitaWireJSON() throws -> String {
    try kavitaObject([
      ("chapterNumber", try `chapterNumber`.map { try $0.kavitaWireJSON() }),
      ("volumeNumber", try `volumeNumber`.map { try $0.kavitaWireJSON() }),
      ("volumeId", try `volumeId`.map { try $0.kavitaWireJSON() }),
      ("seriesName", try `seriesName`.map { try $0.kavitaWireJSON() }),
      ("seriesFormat", try `seriesFormat`.map { try $0.kavitaWireJSON() }),
      ("seriesId", try `seriesId`.map { try $0.kavitaWireJSON() }),
      ("libraryId", try `libraryId`.map { try $0.kavitaWireJSON() }),
      ("pages", try `pages`.map { try $0.kavitaWireJSON() }),
      ("title", try `title`.map { try $0.kavitaWireJSON() }),
      ("chapterTitle", try `chapterTitle`.map { try $0.kavitaWireJSON() }),
      ("pageDimensions", try `pageDimensions`.map { try $0.kavitaWireJSON() }),
    ])
  }
  public static func == (lhs: Self, rhs: Self) -> Bool {
    lhs.`chapterNumber`.map(textKey) == rhs.`chapterNumber`.map(textKey)
      && lhs.`volumeNumber`.map(textKey) == rhs.`volumeNumber`.map(textKey)
      && lhs.`volumeId` == rhs.`volumeId`
      && lhs.`seriesName`.map(textKey) == rhs.`seriesName`.map(textKey)
      && lhs.`seriesFormat` == rhs.`seriesFormat`
      && lhs.`seriesId` == rhs.`seriesId`
      && lhs.`libraryId` == rhs.`libraryId`
      && lhs.`pages` == rhs.`pages`
      && lhs.`title`.map(textKey) == rhs.`title`.map(textKey)
      && lhs.`chapterTitle`.map(textKey) == rhs.`chapterTitle`.map(textKey)
      && lhs.`pageDimensions` == rhs.`pageDimensions`
  }
  public func hash(into hasher: inout Hasher) {
    hasher.combine(self.`chapterNumber`.map(textKey))
    hasher.combine(self.`volumeNumber`.map(textKey))
    hasher.combine(self.`volumeId`)
    hasher.combine(self.`seriesName`.map(textKey))
    hasher.combine(self.`seriesFormat`)
    hasher.combine(self.`seriesId`)
    hasher.combine(self.`libraryId`)
    hasher.combine(self.`pages`)
    hasher.combine(self.`title`.map(textKey))
    hasher.combine(self.`chapterTitle`.map(textKey))
    hasher.combine(self.`pageDimensions`)
  }
}

public struct KavitaChapterDetailPlusDto: Hashable, Sendable, ModelCopying, Codable, KavitaWireValue
{
  public var `rating`: Float?
  public var `hasBeenRated`: Bool?
  public init(rating: Float? = nil, hasBeenRated: Bool? = nil) {
    self.`rating` = `rating`
    self.`hasBeenRated` = `hasBeenRated`
  }
  func kavitaWireJSON() throws -> String {
    try kavitaObject([
      ("rating", try `rating`.map { try $0.kavitaWireJSON() }),
      ("hasBeenRated", try `hasBeenRated`.map { try $0.kavitaWireJSON() }),
    ])
  }
  public static func == (lhs: Self, rhs: Self) -> Bool {
    lhs.`rating` == rhs.`rating`
      && lhs.`hasBeenRated` == rhs.`hasBeenRated`
  }
  public func hash(into hasher: inout Hasher) {
    hasher.combine(self.`rating`)
    hasher.combine(self.`hasBeenRated`)
  }
}

public struct KavitaFileDimensionDto: Hashable, Sendable, ModelCopying, Codable, KavitaWireValue {
  public var `width`: Int?
  public var `height`: Int?
  public var `pageNumber`: Int?
  public var `fileName`: String?
  public var `isWide`: Bool?
  public init(
    width: Int? = nil, height: Int? = nil, pageNumber: Int? = nil, fileName: String? = nil,
    isWide: Bool? = nil
  ) {
    self.`width` = `width`
    self.`height` = `height`
    self.`pageNumber` = `pageNumber`
    self.`fileName` = `fileName`
    self.`isWide` = `isWide`
  }
  func kavitaWireJSON() throws -> String {
    try kavitaObject([
      ("width", try `width`.map { try $0.kavitaWireJSON() }),
      ("height", try `height`.map { try $0.kavitaWireJSON() }),
      ("pageNumber", try `pageNumber`.map { try $0.kavitaWireJSON() }),
      ("fileName", try `fileName`.map { try $0.kavitaWireJSON() }),
      ("isWide", try `isWide`.map { try $0.kavitaWireJSON() }),
    ])
  }
  public static func == (lhs: Self, rhs: Self) -> Bool {
    lhs.`width` == rhs.`width`
      && lhs.`height` == rhs.`height`
      && lhs.`pageNumber` == rhs.`pageNumber`
      && lhs.`fileName`.map(textKey) == rhs.`fileName`.map(textKey)
      && lhs.`isWide` == rhs.`isWide`
  }
  public func hash(into hasher: inout Hasher) {
    hasher.combine(self.`width`)
    hasher.combine(self.`height`)
    hasher.combine(self.`pageNumber`)
    hasher.combine(self.`fileName`.map(textKey))
    hasher.combine(self.`isWide`)
  }
}

public struct KavitaUpdateRatingDto: Hashable, Sendable, ModelCopying, Codable, KavitaWireValue {
  public var `seriesId`: Int
  public var `chapterId`: Int
  public var `userRating`: Float
  public init(seriesId: Int, chapterId: Int, userRating: Float) {
    self.`seriesId` = `seriesId`
    self.`chapterId` = `chapterId`
    self.`userRating` = `userRating`
  }
  func kavitaWireJSON() throws -> String {
    try kavitaObject([
      ("seriesId", try `seriesId`.kavitaWireJSON()),
      ("chapterId", try `chapterId`.kavitaWireJSON()),
      ("userRating", try `userRating`.kavitaWireJSON()),
    ])
  }
  public static func == (lhs: Self, rhs: Self) -> Bool {
    lhs.`seriesId` == rhs.`seriesId`
      && lhs.`chapterId` == rhs.`chapterId`
      && lhs.`userRating` == rhs.`userRating`
  }
  public func hash(into hasher: inout Hasher) {
    hasher.combine(self.`seriesId`)
    hasher.combine(self.`chapterId`)
    hasher.combine(self.`userRating`)
  }
}

public struct KavitaUpdateUserReviewDto: Hashable, Sendable, ModelCopying, Codable, KavitaWireValue
{
  public var `seriesId`: Int
  public var `chapterId`: Int
  public var `body`: String?
  public init(seriesId: Int, chapterId: Int, body: String?) {
    self.`seriesId` = `seriesId`
    self.`chapterId` = `chapterId`
    self.`body` = `body`
  }
  func kavitaWireJSON() throws -> String {
    try kavitaObject([
      ("seriesId", try `seriesId`.kavitaWireJSON()),
      ("chapterId", try `chapterId`.kavitaWireJSON()),
      ("body", try `body`.map { try $0.kavitaWireJSON() }),
    ])
  }
  public static func == (lhs: Self, rhs: Self) -> Bool {
    lhs.`seriesId` == rhs.`seriesId`
      && lhs.`chapterId` == rhs.`chapterId`
      && lhs.`body`.map(textKey) == rhs.`body`.map(textKey)
  }
  public func hash(into hasher: inout Hasher) {
    hasher.combine(self.`seriesId`)
    hasher.combine(self.`chapterId`)
    hasher.combine(self.`body`.map(textKey))
  }
}

public struct KavitaUserReviewDto: Hashable, Sendable, ModelCopying, Codable, KavitaWireValue {
  public var `id`: Int?
  public var `body`: String?
  public var `bodyJustText`: String?
  public var `seriesId`: Int?
  public var `chapterId`: Int?
  public var `libraryId`: Int?
  public var `username`: String?
  public var `userId`: Int?
  public var `rating`: Float?
  public var `rawBody`: String?
  public var `createdUtc`: String?
  public init(
    id: Int? = nil, body: String? = nil, bodyJustText: String? = nil, seriesId: Int? = nil,
    chapterId: Int? = nil, libraryId: Int? = nil, username: String? = nil, userId: Int? = nil,
    rating: Float? = nil, rawBody: String? = nil, createdUtc: String? = nil
  ) {
    self.`id` = `id`
    self.`body` = `body`
    self.`bodyJustText` = `bodyJustText`
    self.`seriesId` = `seriesId`
    self.`chapterId` = `chapterId`
    self.`libraryId` = `libraryId`
    self.`username` = `username`
    self.`userId` = `userId`
    self.`rating` = `rating`
    self.`rawBody` = `rawBody`
    self.`createdUtc` = `createdUtc`
  }
  func kavitaWireJSON() throws -> String {
    try kavitaObject([
      ("id", try `id`.map { try $0.kavitaWireJSON() }),
      ("body", try `body`.map { try $0.kavitaWireJSON() }),
      ("bodyJustText", try `bodyJustText`.map { try $0.kavitaWireJSON() }),
      ("seriesId", try `seriesId`.map { try $0.kavitaWireJSON() }),
      ("chapterId", try `chapterId`.map { try $0.kavitaWireJSON() }),
      ("libraryId", try `libraryId`.map { try $0.kavitaWireJSON() }),
      ("username", try `username`.map { try $0.kavitaWireJSON() }),
      ("userId", try `userId`.map { try $0.kavitaWireJSON() }),
      ("rating", try `rating`.map { try $0.kavitaWireJSON() }),
      ("rawBody", try `rawBody`.map { try $0.kavitaWireJSON() }),
      ("createdUtc", try `createdUtc`.map { try $0.kavitaWireJSON() }),
    ])
  }
  public static func == (lhs: Self, rhs: Self) -> Bool {
    lhs.`id` == rhs.`id`
      && lhs.`body`.map(textKey) == rhs.`body`.map(textKey)
      && lhs.`bodyJustText`.map(textKey) == rhs.`bodyJustText`.map(textKey)
      && lhs.`seriesId` == rhs.`seriesId`
      && lhs.`chapterId` == rhs.`chapterId`
      && lhs.`libraryId` == rhs.`libraryId`
      && lhs.`username`.map(textKey) == rhs.`username`.map(textKey)
      && lhs.`userId` == rhs.`userId`
      && lhs.`rating` == rhs.`rating`
      && lhs.`rawBody`.map(textKey) == rhs.`rawBody`.map(textKey)
      && lhs.`createdUtc`.map(textKey) == rhs.`createdUtc`.map(textKey)
  }
  public func hash(into hasher: inout Hasher) {
    hasher.combine(self.`id`)
    hasher.combine(self.`body`.map(textKey))
    hasher.combine(self.`bodyJustText`.map(textKey))
    hasher.combine(self.`seriesId`)
    hasher.combine(self.`chapterId`)
    hasher.combine(self.`libraryId`)
    hasher.combine(self.`username`.map(textKey))
    hasher.combine(self.`userId`)
    hasher.combine(self.`rating`)
    hasher.combine(self.`rawBody`.map(textKey))
    hasher.combine(self.`createdUtc`.map(textKey))
  }
}

public struct KavitaReadingHistoryItemDto: Hashable, Sendable, ModelCopying, Codable,
  KavitaWireValue
{
  public var `sessionDataIds`: [Int]?
  public var `sessionId`: Int?
  public var `startTimeUtc`: String?
  public var `endTimeUtc`: String?
  public var `seriesId`: Int?
  public var `seriesName`: String?
  public var `chapters`: [KavitaReadingHistoryChapterItemDto]?
  public var `libraryId`: Int?
  public var `libraryName`: String?
  public var `pagesRead`: Int?
  public var `durationSeconds`: Int?
  public var `totalPages`: Int?
  public init(
    sessionDataIds: [Int]? = nil, sessionId: Int? = nil, startTimeUtc: String? = nil,
    endTimeUtc: String? = nil, seriesId: Int? = nil, seriesName: String? = nil,
    chapters: [KavitaReadingHistoryChapterItemDto]? = nil, libraryId: Int? = nil,
    libraryName: String? = nil, pagesRead: Int? = nil, durationSeconds: Int? = nil,
    totalPages: Int? = nil
  ) {
    self.`sessionDataIds` = `sessionDataIds`
    self.`sessionId` = `sessionId`
    self.`startTimeUtc` = `startTimeUtc`
    self.`endTimeUtc` = `endTimeUtc`
    self.`seriesId` = `seriesId`
    self.`seriesName` = `seriesName`
    self.`chapters` = `chapters`
    self.`libraryId` = `libraryId`
    self.`libraryName` = `libraryName`
    self.`pagesRead` = `pagesRead`
    self.`durationSeconds` = `durationSeconds`
    self.`totalPages` = `totalPages`
  }
  func kavitaWireJSON() throws -> String {
    try kavitaObject([
      ("sessionDataIds", try `sessionDataIds`.map { try $0.kavitaWireJSON() }),
      ("sessionId", try `sessionId`.map { try $0.kavitaWireJSON() }),
      ("startTimeUtc", try `startTimeUtc`.map { try $0.kavitaWireJSON() }),
      ("endTimeUtc", try `endTimeUtc`.map { try $0.kavitaWireJSON() }),
      ("seriesId", try `seriesId`.map { try $0.kavitaWireJSON() }),
      ("seriesName", try `seriesName`.map { try $0.kavitaWireJSON() }),
      ("chapters", try `chapters`.map { try $0.kavitaWireJSON() }),
      ("libraryId", try `libraryId`.map { try $0.kavitaWireJSON() }),
      ("libraryName", try `libraryName`.map { try $0.kavitaWireJSON() }),
      ("pagesRead", try `pagesRead`.map { try $0.kavitaWireJSON() }),
      ("durationSeconds", try `durationSeconds`.map { try $0.kavitaWireJSON() }),
      ("totalPages", try `totalPages`.map { try $0.kavitaWireJSON() }),
    ])
  }
  public static func == (lhs: Self, rhs: Self) -> Bool {
    lhs.`sessionDataIds` == rhs.`sessionDataIds`
      && lhs.`sessionId` == rhs.`sessionId`
      && lhs.`startTimeUtc`.map(textKey) == rhs.`startTimeUtc`.map(textKey)
      && lhs.`endTimeUtc`.map(textKey) == rhs.`endTimeUtc`.map(textKey)
      && lhs.`seriesId` == rhs.`seriesId`
      && lhs.`seriesName`.map(textKey) == rhs.`seriesName`.map(textKey)
      && lhs.`chapters` == rhs.`chapters`
      && lhs.`libraryId` == rhs.`libraryId`
      && lhs.`libraryName`.map(textKey) == rhs.`libraryName`.map(textKey)
      && lhs.`pagesRead` == rhs.`pagesRead`
      && lhs.`durationSeconds` == rhs.`durationSeconds`
      && lhs.`totalPages` == rhs.`totalPages`
  }
  public func hash(into hasher: inout Hasher) {
    hasher.combine(self.`sessionDataIds`)
    hasher.combine(self.`sessionId`)
    hasher.combine(self.`startTimeUtc`.map(textKey))
    hasher.combine(self.`endTimeUtc`.map(textKey))
    hasher.combine(self.`seriesId`)
    hasher.combine(self.`seriesName`.map(textKey))
    hasher.combine(self.`chapters`)
    hasher.combine(self.`libraryId`)
    hasher.combine(self.`libraryName`.map(textKey))
    hasher.combine(self.`pagesRead`)
    hasher.combine(self.`durationSeconds`)
    hasher.combine(self.`totalPages`)
  }
}

public struct KavitaReadingHistoryChapterItemDto: Hashable, Sendable, ModelCopying, Codable,
  KavitaWireValue
{
  public var `chapterId`: Int?
  public var `label`: String?
  public var `startTimeUtc`: String?
  public var `endTimeUtc`: String?
  public var `pagesRead`: Int?
  public var `durationSeconds`: Int?
  public var `startPage`: Int?
  public var `endPage`: Int?
  public var `totalPages`: Int?
  public var `completed`: Bool?
  public init(
    chapterId: Int? = nil, label: String? = nil, startTimeUtc: String? = nil,
    endTimeUtc: String? = nil, pagesRead: Int? = nil, durationSeconds: Int? = nil,
    startPage: Int? = nil, endPage: Int? = nil, totalPages: Int? = nil, completed: Bool? = nil
  ) {
    self.`chapterId` = `chapterId`
    self.`label` = `label`
    self.`startTimeUtc` = `startTimeUtc`
    self.`endTimeUtc` = `endTimeUtc`
    self.`pagesRead` = `pagesRead`
    self.`durationSeconds` = `durationSeconds`
    self.`startPage` = `startPage`
    self.`endPage` = `endPage`
    self.`totalPages` = `totalPages`
    self.`completed` = `completed`
  }
  func kavitaWireJSON() throws -> String {
    try kavitaObject([
      ("chapterId", try `chapterId`.map { try $0.kavitaWireJSON() }),
      ("label", try `label`.map { try $0.kavitaWireJSON() }),
      ("startTimeUtc", try `startTimeUtc`.map { try $0.kavitaWireJSON() }),
      ("endTimeUtc", try `endTimeUtc`.map { try $0.kavitaWireJSON() }),
      ("pagesRead", try `pagesRead`.map { try $0.kavitaWireJSON() }),
      ("durationSeconds", try `durationSeconds`.map { try $0.kavitaWireJSON() }),
      ("startPage", try `startPage`.map { try $0.kavitaWireJSON() }),
      ("endPage", try `endPage`.map { try $0.kavitaWireJSON() }),
      ("totalPages", try `totalPages`.map { try $0.kavitaWireJSON() }),
      ("completed", try `completed`.map { try $0.kavitaWireJSON() }),
    ])
  }
  public static func == (lhs: Self, rhs: Self) -> Bool {
    lhs.`chapterId` == rhs.`chapterId`
      && lhs.`label`.map(textKey) == rhs.`label`.map(textKey)
      && lhs.`startTimeUtc`.map(textKey) == rhs.`startTimeUtc`.map(textKey)
      && lhs.`endTimeUtc`.map(textKey) == rhs.`endTimeUtc`.map(textKey)
      && lhs.`pagesRead` == rhs.`pagesRead`
      && lhs.`durationSeconds` == rhs.`durationSeconds`
      && lhs.`startPage` == rhs.`startPage`
      && lhs.`endPage` == rhs.`endPage`
      && lhs.`totalPages` == rhs.`totalPages`
      && lhs.`completed` == rhs.`completed`
  }
  public func hash(into hasher: inout Hasher) {
    hasher.combine(self.`chapterId`)
    hasher.combine(self.`label`.map(textKey))
    hasher.combine(self.`startTimeUtc`.map(textKey))
    hasher.combine(self.`endTimeUtc`.map(textKey))
    hasher.combine(self.`pagesRead`)
    hasher.combine(self.`durationSeconds`)
    hasher.combine(self.`startPage`)
    hasher.combine(self.`endPage`)
    hasher.combine(self.`totalPages`)
    hasher.combine(self.`completed`)
  }
}

public struct KavitaFilterV2Dto: Hashable, Sendable, ModelCopying, Codable, KavitaWireValue {
  public var `id`: Int?
  public var `name`: String?
  public var `statements`: [KavitaFilterStatementDto]?
  public var `combination`: Int?
  public var `sortOptions`: KavitaSortOptionsDto?
  public var `limitTo`: Int?
  public init(
    id: Int? = nil, name: String? = nil, statements: [KavitaFilterStatementDto]? = nil,
    combination: Int? = nil, sortOptions: KavitaSortOptionsDto? = nil, limitTo: Int? = nil
  ) {
    self.`id` = `id`
    self.`name` = `name`
    self.`statements` = `statements`
    self.`combination` = `combination`
    self.`sortOptions` = `sortOptions`
    self.`limitTo` = `limitTo`
  }
  func kavitaWireJSON() throws -> String {
    try kavitaObject([
      ("id", try `id`.map { try $0.kavitaWireJSON() }),
      ("name", try `name`.map { try $0.kavitaWireJSON() }),
      ("statements", try `statements`.map { try $0.kavitaWireJSON() }),
      ("combination", try `combination`.map { try $0.kavitaWireJSON() }),
      ("sortOptions", try `sortOptions`.map { try $0.kavitaWireJSON() }),
      ("limitTo", try `limitTo`.map { try $0.kavitaWireJSON() }),
    ])
  }
  public static func == (lhs: Self, rhs: Self) -> Bool {
    lhs.`id` == rhs.`id`
      && lhs.`name`.map(textKey) == rhs.`name`.map(textKey)
      && lhs.`statements` == rhs.`statements`
      && lhs.`combination` == rhs.`combination`
      && lhs.`sortOptions` == rhs.`sortOptions`
      && lhs.`limitTo` == rhs.`limitTo`
  }
  public func hash(into hasher: inout Hasher) {
    hasher.combine(self.`id`)
    hasher.combine(self.`name`.map(textKey))
    hasher.combine(self.`statements`)
    hasher.combine(self.`combination`)
    hasher.combine(self.`sortOptions`)
    hasher.combine(self.`limitTo`)
  }
}

public struct KavitaFilterStatementDto: Hashable, Sendable, ModelCopying, Codable, KavitaWireValue {
  public var `comparison`: Int?
  public var `field`: Int?
  public var `value`: String?
  public init(comparison: Int? = nil, field: Int? = nil, value: String? = nil) {
    self.`comparison` = `comparison`
    self.`field` = `field`
    self.`value` = `value`
  }
  func kavitaWireJSON() throws -> String {
    try kavitaObject([
      ("comparison", try `comparison`.map { try $0.kavitaWireJSON() }),
      ("field", try `field`.map { try $0.kavitaWireJSON() }),
      ("value", try `value`.map { try $0.kavitaWireJSON() }),
    ])
  }
  public static func == (lhs: Self, rhs: Self) -> Bool {
    lhs.`comparison` == rhs.`comparison`
      && lhs.`field` == rhs.`field`
      && lhs.`value`.map(textKey) == rhs.`value`.map(textKey)
  }
  public func hash(into hasher: inout Hasher) {
    hasher.combine(self.`comparison`)
    hasher.combine(self.`field`)
    hasher.combine(self.`value`.map(textKey))
  }
}

public struct KavitaSortOptionsDto: Hashable, Sendable, ModelCopying, Codable, KavitaWireValue {
  public var `sortField`: Int?
  public var `isAscending`: Bool?
  public init(sortField: Int? = nil, isAscending: Bool? = nil) {
    self.`sortField` = `sortField`
    self.`isAscending` = `isAscending`
  }
  func kavitaWireJSON() throws -> String {
    try kavitaObject([
      ("sortField", try `sortField`.map { try $0.kavitaWireJSON() }),
      ("isAscending", try `isAscending`.map { try $0.kavitaWireJSON() }),
    ])
  }
  public static func == (lhs: Self, rhs: Self) -> Bool {
    lhs.`sortField` == rhs.`sortField`
      && lhs.`isAscending` == rhs.`isAscending`
  }
  public func hash(into hasher: inout Hasher) {
    hasher.combine(self.`sortField`)
    hasher.combine(self.`isAscending`)
  }
}

// JSONEncoder does not preserve keyed-container order. Encode each scalar through LenientJson,
// then assemble DTO fields in their Kotlin declaration order (including nested DTOs).
protocol KavitaWireValue: Sendable { func kavitaWireJSON() throws -> String }
func kavitaObject(_ fields: [(String, String?)]) throws -> String {
  "{"
    + (try fields.compactMap { key, value in
      try value.map { try key.kavitaWireJSON() + ":" + $0 }
    }).joined(separator: ",") + "}"
}
func kavitaScalar<T: Encodable>(_ value: T) throws -> String {
  let encoder = LenientJson.encoder()
  encoder.outputFormatting = [.withoutEscapingSlashes]
  return String(decoding: try encoder.encode(value), as: UTF8.self)
}
extension String: KavitaWireValue {
  func kavitaWireJSON() throws -> String { try kavitaScalar(self) }
}
extension Int: KavitaWireValue { func kavitaWireJSON() throws -> String { try kavitaScalar(self) } }
extension Bool: KavitaWireValue {
  func kavitaWireJSON() throws -> String { try kavitaScalar(self) }
}
extension Float: KavitaWireValue {
  func kavitaWireJSON() throws -> String {
    guard isFinite else { throw KavitaError("Non-finite JSON float") }
    // Kotlin's Float serializer retains the decimal point on integral values.
    return String(self)
  }
}
extension Array: KavitaWireValue where Element: KavitaWireValue {
  func kavitaWireJSON() throws -> String {
    "[" + (try map { try $0.kavitaWireJSON() }).joined(separator: ",") + "]"
  }
}
public enum KavitaJsonPrimitive: Hashable, Sendable, Codable, KavitaWireValue {
  case string(String)
  case integer(Int64)
  case number(Double)
  case boolean(Bool)
  case null
  public init(from decoder: any Decoder) throws {
    let c = try decoder.singleValueContainer()
    if c.decodeNil() {
      self = .null
    } else if let s = try? c.decode(String.self) {
      self = .string(s)
    } else if let b = try? c.decode(Bool.self) {
      self = .boolean(b)
    } else if let i = try? c.decode(Int64.self) {
      self = .integer(i)
    } else {
      self = .number(try c.decode(Double.self))
    }
  }
  public func encode(to encoder: any Encoder) throws {
    var c = encoder.singleValueContainer()
    switch self {
    case .string(let s): try c.encode(s)
    case .integer(let i): try c.encode(i)
    case .number(let n): try c.encode(n)
    case .boolean(let b): try c.encode(b)
    case .null: try c.encodeNil()
    }
  }
  var content: String? {
    switch self {
    case .string(let s): s
    case .integer(let i): String(i)
    case .number(let n): String(n)
    case .boolean(let b): String(b)
    case .null: nil
    }
  }
  func kavitaWireJSON() throws -> String { try kavitaScalar(self) }
}

extension KavitaUserDto {
  public func toSession() throws -> KavitaSession {
    guard let token = nonblank(token) else {
      throw KavitaError("Kavita login response did not include an access token.")
    }
    return KavitaSession(
      accessToken: token, refreshToken: nonblank(refreshToken), apiKey: nonblank(apiKey))
  }
}
extension KavitaTokenRequestDto {
  public func toSession(apiKey: String?) throws -> KavitaSession {
    guard let token = nonblank(token) else {
      throw KavitaError("Kavita refresh response did not include an access token.")
    }
    return KavitaSession(
      accessToken: token, refreshToken: nonblank(refreshToken), apiKey: nonblank(apiKey))
  }
}
extension KavitaLibraryDto {
  public func toDomain() -> Library? {
    guard let id else { return nil }
    let content: LibraryContentType
    switch type {
    case 0, 4: content = .BOOKS
    case 1, 2, 3, 5: content = .COMICS
    default: content = .UNKNOWN
    }
    return Library(
      id: SourceType.KAVITA.remoteLibraryId(String(id)), sourceType: .KAVITA,
      title: nonblank(name) ?? "Library \(id)", remoteId: String(id), contentType: content)
  }
}
extension KavitaSeriesDto {
  public func toEntry(baseUrl: String, apiKey: String?) -> KavitaSeriesEntry? {
    guard let id, let libraryId, let format = kavitaFormat(format) else { return nil }
    return KavitaSeriesEntry(
      id: String(id), libraryId: String(libraryId), title: nonblank(name) ?? "Series \(id)",
      format: format, pages: pages.map { max($0, 0) },
      addedAtEpochMillis: toServerEpochMillisOrNull(created),
      lastChapterAddedAtEpochMillis: toServerEpochMillisOrNull(lastChapterAddedUtc),
      coverUrl: kavitaCoverURL(baseUrl, kind: "series", id: String(id), apiKey: apiKey),
      writers: personNames(writers), pencillers: personNames(pencillers),
      publishers: personNames(publishers),
      genres: facetNames(genres), tags: tagNames(tags), languages: languageFacetNames(language),
      pagesRead: pagesRead.map { max($0, 0) }, latestReadDate: nonblank(latestReadDate))
  }
}
extension KavitaGroupedSeriesDto {
  public func toUpdateEntry() -> KavitaSeriesUpdateEntry? {
    guard let seriesId else { return nil }
    return KavitaSeriesUpdateEntry(
      seriesId: String(seriesId), libraryId: libraryId.map(String.init),
      createdAtEpochMillis: toServerEpochMillisOrNull(created),
      chapterId: chapterId.map(String.init),
      volumeId: volumeId.map(String.init), count: count.map { max($0, 0) })
  }
}
extension KavitaSeriesDetailDto {
  public func toCatalogEntries(
    series: KavitaSeriesEntry,
    issueTitleOverridesByChapterId: ModelStringMap<String> = [:],
    supplementalChapterInfoByChapterId: ModelStringMap<KavitaChapterInfoDto> = [:]
  ) -> [KavitaChapterCatalogEntry] {
    let base = nonblank(
      series.coverUrl.flatMap { s in
        s.range(of: "/api/Image/", options: .literal).map { String(s[..<$0.lowerBound]) }
      })
    let key = nonblank(
      series.coverUrl.flatMap { s in
        s.range(of: "apiKey=", options: .literal).map {
          String(s[$0.upperBound...].prefix { $0 != "&" })
        }
      })
    let resolved = resolvedChapters()
    var formats = ModelStringMap<FormatType>()
    for r in resolved {
      if let id = r.chapter.id, let format = r.chapter.resolvedFormat() {
        formats[String(id)] = format
      }
    }
    return distinctBy(
      resolved.compactMap { r in
        guard let id = r.chapter.id else { return nil }
        let extra = supplementalChapterInfoByChapterId[String(id)]
        return r.chapter.toCatalogEntry(
          series: series, volumeName: r.volumeName, baseUrl: base, apiKey: key,
          issueTitleOverride: issueTitleOverridesByChapterId[String(id)]
            ?? extra?.preferredKavitaIssueTitleFallback(volumeName: r.volumeName),
          formatOverride: formats[String(id)] ?? extra?.resolvedFormat(fallback: series.format))
      }
    ) { textKey($0.item.id) }
  }
}
extension KavitaChapterDto {
  public func toCatalogEntry(
    series: KavitaSeriesEntry, volumeName: String?, baseUrl: String?, apiKey: String?,
    issueTitleOverride: String? = nil, formatOverride: FormatType? = nil
  ) -> KavitaChapterCatalogEntry? {
    guard let id else { return nil }
    let count = max(pages ?? 0, 0)
    let issueTitle = issueTitleOverride ?? preferredIssueTitle(volumeName: volumeName)
    func fallback(_ own: [String], _ inherited: [String]) -> [String] {
      own.isEmpty ? inherited : own
    }
    let item = ReadableItem(
      id: SourceType.KAVITA.remoteItemId(String(id)), sourceType: .KAVITA,
      libraryId: SourceType.KAVITA.remoteLibraryId(series.libraryId), remoteId: String(id),
      remoteFileId: volumeId.map(String.init), remoteFileType: series.id,
      title: issueTitle ?? series.title,
      format: formatOverride ?? series.format, pageCount: count > 0 ? count : nil,
      coverUrl: baseUrl.map { kavitaCoverURL($0, kind: "chapter", id: String(id), apiKey: apiKey) }
        ?? series.coverUrl,
      description: summary, addedAtEpochMillis: series.addedAtEpochMillis,
      publishedYear: publishedYearOf(releaseDate),
      comicMetadata: ComicMetadata(
        series: series.title, issueTitle: issueTitle, volume: volumeName,
        issueNumber: kavitaIssueNumber(range: range, number: number, volumeName: volumeName),
        writers: fallback(personNames(writers), series.writers),
        pencillers: fallback(personNames(pencillers), series.pencillers),
        publishers: fallback(personNames(publishers), series.publishers),
        genres: plusDistinct(facetNames(genres), series.genres),
        tags: plusDistinct(tagNames(tags), series.tags),
        languages: fallback(languageFacetNames(language), series.languages),
        locations: personNames(locations)))
    let progress = KavitaProgressDto(pageNum: pagesRead, lastModifiedUtc: lastReadingProgressUtc)
      .toReadingProgress(itemId: item.id, pageCount: count)
    return KavitaChapterCatalogEntry(
      item: item, progress: progress, isExplicitUnreadReset: progress == nil)
  }
  public func preferredIssueTitle(volumeName: String?) -> String? {
    preferredKavitaIssueTitle(explicitTitle: title, volumeName: volumeName)
  }
  func resolvedFormat() -> FormatType? {
    for file in files ?? [] {
      for name in [file.fileName, file.filePath, nil] {
        if let result = readableFormatFromTypeOrExtension(
          type: nil, extension: file.extension, fileName: name)
        {
          return result
        }
      }
    }
    return (files ?? []).compactMap {
      $0.format == 3 ? FormatType.EPUB : $0.format == 4 ? .PDF : nil
    }.first
  }
}
extension KavitaProgressDto {
  public func toReadingProgress(itemId: String, pageCount: Int?) -> ReadingProgress? {
    guard let remotePage = pageNum, remotePage > 0 else { return nil }
    let count = max(pageCount ?? 0, 0)
    let finished = (pageCount ?? 0) > 0 && remotePage >= (pageCount ?? 0)
    let page =
      count <= 0 ? max(remotePage, 0) : finished ? count - 1 : clamped(remotePage, 0, count - 1)
    return ReadingProgress(
      itemId: itemId, locatorType: .PAGE, page: page,
      percent: count <= 0 ? nil : finished ? 1 : clamped(Double(page) / Double(count), 0, 1),
      isFinished: finished, updatedAtEpochMillis: toServerEpochMillisOrNull(lastModifiedUtc))
  }
}
extension KavitaChapterInfoDto {
  public func toProgressUpdate(
    item: ReadableItem, page: Int, isFinished: Bool, updatedAtEpochMillis: Int64
  ) -> KavitaProgressUpdate? {
    guard let chapter = item.remoteId.flatMap(kotlinIntOrNull),
      let volume = volumeId ?? item.remoteFileId.flatMap(kotlinIntOrNull),
      let series = seriesId ?? item.remoteFileType.flatMap(kotlinIntOrNull),
      let library = libraryId ?? kavitaLibraryNumber(item.libraryId)
    else { return nil }
    return KavitaProgressUpdate(
      libraryId: library, seriesId: series, volumeId: volume, chapterId: chapter,
      pageNum: kavitaRemotePage(page, isFinished, max(pages ?? item.pageCount ?? 0, 0)),
      updatedAtEpochMillis: updatedAtEpochMillis)
  }
  public func resolvedFormat(fallback: FormatType? = nil) -> FormatType? {
    for dimension in pageDimensions ?? [] {
      if let name = dimension.fileName,
        let dot = name.range(of: ".", options: [.literal, .backwards]),
        let format = toReadableFormatTypeOrNull(String(name[dot.upperBound...]))
      {
        return format
      }
    }
    return kavitaFormat(seriesFormat) ?? fallback
  }
}
extension ReadableItem {
  public func toKavitaProgressUpdate(page: Int, isFinished: Bool, updatedAtEpochMillis: Int64)
    -> KavitaProgressUpdate?
  {
    guard let chapter = remoteId.flatMap(kotlinIntOrNull),
      let volume = remoteFileId.flatMap(kotlinIntOrNull),
      let series = remoteFileType.flatMap(kotlinIntOrNull),
      let library = kavitaLibraryNumber(libraryId)
    else { return nil }
    let count = max(pageCount ?? 0, 0)
    if isFinished && count <= 0 { return nil }
    return KavitaProgressUpdate(
      libraryId: library, seriesId: series, volumeId: volume, chapterId: chapter,
      pageNum: kavitaRemotePage(page, isFinished, count), updatedAtEpochMillis: updatedAtEpochMillis
    )
  }
}
private func kavitaLibraryNumber(_ id: String) -> Int? {
  guard let colon = id.range(of: ":", options: [.literal, .backwards]) else { return nil }
  return kotlinIntOrNull(String(id[colon.upperBound...]))
}
private func kavitaRemotePage(_ page: Int, _ finished: Bool, _ count: Int) -> Int {
  finished && count > 0 ? count : count > 0 ? clamped(page, 0, count - 1) : max(page, 0)
}
private func kavitaFormat(_ value: Int?) -> FormatType? {
  switch value {
  case 0, 1: .CBZ
  case 3: .EPUB
  case 4: .PDF
  default: nil
  }
}
func kavitaBaseURL(_ url: String) -> String {
  String(url.reversed().drop(while: { $0 == "/" }).reversed())
}
private func kavitaCoverURL(_ base: String, kind: String, id: String, apiKey: String?) -> String {
  kavitaBaseURL(base) + "/api/Image/\(kind)-cover?\(kind)Id=\(id)"
    + (nonblank(apiKey).map { "&apiKey=" + $0 } ?? "")
}
func languageFacetNames(_ value: String?) -> [String] {
  nonblank(value.map(trimmed)).map { [$0] } ?? []
}
func personNames(_ values: [KavitaPersonDto]?) -> [String] {
  normalizedNames((values ?? []).map(\.name))
}
func facetNames(_ values: [KavitaGenreTagDto]?) -> [String] {
  normalizedNames((values ?? []).map(\.title))
}
func tagNames(_ values: [KavitaTagDto]?) -> [String] {
  normalizedNames((values ?? []).map(\.title))
}
private func normalizedNames(_ names: [String?]) -> [String] {
  plusDistinct(names.compactMap { nonblank($0.map(trimmed)) }, [])
}
