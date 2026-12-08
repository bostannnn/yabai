import CoreModel
import GRDB

public struct LibraryEntity: Hashable, Sendable, Codable, FetchableRecord, PersistableRecord,
  ModelCopying
{
  public static let databaseTableName = "libraries"
  public var id: String
  public var sourceType: String
  public var title: String
  public var remoteId: String?
  public var contentType: String

  public init(
    id: String,
    sourceType: String,
    title: String,
    remoteId: String?,
    contentType: String
  ) {
    self.id = id
    self.sourceType = sourceType
    self.title = title
    self.remoteId = remoteId
    self.contentType = contentType
  }

  public static func == (lhs: Self, rhs: Self) -> Bool {
    textKey(lhs.id) == textKey(rhs.id)
      && textKey(lhs.sourceType) == textKey(rhs.sourceType)
      && textKey(lhs.title) == textKey(rhs.title)
      && lhs.remoteId.map(textKey) == rhs.remoteId.map(textKey)
      && textKey(lhs.contentType) == textKey(rhs.contentType)
  }
  public func hash(into hasher: inout Hasher) {
    hasher.combine(textKey(id))
    hasher.combine(textKey(sourceType))
    hasher.combine(textKey(title))
    hasher.combine(remoteId.map(textKey))
    hasher.combine(textKey(contentType))
  }
}

public struct RemoteLibraryCacheEntity: Hashable, Sendable, Codable, FetchableRecord,
  PersistableRecord, ModelCopying
{
  public static let databaseTableName = "remote_library_cache_entries"
  public var sourceType: String
  public var baseUrl: String
  public var username: String
  public var libraryId: String
  public var title: String
  public var remoteId: String?
  public var contentType: String

  public init(
    sourceType: String,
    baseUrl: String,
    username: String,
    libraryId: String,
    title: String,
    remoteId: String?,
    contentType: String
  ) {
    self.sourceType = sourceType
    self.baseUrl = baseUrl
    self.username = username
    self.libraryId = libraryId
    self.title = title
    self.remoteId = remoteId
    self.contentType = contentType
  }

  public static func == (lhs: Self, rhs: Self) -> Bool {
    textKey(lhs.sourceType) == textKey(rhs.sourceType)
      && textKey(lhs.baseUrl) == textKey(rhs.baseUrl)
      && textKey(lhs.username) == textKey(rhs.username)
      && textKey(lhs.libraryId) == textKey(rhs.libraryId)
      && textKey(lhs.title) == textKey(rhs.title)
      && lhs.remoteId.map(textKey) == rhs.remoteId.map(textKey)
      && textKey(lhs.contentType) == textKey(rhs.contentType)
  }
  public func hash(into hasher: inout Hasher) {
    hasher.combine(textKey(sourceType))
    hasher.combine(textKey(baseUrl))
    hasher.combine(textKey(username))
    hasher.combine(textKey(libraryId))
    hasher.combine(textKey(title))
    hasher.combine(remoteId.map(textKey))
    hasher.combine(textKey(contentType))
  }
}

public struct RemoteCatalogSyncGroupEntity: Hashable, Sendable, Codable, FetchableRecord,
  PersistableRecord, ModelCopying
{
  public static let databaseTableName = "remote_catalog_sync_groups"
  public var sourceType: String
  public var groupId: String
  public var libraryId: String?
  public var fingerprint: String
  public var updatedAtEpochMillis: Int64

  public init(
    sourceType: String,
    groupId: String,
    libraryId: String?,
    fingerprint: String,
    updatedAtEpochMillis: Int64
  ) {
    self.sourceType = sourceType
    self.groupId = groupId
    self.libraryId = libraryId
    self.fingerprint = fingerprint
    self.updatedAtEpochMillis = updatedAtEpochMillis
  }

  public static func == (lhs: Self, rhs: Self) -> Bool {
    textKey(lhs.sourceType) == textKey(rhs.sourceType)
      && textKey(lhs.groupId) == textKey(rhs.groupId)
      && lhs.libraryId.map(textKey) == rhs.libraryId.map(textKey)
      && textKey(lhs.fingerprint) == textKey(rhs.fingerprint)
      && lhs.updatedAtEpochMillis == rhs.updatedAtEpochMillis
  }
  public func hash(into hasher: inout Hasher) {
    hasher.combine(textKey(sourceType))
    hasher.combine(textKey(groupId))
    hasher.combine(libraryId.map(textKey))
    hasher.combine(textKey(fingerprint))
    hasher.combine(updatedAtEpochMillis)
  }
}

public struct ReadableItemEntity: Hashable, Sendable, Codable, FetchableRecord, PersistableRecord,
  ModelCopying
{
  public static let databaseTableName = "readable_items"
  public var id: String
  public var sourceType: String
  public var libraryId: String
  public var remoteId: String?
  public var isLocalImport: Bool
  public var remoteFileId: String?
  public var remoteFileType: String?
  public var title: String
  public var format: String
  public var kind: String
  public var pageCount: Int?
  public var coverUrl: String?
  public var seriesCoverUrl: String?
  public var description: String?
  public var addedAtEpochMillis: Int64?
  public var publishedYear: Int?
  public var bookAuthor: String?
  public var bookAuthorsJson: String?
  public var bookSeriesName: String?
  public var bookPublishersJson: String?
  public var bookGenresJson: String?
  public var bookTagsJson: String?
  public var bookLanguagesJson: String?
  public var bookMoodsJson: String?
  public var comicSeries: String?
  public var comicIssueTitle: String?
  public var comicVolume: String?
  public var comicIssueNumber: String?
  public var comicWritersJson: String?
  public var comicPencillersJson: String?
  public var comicPublishersJson: String?
  public var comicGenresJson: String?
  public var comicTagsJson: String?
  public var comicLanguagesJson: String?
  public var comicLocationsJson: String?
  public var updatedAtEpochMillis: Int64

  public init(
    id: String,
    sourceType: String,
    libraryId: String,
    remoteId: String?,
    isLocalImport: Bool,
    remoteFileId: String?,
    remoteFileType: String?,
    title: String,
    format: String,
    kind: String,
    pageCount: Int?,
    coverUrl: String?,
    seriesCoverUrl: String? = nil,
    description: String?,
    addedAtEpochMillis: Int64?,
    publishedYear: Int? = nil,
    bookAuthor: String?,
    bookAuthorsJson: String?,
    bookSeriesName: String?,
    bookPublishersJson: String?,
    bookGenresJson: String?,
    bookTagsJson: String?,
    bookLanguagesJson: String?,
    bookMoodsJson: String? = nil,
    comicSeries: String?,
    comicIssueTitle: String?,
    comicVolume: String?,
    comicIssueNumber: String?,
    comicWritersJson: String? = nil,
    comicPencillersJson: String? = nil,
    comicPublishersJson: String?,
    comicGenresJson: String?,
    comicTagsJson: String?,
    comicLanguagesJson: String?,
    comicLocationsJson: String? = nil,
    updatedAtEpochMillis: Int64
  ) {
    self.id = id
    self.sourceType = sourceType
    self.libraryId = libraryId
    self.remoteId = remoteId
    self.isLocalImport = isLocalImport
    self.remoteFileId = remoteFileId
    self.remoteFileType = remoteFileType
    self.title = title
    self.format = format
    self.kind = kind
    self.pageCount = pageCount
    self.coverUrl = coverUrl
    self.seriesCoverUrl = seriesCoverUrl
    self.description = description
    self.addedAtEpochMillis = addedAtEpochMillis
    self.publishedYear = publishedYear
    self.bookAuthor = bookAuthor
    self.bookAuthorsJson = bookAuthorsJson
    self.bookSeriesName = bookSeriesName
    self.bookPublishersJson = bookPublishersJson
    self.bookGenresJson = bookGenresJson
    self.bookTagsJson = bookTagsJson
    self.bookLanguagesJson = bookLanguagesJson
    self.bookMoodsJson = bookMoodsJson
    self.comicSeries = comicSeries
    self.comicIssueTitle = comicIssueTitle
    self.comicVolume = comicVolume
    self.comicIssueNumber = comicIssueNumber
    self.comicWritersJson = comicWritersJson
    self.comicPencillersJson = comicPencillersJson
    self.comicPublishersJson = comicPublishersJson
    self.comicGenresJson = comicGenresJson
    self.comicTagsJson = comicTagsJson
    self.comicLanguagesJson = comicLanguagesJson
    self.comicLocationsJson = comicLocationsJson
    self.updatedAtEpochMillis = updatedAtEpochMillis
  }

  public static func == (lhs: Self, rhs: Self) -> Bool {
    textKey(lhs.id) == textKey(rhs.id)
      && textKey(lhs.sourceType) == textKey(rhs.sourceType)
      && textKey(lhs.libraryId) == textKey(rhs.libraryId)
      && lhs.remoteId.map(textKey) == rhs.remoteId.map(textKey)
      && lhs.isLocalImport == rhs.isLocalImport
      && lhs.remoteFileId.map(textKey) == rhs.remoteFileId.map(textKey)
      && lhs.remoteFileType.map(textKey) == rhs.remoteFileType.map(textKey)
      && textKey(lhs.title) == textKey(rhs.title)
      && textKey(lhs.format) == textKey(rhs.format)
      && textKey(lhs.kind) == textKey(rhs.kind)
      && lhs.pageCount == rhs.pageCount
      && lhs.coverUrl.map(textKey) == rhs.coverUrl.map(textKey)
      && lhs.seriesCoverUrl.map(textKey) == rhs.seriesCoverUrl.map(textKey)
      && lhs.description.map(textKey) == rhs.description.map(textKey)
      && lhs.addedAtEpochMillis == rhs.addedAtEpochMillis
      && lhs.publishedYear == rhs.publishedYear
      && lhs.bookAuthor.map(textKey) == rhs.bookAuthor.map(textKey)
      && lhs.bookAuthorsJson.map(textKey) == rhs.bookAuthorsJson.map(textKey)
      && lhs.bookSeriesName.map(textKey) == rhs.bookSeriesName.map(textKey)
      && lhs.bookPublishersJson.map(textKey) == rhs.bookPublishersJson.map(textKey)
      && lhs.bookGenresJson.map(textKey) == rhs.bookGenresJson.map(textKey)
      && lhs.bookTagsJson.map(textKey) == rhs.bookTagsJson.map(textKey)
      && lhs.bookLanguagesJson.map(textKey) == rhs.bookLanguagesJson.map(textKey)
      && lhs.bookMoodsJson.map(textKey) == rhs.bookMoodsJson.map(textKey)
      && lhs.comicSeries.map(textKey) == rhs.comicSeries.map(textKey)
      && lhs.comicIssueTitle.map(textKey) == rhs.comicIssueTitle.map(textKey)
      && lhs.comicVolume.map(textKey) == rhs.comicVolume.map(textKey)
      && lhs.comicIssueNumber.map(textKey) == rhs.comicIssueNumber.map(textKey)
      && lhs.comicWritersJson.map(textKey) == rhs.comicWritersJson.map(textKey)
      && lhs.comicPencillersJson.map(textKey) == rhs.comicPencillersJson.map(textKey)
      && lhs.comicPublishersJson.map(textKey) == rhs.comicPublishersJson.map(textKey)
      && lhs.comicGenresJson.map(textKey) == rhs.comicGenresJson.map(textKey)
      && lhs.comicTagsJson.map(textKey) == rhs.comicTagsJson.map(textKey)
      && lhs.comicLanguagesJson.map(textKey) == rhs.comicLanguagesJson.map(textKey)
      && lhs.comicLocationsJson.map(textKey) == rhs.comicLocationsJson.map(textKey)
      && lhs.updatedAtEpochMillis == rhs.updatedAtEpochMillis
  }
  public func hash(into hasher: inout Hasher) {
    hasher.combine(textKey(id))
    hasher.combine(textKey(sourceType))
    hasher.combine(textKey(libraryId))
    hasher.combine(remoteId.map(textKey))
    hasher.combine(isLocalImport)
    hasher.combine(remoteFileId.map(textKey))
    hasher.combine(remoteFileType.map(textKey))
    hasher.combine(textKey(title))
    hasher.combine(textKey(format))
    hasher.combine(textKey(kind))
    hasher.combine(pageCount)
    hasher.combine(coverUrl.map(textKey))
    hasher.combine(seriesCoverUrl.map(textKey))
    hasher.combine(description.map(textKey))
    hasher.combine(addedAtEpochMillis)
    hasher.combine(publishedYear)
    hasher.combine(bookAuthor.map(textKey))
    hasher.combine(bookAuthorsJson.map(textKey))
    hasher.combine(bookSeriesName.map(textKey))
    hasher.combine(bookPublishersJson.map(textKey))
    hasher.combine(bookGenresJson.map(textKey))
    hasher.combine(bookTagsJson.map(textKey))
    hasher.combine(bookLanguagesJson.map(textKey))
    hasher.combine(bookMoodsJson.map(textKey))
    hasher.combine(comicSeries.map(textKey))
    hasher.combine(comicIssueTitle.map(textKey))
    hasher.combine(comicVolume.map(textKey))
    hasher.combine(comicIssueNumber.map(textKey))
    hasher.combine(comicWritersJson.map(textKey))
    hasher.combine(comicPencillersJson.map(textKey))
    hasher.combine(comicPublishersJson.map(textKey))
    hasher.combine(comicGenresJson.map(textKey))
    hasher.combine(comicTagsJson.map(textKey))
    hasher.combine(comicLanguagesJson.map(textKey))
    hasher.combine(comicLocationsJson.map(textKey))
    hasher.combine(updatedAtEpochMillis)
  }
}

public struct ReadableItemLibraryEntity: Hashable, Sendable, Codable, FetchableRecord, ModelCopying
{
  public var id: String
  public var sourceType: String
  public var libraryId: String
  public var remoteId: String?
  public var isLocalImport: Bool
  public var remoteFileId: String?
  public var remoteFileType: String?
  public var title: String
  public var format: String
  public var kind: String
  public var pageCount: Int?
  public var coverUrl: String?
  public var seriesCoverUrl: String?
  public var description: String?
  public var addedAtEpochMillis: Int64?
  public var publishedYear: Int?
  public var bookAuthor: String?
  public var bookAuthorsJson: String?
  public var bookSeriesName: String?
  public var bookPublishersJson: String?
  public var bookGenresJson: String?
  public var bookTagsJson: String?
  public var bookLanguagesJson: String?
  public var bookMoodsJson: String?
  public var comicSeries: String?
  public var comicIssueTitle: String?
  public var comicVolume: String?
  public var comicIssueNumber: String?
  public var comicWritersJson: String?
  public var comicPencillersJson: String?
  public var comicPublishersJson: String?
  public var comicGenresJson: String?
  public var comicTagsJson: String?
  public var comicLanguagesJson: String?
  public var comicLocationsJson: String?

  public init(
    id: String,
    sourceType: String,
    libraryId: String,
    remoteId: String?,
    isLocalImport: Bool,
    remoteFileId: String?,
    remoteFileType: String?,
    title: String,
    format: String,
    kind: String,
    pageCount: Int?,
    coverUrl: String?,
    seriesCoverUrl: String? = nil,
    description: String?,
    addedAtEpochMillis: Int64?,
    publishedYear: Int? = nil,
    bookAuthor: String?,
    bookAuthorsJson: String?,
    bookSeriesName: String?,
    bookPublishersJson: String?,
    bookGenresJson: String?,
    bookTagsJson: String?,
    bookLanguagesJson: String?,
    bookMoodsJson: String? = nil,
    comicSeries: String?,
    comicIssueTitle: String?,
    comicVolume: String?,
    comicIssueNumber: String?,
    comicWritersJson: String? = nil,
    comicPencillersJson: String? = nil,
    comicPublishersJson: String?,
    comicGenresJson: String?,
    comicTagsJson: String?,
    comicLanguagesJson: String?,
    comicLocationsJson: String? = nil
  ) {
    self.id = id
    self.sourceType = sourceType
    self.libraryId = libraryId
    self.remoteId = remoteId
    self.isLocalImport = isLocalImport
    self.remoteFileId = remoteFileId
    self.remoteFileType = remoteFileType
    self.title = title
    self.format = format
    self.kind = kind
    self.pageCount = pageCount
    self.coverUrl = coverUrl
    self.seriesCoverUrl = seriesCoverUrl
    self.description = description
    self.addedAtEpochMillis = addedAtEpochMillis
    self.publishedYear = publishedYear
    self.bookAuthor = bookAuthor
    self.bookAuthorsJson = bookAuthorsJson
    self.bookSeriesName = bookSeriesName
    self.bookPublishersJson = bookPublishersJson
    self.bookGenresJson = bookGenresJson
    self.bookTagsJson = bookTagsJson
    self.bookLanguagesJson = bookLanguagesJson
    self.bookMoodsJson = bookMoodsJson
    self.comicSeries = comicSeries
    self.comicIssueTitle = comicIssueTitle
    self.comicVolume = comicVolume
    self.comicIssueNumber = comicIssueNumber
    self.comicWritersJson = comicWritersJson
    self.comicPencillersJson = comicPencillersJson
    self.comicPublishersJson = comicPublishersJson
    self.comicGenresJson = comicGenresJson
    self.comicTagsJson = comicTagsJson
    self.comicLanguagesJson = comicLanguagesJson
    self.comicLocationsJson = comicLocationsJson
  }

  public static func == (lhs: Self, rhs: Self) -> Bool {
    textKey(lhs.id) == textKey(rhs.id)
      && textKey(lhs.sourceType) == textKey(rhs.sourceType)
      && textKey(lhs.libraryId) == textKey(rhs.libraryId)
      && lhs.remoteId.map(textKey) == rhs.remoteId.map(textKey)
      && lhs.isLocalImport == rhs.isLocalImport
      && lhs.remoteFileId.map(textKey) == rhs.remoteFileId.map(textKey)
      && lhs.remoteFileType.map(textKey) == rhs.remoteFileType.map(textKey)
      && textKey(lhs.title) == textKey(rhs.title)
      && textKey(lhs.format) == textKey(rhs.format)
      && textKey(lhs.kind) == textKey(rhs.kind)
      && lhs.pageCount == rhs.pageCount
      && lhs.coverUrl.map(textKey) == rhs.coverUrl.map(textKey)
      && lhs.seriesCoverUrl.map(textKey) == rhs.seriesCoverUrl.map(textKey)
      && lhs.description.map(textKey) == rhs.description.map(textKey)
      && lhs.addedAtEpochMillis == rhs.addedAtEpochMillis
      && lhs.publishedYear == rhs.publishedYear
      && lhs.bookAuthor.map(textKey) == rhs.bookAuthor.map(textKey)
      && lhs.bookAuthorsJson.map(textKey) == rhs.bookAuthorsJson.map(textKey)
      && lhs.bookSeriesName.map(textKey) == rhs.bookSeriesName.map(textKey)
      && lhs.bookPublishersJson.map(textKey) == rhs.bookPublishersJson.map(textKey)
      && lhs.bookGenresJson.map(textKey) == rhs.bookGenresJson.map(textKey)
      && lhs.bookTagsJson.map(textKey) == rhs.bookTagsJson.map(textKey)
      && lhs.bookLanguagesJson.map(textKey) == rhs.bookLanguagesJson.map(textKey)
      && lhs.bookMoodsJson.map(textKey) == rhs.bookMoodsJson.map(textKey)
      && lhs.comicSeries.map(textKey) == rhs.comicSeries.map(textKey)
      && lhs.comicIssueTitle.map(textKey) == rhs.comicIssueTitle.map(textKey)
      && lhs.comicVolume.map(textKey) == rhs.comicVolume.map(textKey)
      && lhs.comicIssueNumber.map(textKey) == rhs.comicIssueNumber.map(textKey)
      && lhs.comicWritersJson.map(textKey) == rhs.comicWritersJson.map(textKey)
      && lhs.comicPencillersJson.map(textKey) == rhs.comicPencillersJson.map(textKey)
      && lhs.comicPublishersJson.map(textKey) == rhs.comicPublishersJson.map(textKey)
      && lhs.comicGenresJson.map(textKey) == rhs.comicGenresJson.map(textKey)
      && lhs.comicTagsJson.map(textKey) == rhs.comicTagsJson.map(textKey)
      && lhs.comicLanguagesJson.map(textKey) == rhs.comicLanguagesJson.map(textKey)
      && lhs.comicLocationsJson.map(textKey) == rhs.comicLocationsJson.map(textKey)
  }
  public func hash(into hasher: inout Hasher) {
    hasher.combine(textKey(id))
    hasher.combine(textKey(sourceType))
    hasher.combine(textKey(libraryId))
    hasher.combine(remoteId.map(textKey))
    hasher.combine(isLocalImport)
    hasher.combine(remoteFileId.map(textKey))
    hasher.combine(remoteFileType.map(textKey))
    hasher.combine(textKey(title))
    hasher.combine(textKey(format))
    hasher.combine(textKey(kind))
    hasher.combine(pageCount)
    hasher.combine(coverUrl.map(textKey))
    hasher.combine(seriesCoverUrl.map(textKey))
    hasher.combine(description.map(textKey))
    hasher.combine(addedAtEpochMillis)
    hasher.combine(publishedYear)
    hasher.combine(bookAuthor.map(textKey))
    hasher.combine(bookAuthorsJson.map(textKey))
    hasher.combine(bookSeriesName.map(textKey))
    hasher.combine(bookPublishersJson.map(textKey))
    hasher.combine(bookGenresJson.map(textKey))
    hasher.combine(bookTagsJson.map(textKey))
    hasher.combine(bookLanguagesJson.map(textKey))
    hasher.combine(bookMoodsJson.map(textKey))
    hasher.combine(comicSeries.map(textKey))
    hasher.combine(comicIssueTitle.map(textKey))
    hasher.combine(comicVolume.map(textKey))
    hasher.combine(comicIssueNumber.map(textKey))
    hasher.combine(comicWritersJson.map(textKey))
    hasher.combine(comicPencillersJson.map(textKey))
    hasher.combine(comicPublishersJson.map(textKey))
    hasher.combine(comicGenresJson.map(textKey))
    hasher.combine(comicTagsJson.map(textKey))
    hasher.combine(comicLanguagesJson.map(textKey))
    hasher.combine(comicLocationsJson.map(textKey))
  }
}

public struct ItemDetailsEntity: Hashable, Sendable, Codable, FetchableRecord, PersistableRecord,
  ModelCopying
{
  public static let databaseTableName = "item_details"
  public var itemId: String
  public var description: String?
  public var updatedAtEpochMillis: Int64

  public init(
    itemId: String,
    description: String?,
    updatedAtEpochMillis: Int64
  ) {
    self.itemId = itemId
    self.description = description
    self.updatedAtEpochMillis = updatedAtEpochMillis
  }

  public static func == (lhs: Self, rhs: Self) -> Bool {
    textKey(lhs.itemId) == textKey(rhs.itemId)
      && lhs.description.map(textKey) == rhs.description.map(textKey)
      && lhs.updatedAtEpochMillis == rhs.updatedAtEpochMillis
  }
  public func hash(into hasher: inout Hasher) {
    hasher.combine(textKey(itemId))
    hasher.combine(description.map(textKey))
    hasher.combine(updatedAtEpochMillis)
  }
}

public struct LibraryMemberBadgeProjection: Hashable, Sendable, Codable, FetchableRecord,
  ModelCopying
{
  public var id: String
  public var sourceType: String
  public var libraryId: String
  public var remoteId: String?
  public var remoteFileId: String?
  public var remoteFileType: String?
  public var comicSeries: String?
  public var title: String
  public var format: String
  public var kind: String
  public var pageCount: Int?

  public init(
    id: String,
    sourceType: String,
    libraryId: String,
    remoteId: String?,
    remoteFileId: String?,
    remoteFileType: String?,
    comicSeries: String?,
    title: String,
    format: String,
    kind: String,
    pageCount: Int?
  ) {
    self.id = id
    self.sourceType = sourceType
    self.libraryId = libraryId
    self.remoteId = remoteId
    self.remoteFileId = remoteFileId
    self.remoteFileType = remoteFileType
    self.comicSeries = comicSeries
    self.title = title
    self.format = format
    self.kind = kind
    self.pageCount = pageCount
  }

  public static func == (lhs: Self, rhs: Self) -> Bool {
    textKey(lhs.id) == textKey(rhs.id)
      && textKey(lhs.sourceType) == textKey(rhs.sourceType)
      && textKey(lhs.libraryId) == textKey(rhs.libraryId)
      && lhs.remoteId.map(textKey) == rhs.remoteId.map(textKey)
      && lhs.remoteFileId.map(textKey) == rhs.remoteFileId.map(textKey)
      && lhs.remoteFileType.map(textKey) == rhs.remoteFileType.map(textKey)
      && lhs.comicSeries.map(textKey) == rhs.comicSeries.map(textKey)
      && textKey(lhs.title) == textKey(rhs.title)
      && textKey(lhs.format) == textKey(rhs.format)
      && textKey(lhs.kind) == textKey(rhs.kind)
      && lhs.pageCount == rhs.pageCount
  }
  public func hash(into hasher: inout Hasher) {
    hasher.combine(textKey(id))
    hasher.combine(textKey(sourceType))
    hasher.combine(textKey(libraryId))
    hasher.combine(remoteId.map(textKey))
    hasher.combine(remoteFileId.map(textKey))
    hasher.combine(remoteFileType.map(textKey))
    hasher.combine(comicSeries.map(textKey))
    hasher.combine(textKey(title))
    hasher.combine(textKey(format))
    hasher.combine(textKey(kind))
    hasher.combine(pageCount)
  }
}

public struct LibraryGridRootEntity: Hashable, Sendable, Codable, FetchableRecord,
  PersistableRecord, ModelCopying
{
  public static let databaseTableName = "library_grid_roots"
  public var id: String
  public var sourceType: String
  public var libraryId: String
  public var remoteId: String?
  public var isLocalImport: Bool
  public var remoteFileId: String?
  public var remoteFileType: String?
  public var title: String
  public var format: String
  public var kind: String
  public var pageCount: Int?
  public var coverUrl: String?
  public var seriesCoverUrl: String?
  public var description: String?
  public var addedAtEpochMillis: Int64?
  public var issueCount: Int?
  public var bookAuthor: String?
  public var bookAuthorsJson: String?
  public var bookSeriesName: String?
  public var bookPublishersJson: String?
  public var bookGenresJson: String?
  public var bookTagsJson: String?
  public var bookLanguagesJson: String?
  public var comicSeries: String?
  public var comicIssueTitle: String?
  public var comicVolume: String?
  public var comicIssueNumber: String?
  public var comicWritersJson: String?
  public var comicPencillersJson: String?
  public var comicPublishersJson: String?
  public var comicGenresJson: String?
  public var comicTagsJson: String?
  public var comicLanguagesJson: String?
  public var sortTitleKey: String?
  public var sortAuthorKey: String?
  public var sortSeriesKey: String?

  public init(
    id: String,
    sourceType: String,
    libraryId: String,
    remoteId: String?,
    isLocalImport: Bool,
    remoteFileId: String?,
    remoteFileType: String?,
    title: String,
    format: String,
    kind: String,
    pageCount: Int?,
    coverUrl: String?,
    seriesCoverUrl: String?,
    description: String?,
    addedAtEpochMillis: Int64?,
    issueCount: Int?,
    bookAuthor: String?,
    bookAuthorsJson: String?,
    bookSeriesName: String?,
    bookPublishersJson: String?,
    bookGenresJson: String?,
    bookTagsJson: String?,
    bookLanguagesJson: String?,
    comicSeries: String?,
    comicIssueTitle: String?,
    comicVolume: String?,
    comicIssueNumber: String?,
    comicWritersJson: String?,
    comicPencillersJson: String?,
    comicPublishersJson: String?,
    comicGenresJson: String?,
    comicTagsJson: String?,
    comicLanguagesJson: String?,
    sortTitleKey: String? = nil,
    sortAuthorKey: String? = nil,
    sortSeriesKey: String? = nil
  ) {
    self.id = id
    self.sourceType = sourceType
    self.libraryId = libraryId
    self.remoteId = remoteId
    self.isLocalImport = isLocalImport
    self.remoteFileId = remoteFileId
    self.remoteFileType = remoteFileType
    self.title = title
    self.format = format
    self.kind = kind
    self.pageCount = pageCount
    self.coverUrl = coverUrl
    self.seriesCoverUrl = seriesCoverUrl
    self.description = description
    self.addedAtEpochMillis = addedAtEpochMillis
    self.issueCount = issueCount
    self.bookAuthor = bookAuthor
    self.bookAuthorsJson = bookAuthorsJson
    self.bookSeriesName = bookSeriesName
    self.bookPublishersJson = bookPublishersJson
    self.bookGenresJson = bookGenresJson
    self.bookTagsJson = bookTagsJson
    self.bookLanguagesJson = bookLanguagesJson
    self.comicSeries = comicSeries
    self.comicIssueTitle = comicIssueTitle
    self.comicVolume = comicVolume
    self.comicIssueNumber = comicIssueNumber
    self.comicWritersJson = comicWritersJson
    self.comicPencillersJson = comicPencillersJson
    self.comicPublishersJson = comicPublishersJson
    self.comicGenresJson = comicGenresJson
    self.comicTagsJson = comicTagsJson
    self.comicLanguagesJson = comicLanguagesJson
    self.sortTitleKey = sortTitleKey
    self.sortAuthorKey = sortAuthorKey
    self.sortSeriesKey = sortSeriesKey
  }

  public static func == (lhs: Self, rhs: Self) -> Bool {
    textKey(lhs.id) == textKey(rhs.id)
      && textKey(lhs.sourceType) == textKey(rhs.sourceType)
      && textKey(lhs.libraryId) == textKey(rhs.libraryId)
      && lhs.remoteId.map(textKey) == rhs.remoteId.map(textKey)
      && lhs.isLocalImport == rhs.isLocalImport
      && lhs.remoteFileId.map(textKey) == rhs.remoteFileId.map(textKey)
      && lhs.remoteFileType.map(textKey) == rhs.remoteFileType.map(textKey)
      && textKey(lhs.title) == textKey(rhs.title)
      && textKey(lhs.format) == textKey(rhs.format)
      && textKey(lhs.kind) == textKey(rhs.kind)
      && lhs.pageCount == rhs.pageCount
      && lhs.coverUrl.map(textKey) == rhs.coverUrl.map(textKey)
      && lhs.seriesCoverUrl.map(textKey) == rhs.seriesCoverUrl.map(textKey)
      && lhs.description.map(textKey) == rhs.description.map(textKey)
      && lhs.addedAtEpochMillis == rhs.addedAtEpochMillis
      && lhs.issueCount == rhs.issueCount
      && lhs.bookAuthor.map(textKey) == rhs.bookAuthor.map(textKey)
      && lhs.bookAuthorsJson.map(textKey) == rhs.bookAuthorsJson.map(textKey)
      && lhs.bookSeriesName.map(textKey) == rhs.bookSeriesName.map(textKey)
      && lhs.bookPublishersJson.map(textKey) == rhs.bookPublishersJson.map(textKey)
      && lhs.bookGenresJson.map(textKey) == rhs.bookGenresJson.map(textKey)
      && lhs.bookTagsJson.map(textKey) == rhs.bookTagsJson.map(textKey)
      && lhs.bookLanguagesJson.map(textKey) == rhs.bookLanguagesJson.map(textKey)
      && lhs.comicSeries.map(textKey) == rhs.comicSeries.map(textKey)
      && lhs.comicIssueTitle.map(textKey) == rhs.comicIssueTitle.map(textKey)
      && lhs.comicVolume.map(textKey) == rhs.comicVolume.map(textKey)
      && lhs.comicIssueNumber.map(textKey) == rhs.comicIssueNumber.map(textKey)
      && lhs.comicWritersJson.map(textKey) == rhs.comicWritersJson.map(textKey)
      && lhs.comicPencillersJson.map(textKey) == rhs.comicPencillersJson.map(textKey)
      && lhs.comicPublishersJson.map(textKey) == rhs.comicPublishersJson.map(textKey)
      && lhs.comicGenresJson.map(textKey) == rhs.comicGenresJson.map(textKey)
      && lhs.comicTagsJson.map(textKey) == rhs.comicTagsJson.map(textKey)
      && lhs.comicLanguagesJson.map(textKey) == rhs.comicLanguagesJson.map(textKey)
      && lhs.sortTitleKey.map(textKey) == rhs.sortTitleKey.map(textKey)
      && lhs.sortAuthorKey.map(textKey) == rhs.sortAuthorKey.map(textKey)
      && lhs.sortSeriesKey.map(textKey) == rhs.sortSeriesKey.map(textKey)
  }
  public func hash(into hasher: inout Hasher) {
    hasher.combine(textKey(id))
    hasher.combine(textKey(sourceType))
    hasher.combine(textKey(libraryId))
    hasher.combine(remoteId.map(textKey))
    hasher.combine(isLocalImport)
    hasher.combine(remoteFileId.map(textKey))
    hasher.combine(remoteFileType.map(textKey))
    hasher.combine(textKey(title))
    hasher.combine(textKey(format))
    hasher.combine(textKey(kind))
    hasher.combine(pageCount)
    hasher.combine(coverUrl.map(textKey))
    hasher.combine(seriesCoverUrl.map(textKey))
    hasher.combine(description.map(textKey))
    hasher.combine(addedAtEpochMillis)
    hasher.combine(issueCount)
    hasher.combine(bookAuthor.map(textKey))
    hasher.combine(bookAuthorsJson.map(textKey))
    hasher.combine(bookSeriesName.map(textKey))
    hasher.combine(bookPublishersJson.map(textKey))
    hasher.combine(bookGenresJson.map(textKey))
    hasher.combine(bookTagsJson.map(textKey))
    hasher.combine(bookLanguagesJson.map(textKey))
    hasher.combine(comicSeries.map(textKey))
    hasher.combine(comicIssueTitle.map(textKey))
    hasher.combine(comicVolume.map(textKey))
    hasher.combine(comicIssueNumber.map(textKey))
    hasher.combine(comicWritersJson.map(textKey))
    hasher.combine(comicPencillersJson.map(textKey))
    hasher.combine(comicPublishersJson.map(textKey))
    hasher.combine(comicGenresJson.map(textKey))
    hasher.combine(comicTagsJson.map(textKey))
    hasher.combine(comicLanguagesJson.map(textKey))
    hasher.combine(sortTitleKey.map(textKey))
    hasher.combine(sortAuthorKey.map(textKey))
    hasher.combine(sortSeriesKey.map(textKey))
  }
}

public struct LibraryRootFacetEntity: Hashable, Sendable, Codable, FetchableRecord,
  PersistableRecord, ModelCopying
{
  public static let databaseTableName = "library_root_facets"
  public var rootId: String
  public var sourceType: String
  public var libraryId: String
  public var dimension: String
  public var value: String

  public init(
    rootId: String,
    sourceType: String,
    libraryId: String,
    dimension: String,
    value: String
  ) {
    self.rootId = rootId
    self.sourceType = sourceType
    self.libraryId = libraryId
    self.dimension = dimension
    self.value = value
  }

  public static func == (lhs: Self, rhs: Self) -> Bool {
    textKey(lhs.rootId) == textKey(rhs.rootId)
      && textKey(lhs.sourceType) == textKey(rhs.sourceType)
      && textKey(lhs.libraryId) == textKey(rhs.libraryId)
      && textKey(lhs.dimension) == textKey(rhs.dimension)
      && textKey(lhs.value) == textKey(rhs.value)
  }
  public func hash(into hasher: inout Hasher) {
    hasher.combine(textKey(rootId))
    hasher.combine(textKey(sourceType))
    hasher.combine(textKey(libraryId))
    hasher.combine(textKey(dimension))
    hasher.combine(textKey(value))
  }
}

public struct LibraryRootMemberEntity: Hashable, Sendable, Codable, FetchableRecord,
  PersistableRecord, ModelCopying
{
  public static let databaseTableName = "library_root_members"
  public var rootId: String
  public var itemId: String
  public var sourceType: String
  public var libraryId: String

  public init(
    rootId: String,
    itemId: String,
    sourceType: String,
    libraryId: String
  ) {
    self.rootId = rootId
    self.itemId = itemId
    self.sourceType = sourceType
    self.libraryId = libraryId
  }

  public static func == (lhs: Self, rhs: Self) -> Bool {
    textKey(lhs.rootId) == textKey(rhs.rootId)
      && textKey(lhs.itemId) == textKey(rhs.itemId)
      && textKey(lhs.sourceType) == textKey(rhs.sourceType)
      && textKey(lhs.libraryId) == textKey(rhs.libraryId)
  }
  public func hash(into hasher: inout Hasher) {
    hasher.combine(textKey(rootId))
    hasher.combine(textKey(itemId))
    hasher.combine(textKey(sourceType))
    hasher.combine(textKey(libraryId))
  }
}

public struct ReadingProgressEntity: Hashable, Sendable, Codable, FetchableRecord,
  PersistableRecord, ModelCopying
{
  public static let databaseTableName = "reading_progress"
  public var itemId: String
  public var locatorType: String
  public var page: Int?
  public var cfi: String?
  public var percent: Double?
  public var isFinished: Bool
  public var isExplicitUnreadReset: Bool
  public var syncState: String
  public var updatedAtEpochMillis: Int64

  public init(
    itemId: String,
    locatorType: String,
    page: Int?,
    cfi: String?,
    percent: Double?,
    isFinished: Bool,
    isExplicitUnreadReset: Bool,
    syncState: String,
    updatedAtEpochMillis: Int64
  ) {
    self.itemId = itemId
    self.locatorType = locatorType
    self.page = page
    self.cfi = cfi
    self.percent = percent
    self.isFinished = isFinished
    self.isExplicitUnreadReset = isExplicitUnreadReset
    self.syncState = syncState
    self.updatedAtEpochMillis = updatedAtEpochMillis
  }

  public static func == (lhs: Self, rhs: Self) -> Bool {
    textKey(lhs.itemId) == textKey(rhs.itemId)
      && textKey(lhs.locatorType) == textKey(rhs.locatorType)
      && lhs.page == rhs.page
      && lhs.cfi.map(textKey) == rhs.cfi.map(textKey)
      && lhs.percent == rhs.percent
      && lhs.isFinished == rhs.isFinished
      && lhs.isExplicitUnreadReset == rhs.isExplicitUnreadReset
      && textKey(lhs.syncState) == textKey(rhs.syncState)
      && lhs.updatedAtEpochMillis == rhs.updatedAtEpochMillis
  }
  public func hash(into hasher: inout Hasher) {
    hasher.combine(textKey(itemId))
    hasher.combine(textKey(locatorType))
    hasher.combine(page)
    hasher.combine(cfi.map(textKey))
    hasher.combine(percent)
    hasher.combine(isFinished)
    hasher.combine(isExplicitUnreadReset)
    hasher.combine(textKey(syncState))
    hasher.combine(updatedAtEpochMillis)
  }
}

public struct ImportedComicArchiveEntity: Hashable, Sendable, Codable, FetchableRecord,
  PersistableRecord, ModelCopying
{
  public static let databaseTableName = "imported_comic_archives"
  public var itemId: String
  public var documentUri: String
  public var displayName: String
  public var title: String
  public var coverFileName: String?
  public var format: String
  public var pageCount: Int
  public var pageEntryNamesJson: String
  public var author: String?
  public var series: String?
  public var issueTitle: String?
  public var volume: String?
  public var issueNumber: String?
  public var updatedAtEpochMillis: Int64
  public var summary: String?

  public init(
    itemId: String,
    documentUri: String,
    displayName: String,
    title: String,
    coverFileName: String?,
    format: String,
    pageCount: Int,
    pageEntryNamesJson: String,
    author: String?,
    series: String?,
    issueTitle: String?,
    volume: String?,
    issueNumber: String?,
    updatedAtEpochMillis: Int64,
    summary: String? = nil
  ) {
    self.itemId = itemId
    self.documentUri = documentUri
    self.displayName = displayName
    self.title = title
    self.coverFileName = coverFileName
    self.format = format
    self.pageCount = pageCount
    self.pageEntryNamesJson = pageEntryNamesJson
    self.author = author
    self.series = series
    self.issueTitle = issueTitle
    self.volume = volume
    self.issueNumber = issueNumber
    self.updatedAtEpochMillis = updatedAtEpochMillis
    self.summary = summary
  }

  public static func == (lhs: Self, rhs: Self) -> Bool {
    textKey(lhs.itemId) == textKey(rhs.itemId)
      && textKey(lhs.documentUri) == textKey(rhs.documentUri)
      && textKey(lhs.displayName) == textKey(rhs.displayName)
      && textKey(lhs.title) == textKey(rhs.title)
      && lhs.coverFileName.map(textKey) == rhs.coverFileName.map(textKey)
      && textKey(lhs.format) == textKey(rhs.format)
      && lhs.pageCount == rhs.pageCount
      && textKey(lhs.pageEntryNamesJson) == textKey(rhs.pageEntryNamesJson)
      && lhs.author.map(textKey) == rhs.author.map(textKey)
      && lhs.series.map(textKey) == rhs.series.map(textKey)
      && lhs.issueTitle.map(textKey) == rhs.issueTitle.map(textKey)
      && lhs.volume.map(textKey) == rhs.volume.map(textKey)
      && lhs.issueNumber.map(textKey) == rhs.issueNumber.map(textKey)
      && lhs.updatedAtEpochMillis == rhs.updatedAtEpochMillis
      && lhs.summary.map(textKey) == rhs.summary.map(textKey)
  }
  public func hash(into hasher: inout Hasher) {
    hasher.combine(textKey(itemId))
    hasher.combine(textKey(documentUri))
    hasher.combine(textKey(displayName))
    hasher.combine(textKey(title))
    hasher.combine(coverFileName.map(textKey))
    hasher.combine(textKey(format))
    hasher.combine(pageCount)
    hasher.combine(textKey(pageEntryNamesJson))
    hasher.combine(author.map(textKey))
    hasher.combine(series.map(textKey))
    hasher.combine(issueTitle.map(textKey))
    hasher.combine(volume.map(textKey))
    hasher.combine(issueNumber.map(textKey))
    hasher.combine(updatedAtEpochMillis)
    hasher.combine(summary.map(textKey))
  }
}

public struct ReaderSessionStateEntity: Hashable, Sendable, Codable, FetchableRecord,
  PersistableRecord, ModelCopying
{
  public static let databaseTableName = "reader_session_state"
  public var itemId: String
  public var page: Int?
  public var pageCount: Int?
  public var readingDirection: String
  public var pageFitMode: String
  public var spreadMode: String
  public var preferencesJson: String
  public var updatedAtEpochMillis: Int64

  public init(
    itemId: String,
    page: Int?,
    pageCount: Int?,
    readingDirection: String,
    pageFitMode: String,
    spreadMode: String,
    preferencesJson: String,
    updatedAtEpochMillis: Int64
  ) {
    self.itemId = itemId
    self.page = page
    self.pageCount = pageCount
    self.readingDirection = readingDirection
    self.pageFitMode = pageFitMode
    self.spreadMode = spreadMode
    self.preferencesJson = preferencesJson
    self.updatedAtEpochMillis = updatedAtEpochMillis
  }

  public static func == (lhs: Self, rhs: Self) -> Bool {
    textKey(lhs.itemId) == textKey(rhs.itemId)
      && lhs.page == rhs.page
      && lhs.pageCount == rhs.pageCount
      && textKey(lhs.readingDirection) == textKey(rhs.readingDirection)
      && textKey(lhs.pageFitMode) == textKey(rhs.pageFitMode)
      && textKey(lhs.spreadMode) == textKey(rhs.spreadMode)
      && textKey(lhs.preferencesJson) == textKey(rhs.preferencesJson)
      && lhs.updatedAtEpochMillis == rhs.updatedAtEpochMillis
  }
  public func hash(into hasher: inout Hasher) {
    hasher.combine(textKey(itemId))
    hasher.combine(page)
    hasher.combine(pageCount)
    hasher.combine(textKey(readingDirection))
    hasher.combine(textKey(pageFitMode))
    hasher.combine(textKey(spreadMode))
    hasher.combine(textKey(preferencesJson))
    hasher.combine(updatedAtEpochMillis)
  }
}

public struct DownloadQueueEntryEntity: Hashable, Sendable, Codable, FetchableRecord,
  PersistableRecord, ModelCopying
{
  public static let databaseTableName = "download_queue_entries"
  public var id: String
  public var selectedItemId: String
  public var selectedItemTitle: String
  public var sourceType: String
  public var actionItemsEncoded: String
  public var trackedItemIdsEncoded: String
  public var completedItemIdsEncoded: String
  public var status: String
  public var currentItemId: String?
  public var currentItemTitle: String?
  public var errorMessage: String?
  public var createdAtEpochMillis: Int64
  public var updatedAtEpochMillis: Int64
  public var completedAtEpochMillis: Int64?

  public init(
    id: String,
    selectedItemId: String,
    selectedItemTitle: String,
    sourceType: String,
    actionItemsEncoded: String,
    trackedItemIdsEncoded: String,
    completedItemIdsEncoded: String,
    status: String,
    currentItemId: String?,
    currentItemTitle: String?,
    errorMessage: String?,
    createdAtEpochMillis: Int64,
    updatedAtEpochMillis: Int64,
    completedAtEpochMillis: Int64?
  ) {
    self.id = id
    self.selectedItemId = selectedItemId
    self.selectedItemTitle = selectedItemTitle
    self.sourceType = sourceType
    self.actionItemsEncoded = actionItemsEncoded
    self.trackedItemIdsEncoded = trackedItemIdsEncoded
    self.completedItemIdsEncoded = completedItemIdsEncoded
    self.status = status
    self.currentItemId = currentItemId
    self.currentItemTitle = currentItemTitle
    self.errorMessage = errorMessage
    self.createdAtEpochMillis = createdAtEpochMillis
    self.updatedAtEpochMillis = updatedAtEpochMillis
    self.completedAtEpochMillis = completedAtEpochMillis
  }

  public static func == (lhs: Self, rhs: Self) -> Bool {
    textKey(lhs.id) == textKey(rhs.id)
      && textKey(lhs.selectedItemId) == textKey(rhs.selectedItemId)
      && textKey(lhs.selectedItemTitle) == textKey(rhs.selectedItemTitle)
      && textKey(lhs.sourceType) == textKey(rhs.sourceType)
      && textKey(lhs.actionItemsEncoded) == textKey(rhs.actionItemsEncoded)
      && textKey(lhs.trackedItemIdsEncoded) == textKey(rhs.trackedItemIdsEncoded)
      && textKey(lhs.completedItemIdsEncoded) == textKey(rhs.completedItemIdsEncoded)
      && textKey(lhs.status) == textKey(rhs.status)
      && lhs.currentItemId.map(textKey) == rhs.currentItemId.map(textKey)
      && lhs.currentItemTitle.map(textKey) == rhs.currentItemTitle.map(textKey)
      && lhs.errorMessage.map(textKey) == rhs.errorMessage.map(textKey)
      && lhs.createdAtEpochMillis == rhs.createdAtEpochMillis
      && lhs.updatedAtEpochMillis == rhs.updatedAtEpochMillis
      && lhs.completedAtEpochMillis == rhs.completedAtEpochMillis
  }
  public func hash(into hasher: inout Hasher) {
    hasher.combine(textKey(id))
    hasher.combine(textKey(selectedItemId))
    hasher.combine(textKey(selectedItemTitle))
    hasher.combine(textKey(sourceType))
    hasher.combine(textKey(actionItemsEncoded))
    hasher.combine(textKey(trackedItemIdsEncoded))
    hasher.combine(textKey(completedItemIdsEncoded))
    hasher.combine(textKey(status))
    hasher.combine(currentItemId.map(textKey))
    hasher.combine(currentItemTitle.map(textKey))
    hasher.combine(errorMessage.map(textKey))
    hasher.combine(createdAtEpochMillis)
    hasher.combine(updatedAtEpochMillis)
    hasher.combine(completedAtEpochMillis)
  }
}

public struct JournalReadingEventEntity: Hashable, Sendable, Codable, FetchableRecord,
  PersistableRecord, ModelCopying
{
  public static let databaseTableName = "journal_reading_events"
  public var id: String
  public var itemId: String
  public var sourceType: String
  public var libraryId: String
  public var itemTitle: String
  public var coverUrl: String?
  public var itemKind: String
  public var format: String
  public var eventType: String
  public var fromPercent: Double?
  public var toPercent: Double?
  public var fromPage: Int?
  public var toPage: Int?
  public var pageCount: Int?
  public var occurredAtEpochMillis: Int64
  public var remoteEventId: String?
  public var remoteUpdatedAtEpochMillis: Int64?
  public var syncState: String

  public init(
    id: String,
    itemId: String,
    sourceType: String,
    libraryId: String,
    itemTitle: String,
    coverUrl: String?,
    itemKind: String,
    format: String,
    eventType: String,
    fromPercent: Double?,
    toPercent: Double?,
    fromPage: Int?,
    toPage: Int?,
    pageCount: Int?,
    occurredAtEpochMillis: Int64,
    remoteEventId: String? = nil,
    remoteUpdatedAtEpochMillis: Int64? = nil,
    syncState: String = "CLEAN"
  ) {
    self.id = id
    self.itemId = itemId
    self.sourceType = sourceType
    self.libraryId = libraryId
    self.itemTitle = itemTitle
    self.coverUrl = coverUrl
    self.itemKind = itemKind
    self.format = format
    self.eventType = eventType
    self.fromPercent = fromPercent
    self.toPercent = toPercent
    self.fromPage = fromPage
    self.toPage = toPage
    self.pageCount = pageCount
    self.occurredAtEpochMillis = occurredAtEpochMillis
    self.remoteEventId = remoteEventId
    self.remoteUpdatedAtEpochMillis = remoteUpdatedAtEpochMillis
    self.syncState = syncState
  }

  public static func == (lhs: Self, rhs: Self) -> Bool {
    textKey(lhs.id) == textKey(rhs.id)
      && textKey(lhs.itemId) == textKey(rhs.itemId)
      && textKey(lhs.sourceType) == textKey(rhs.sourceType)
      && textKey(lhs.libraryId) == textKey(rhs.libraryId)
      && textKey(lhs.itemTitle) == textKey(rhs.itemTitle)
      && lhs.coverUrl.map(textKey) == rhs.coverUrl.map(textKey)
      && textKey(lhs.itemKind) == textKey(rhs.itemKind)
      && textKey(lhs.format) == textKey(rhs.format)
      && textKey(lhs.eventType) == textKey(rhs.eventType)
      && lhs.fromPercent == rhs.fromPercent
      && lhs.toPercent == rhs.toPercent
      && lhs.fromPage == rhs.fromPage
      && lhs.toPage == rhs.toPage
      && lhs.pageCount == rhs.pageCount
      && lhs.occurredAtEpochMillis == rhs.occurredAtEpochMillis
      && lhs.remoteEventId.map(textKey) == rhs.remoteEventId.map(textKey)
      && lhs.remoteUpdatedAtEpochMillis == rhs.remoteUpdatedAtEpochMillis
      && textKey(lhs.syncState) == textKey(rhs.syncState)
  }
  public func hash(into hasher: inout Hasher) {
    hasher.combine(textKey(id))
    hasher.combine(textKey(itemId))
    hasher.combine(textKey(sourceType))
    hasher.combine(textKey(libraryId))
    hasher.combine(textKey(itemTitle))
    hasher.combine(coverUrl.map(textKey))
    hasher.combine(textKey(itemKind))
    hasher.combine(textKey(format))
    hasher.combine(textKey(eventType))
    hasher.combine(fromPercent)
    hasher.combine(toPercent)
    hasher.combine(fromPage)
    hasher.combine(toPage)
    hasher.combine(pageCount)
    hasher.combine(occurredAtEpochMillis)
    hasher.combine(remoteEventId.map(textKey))
    hasher.combine(remoteUpdatedAtEpochMillis)
    hasher.combine(textKey(syncState))
  }
}

public struct JournalReadingSessionEntity: Hashable, Sendable, Codable, FetchableRecord,
  PersistableRecord, ModelCopying
{
  public static let databaseTableName = "journal_reading_sessions"
  public var id: String
  public var itemId: String
  public var sourceType: String
  public var libraryId: String
  public var itemTitle: String
  public var coverUrl: String?
  public var itemKind: String
  public var format: String
  public var mediaType: String
  public var startedAtEpochMillis: Int64
  public var endedAtEpochMillis: Int64
  public var durationMillis: Int64
  public var fromPercent: Double?
  public var toPercent: Double?
  public var fromPage: Int?
  public var toPage: Int?
  public var pageCount: Int?
  public var remoteSessionId: String?
  public var remoteUpdatedAtEpochMillis: Int64?
  public var syncState: String

  public init(
    id: String,
    itemId: String,
    sourceType: String,
    libraryId: String,
    itemTitle: String,
    coverUrl: String?,
    itemKind: String,
    format: String,
    mediaType: String,
    startedAtEpochMillis: Int64,
    endedAtEpochMillis: Int64,
    durationMillis: Int64,
    fromPercent: Double?,
    toPercent: Double?,
    fromPage: Int?,
    toPage: Int?,
    pageCount: Int?,
    remoteSessionId: String? = nil,
    remoteUpdatedAtEpochMillis: Int64? = nil,
    syncState: String = "CLEAN"
  ) {
    self.id = id
    self.itemId = itemId
    self.sourceType = sourceType
    self.libraryId = libraryId
    self.itemTitle = itemTitle
    self.coverUrl = coverUrl
    self.itemKind = itemKind
    self.format = format
    self.mediaType = mediaType
    self.startedAtEpochMillis = startedAtEpochMillis
    self.endedAtEpochMillis = endedAtEpochMillis
    self.durationMillis = durationMillis
    self.fromPercent = fromPercent
    self.toPercent = toPercent
    self.fromPage = fromPage
    self.toPage = toPage
    self.pageCount = pageCount
    self.remoteSessionId = remoteSessionId
    self.remoteUpdatedAtEpochMillis = remoteUpdatedAtEpochMillis
    self.syncState = syncState
  }

  public static func == (lhs: Self, rhs: Self) -> Bool {
    textKey(lhs.id) == textKey(rhs.id)
      && textKey(lhs.itemId) == textKey(rhs.itemId)
      && textKey(lhs.sourceType) == textKey(rhs.sourceType)
      && textKey(lhs.libraryId) == textKey(rhs.libraryId)
      && textKey(lhs.itemTitle) == textKey(rhs.itemTitle)
      && lhs.coverUrl.map(textKey) == rhs.coverUrl.map(textKey)
      && textKey(lhs.itemKind) == textKey(rhs.itemKind)
      && textKey(lhs.format) == textKey(rhs.format)
      && textKey(lhs.mediaType) == textKey(rhs.mediaType)
      && lhs.startedAtEpochMillis == rhs.startedAtEpochMillis
      && lhs.endedAtEpochMillis == rhs.endedAtEpochMillis
      && lhs.durationMillis == rhs.durationMillis
      && lhs.fromPercent == rhs.fromPercent
      && lhs.toPercent == rhs.toPercent
      && lhs.fromPage == rhs.fromPage
      && lhs.toPage == rhs.toPage
      && lhs.pageCount == rhs.pageCount
      && lhs.remoteSessionId.map(textKey) == rhs.remoteSessionId.map(textKey)
      && lhs.remoteUpdatedAtEpochMillis == rhs.remoteUpdatedAtEpochMillis
      && textKey(lhs.syncState) == textKey(rhs.syncState)
  }
  public func hash(into hasher: inout Hasher) {
    hasher.combine(textKey(id))
    hasher.combine(textKey(itemId))
    hasher.combine(textKey(sourceType))
    hasher.combine(textKey(libraryId))
    hasher.combine(textKey(itemTitle))
    hasher.combine(coverUrl.map(textKey))
    hasher.combine(textKey(itemKind))
    hasher.combine(textKey(format))
    hasher.combine(textKey(mediaType))
    hasher.combine(startedAtEpochMillis)
    hasher.combine(endedAtEpochMillis)
    hasher.combine(durationMillis)
    hasher.combine(fromPercent)
    hasher.combine(toPercent)
    hasher.combine(fromPage)
    hasher.combine(toPage)
    hasher.combine(pageCount)
    hasher.combine(remoteSessionId.map(textKey))
    hasher.combine(remoteUpdatedAtEpochMillis)
    hasher.combine(textKey(syncState))
  }
}

public struct ItemJournalEntryEntity: Hashable, Sendable, Codable, FetchableRecord,
  PersistableRecord, ModelCopying
{
  public static let databaseTableName = "item_journal_entries"
  public var itemId: String
  public var sourceType: String
  public var libraryId: String
  public var itemTitle: String
  public var coverUrl: String?
  public var itemKind: String
  public var format: String
  public var rating: Int?
  public var reviewText: String
  public var reviewedAtEpochMillis: Int64?
  public var updatedAtEpochMillis: Int64
  public var remoteEntryId: String?
  public var remoteReviewNoteId: String?
  public var remoteUpdatedAtEpochMillis: Int64?
  public var syncState: String

  public init(
    itemId: String,
    sourceType: String,
    libraryId: String,
    itemTitle: String,
    coverUrl: String?,
    itemKind: String,
    format: String,
    rating: Int?,
    reviewText: String,
    reviewedAtEpochMillis: Int64?,
    updatedAtEpochMillis: Int64,
    remoteEntryId: String? = nil,
    remoteReviewNoteId: String? = nil,
    remoteUpdatedAtEpochMillis: Int64? = nil,
    syncState: String = "CLEAN"
  ) {
    self.itemId = itemId
    self.sourceType = sourceType
    self.libraryId = libraryId
    self.itemTitle = itemTitle
    self.coverUrl = coverUrl
    self.itemKind = itemKind
    self.format = format
    self.rating = rating
    self.reviewText = reviewText
    self.reviewedAtEpochMillis = reviewedAtEpochMillis
    self.updatedAtEpochMillis = updatedAtEpochMillis
    self.remoteEntryId = remoteEntryId
    self.remoteReviewNoteId = remoteReviewNoteId
    self.remoteUpdatedAtEpochMillis = remoteUpdatedAtEpochMillis
    self.syncState = syncState
  }

  public static func == (lhs: Self, rhs: Self) -> Bool {
    textKey(lhs.itemId) == textKey(rhs.itemId)
      && textKey(lhs.sourceType) == textKey(rhs.sourceType)
      && textKey(lhs.libraryId) == textKey(rhs.libraryId)
      && textKey(lhs.itemTitle) == textKey(rhs.itemTitle)
      && lhs.coverUrl.map(textKey) == rhs.coverUrl.map(textKey)
      && textKey(lhs.itemKind) == textKey(rhs.itemKind)
      && textKey(lhs.format) == textKey(rhs.format)
      && lhs.rating == rhs.rating
      && textKey(lhs.reviewText) == textKey(rhs.reviewText)
      && lhs.reviewedAtEpochMillis == rhs.reviewedAtEpochMillis
      && lhs.updatedAtEpochMillis == rhs.updatedAtEpochMillis
      && lhs.remoteEntryId.map(textKey) == rhs.remoteEntryId.map(textKey)
      && lhs.remoteReviewNoteId.map(textKey) == rhs.remoteReviewNoteId.map(textKey)
      && lhs.remoteUpdatedAtEpochMillis == rhs.remoteUpdatedAtEpochMillis
      && textKey(lhs.syncState) == textKey(rhs.syncState)
  }
  public func hash(into hasher: inout Hasher) {
    hasher.combine(textKey(itemId))
    hasher.combine(textKey(sourceType))
    hasher.combine(textKey(libraryId))
    hasher.combine(textKey(itemTitle))
    hasher.combine(coverUrl.map(textKey))
    hasher.combine(textKey(itemKind))
    hasher.combine(textKey(format))
    hasher.combine(rating)
    hasher.combine(textKey(reviewText))
    hasher.combine(reviewedAtEpochMillis)
    hasher.combine(updatedAtEpochMillis)
    hasher.combine(remoteEntryId.map(textKey))
    hasher.combine(remoteReviewNoteId.map(textKey))
    hasher.combine(remoteUpdatedAtEpochMillis)
    hasher.combine(textKey(syncState))
  }
}
