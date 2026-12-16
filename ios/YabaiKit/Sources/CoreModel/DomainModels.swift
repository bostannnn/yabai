// Port of DomainModels.kt. Keep behavior aligned with Android.
import Foundation

/// A server rejected its stored credentials after the normal renewal path.
public protocol RemoteAuthorizationFailure: Error {}

public enum SourceType: String, CaseIterable, Sendable, Hashable {
  case KAVITA, GRIMMORY, LOCAL
}

public enum FormatType: String, CaseIterable, Sendable, Hashable {
  case CBZ, CBR, PDF, EPUB
}

public enum ReadableItemKind: String, CaseIterable, Sendable, Hashable {
  case BOOK, COMIC
}

public enum LocatorType: String, CaseIterable, Sendable, Hashable {
  case PAGE, CFI, PERCENT
}

public enum SyncState: String, CaseIterable, Sendable, Hashable {
  case CLEAN, DIRTY, SYNCING, FAILED, LOCAL_ONLY
}

public enum LibraryContentType: String, CaseIterable, Sendable, Hashable {
  case BOOKS, COMICS, UNKNOWN
}

public struct Library: Hashable, Sendable, ModelCopying {
  public var id: String
  public var sourceType: SourceType
  public var title: String
  public var remoteId: String?
  public var contentType: LibraryContentType

  public init(
    id: String,
    sourceType: SourceType,
    title: String,
    remoteId: String? = nil,
    contentType: LibraryContentType = LibraryContentType.UNKNOWN
  ) {
    self.id = id
    self.sourceType = sourceType
    self.title = title
    self.remoteId = remoteId
    self.contentType = contentType
  }
}

public struct ReadableItem: Hashable, Sendable, ModelCopying {
  public var id: String
  public var sourceType: SourceType
  public var libraryId: String
  public var remoteId: String?
  public var isLocalImport: Bool
  public var remoteFileId: String?
  public var remoteFileType: String?
  public var title: String
  public var format: FormatType
  public var kind: ReadableItemKind
  public var pageCount: Int?
  public var coverUrl: String?
  public var seriesCoverUrl: String?
  public var description: String?
  public var addedAtEpochMillis: Int64?
  public var publishedYear: Int?
  public var issueCount: Int?
  public var bookMetadata: BookMetadata?
  public var comicMetadata: ComicMetadata?

  public init(
    id: String,
    sourceType: SourceType,
    libraryId: String,
    remoteId: String? = nil,
    isLocalImport: Bool = false,
    remoteFileId: String? = nil,
    remoteFileType: String? = nil,
    title: String,
    format: FormatType,
    kind: ReadableItemKind? = nil,
    pageCount: Int? = nil,
    coverUrl: String? = nil,
    seriesCoverUrl: String? = nil,
    description: String? = nil,
    addedAtEpochMillis: Int64? = nil,
    publishedYear: Int? = nil,
    issueCount: Int? = nil,
    bookMetadata: BookMetadata? = nil,
    comicMetadata: ComicMetadata? = nil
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
    self.kind = kind ?? format.defaultReadableItemKind
    self.pageCount = pageCount
    self.coverUrl = coverUrl
    self.seriesCoverUrl = seriesCoverUrl
    self.description = description
    self.addedAtEpochMillis = addedAtEpochMillis
    self.publishedYear = publishedYear
    self.issueCount = issueCount
    self.bookMetadata = bookMetadata
    self.comicMetadata = comicMetadata
  }
}

public struct ReadingProgress: Hashable, Sendable, ModelCopying {
  public var itemId: String
  public var locatorType: LocatorType
  public var page: Int?
  public var cfi: String?
  public var percent: Double?
  public var isFinished: Bool
  public var syncState: SyncState
  public var updatedAtEpochMillis: Int64?

  public init(
    itemId: String,
    locatorType: LocatorType,
    page: Int? = nil,
    cfi: String? = nil,
    percent: Double? = nil,
    isFinished: Bool = false,
    syncState: SyncState = SyncState.CLEAN,
    updatedAtEpochMillis: Int64? = nil
  ) {
    self.itemId = itemId
    self.locatorType = locatorType
    self.page = page
    self.cfi = cfi
    self.percent = percent
    self.isFinished = isFinished
    self.syncState = syncState
    self.updatedAtEpochMillis = updatedAtEpochMillis
  }
}

extension FormatType {
  var defaultReadableItemKind: ReadableItemKind { self == .CBZ || self == .CBR ? .COMIC : .BOOK }
}
extension SourceType {
  public func remoteLibraryId(_ remoteId: String) -> String {
    "\(rootLower(rawValue)):library:\(remoteId)"
  }
  public func remoteItemId(_ remoteId: String) -> String {
    "\(rootLower(rawValue)):item:\(remoteId)"
  }
}
public func remoteItemSourceType(_ itemId: String) -> SourceType? {
  SourceType.allCases.first { literalPrefix(itemId, "\(rootLower($0.rawValue)):item:") }
}
public func seriesContainerId(sourceType: SourceType, seriesKey: String) throws -> String {
  guard let grouping = sourceType.profile.seriesGrouping else {
    throw SeriesContainerError.missingSeriesGrouping
  }
  return grouping.containerIdPrefix + seriesKey
}
extension ReadableItem {
  public func libraryPrimaryText() -> String {
    kind == .BOOK ? title : nonblank(comicMetadata?.series) ?? title
  }
  public func librarySecondaryText() -> String? {
    if kind == .BOOK { return nonblank(bookMetadata?.primaryAuthor()) }
    guard let metadata = comicMetadata,
      let subtitle = metadata.ownIssueTitle() ?? metadata.volumeNumber().map(comicVolumeLabel)
    else { return nil }
    return textEquals(subtitle, libraryPrimaryText()) ? nil : subtitle
  }
  public func libraryDisplayLabel() -> String {
    if kind == .BOOK { return title }
    return nonblank(
      distinctText([nonblank(libraryPrimaryText()), librarySecondaryText()].compactMap { $0 })
        .joined(separator: ": ")) ?? title
  }
  public func isSeriesContainer() -> Bool {
    sourceType.profile.seriesGrouping.map { literalPrefix(id, $0.containerIdPrefix) } == true
  }
  public func supportsManualReadStatusAction() -> Bool {
    sourceType.profile.supportsManualReadStatus && !isSeriesContainer()
  }
  public func seriesGroupKey() -> String? {
    guard sourceType.profile.seriesGrouping != nil, kind == .COMIC, !isSeriesContainer(),
      let key = nonblank(remoteFileType) ?? nonblank(comicMetadata?.series) ?? nonblank(title)
    else { return nil }
    return "\(libraryId)::\(key)"
  }
  public func comicSeriesPreferenceKey() -> String? {
    guard kind == .COMIC, sourceType.profile.seriesGrouping != nil else { return nil }
    return isSeriesContainer() ? nonblank(remoteId) : seriesGroupKey()
  }
  public func belongsToSeries(_ seriesKey: String) -> Bool {
    seriesGroupKey().map { textEquals($0, seriesKey) } ?? false
  }
  public func kavitaCatalogSeriesKey() -> String? {
    guard sourceType == .KAVITA else { return nil }
    if isSeriesContainer() { return nonblank(remoteId) }
    return nonblank(remoteFileType).map { "\(libraryId)::\($0)" }
  }
}

extension Library {
  public static func == (lhs: Self, rhs: Self) -> Bool {
    textKey(lhs.id) == textKey(rhs.id)
      && lhs.sourceType == rhs.sourceType
      && textKey(lhs.title) == textKey(rhs.title)
      && lhs.remoteId.map(textKey) == rhs.remoteId.map(textKey)
      && lhs.contentType == rhs.contentType
  }
  public func hash(into hasher: inout Hasher) {
    hasher.combine(textKey(self.id))
    hasher.combine(self.sourceType)
    hasher.combine(textKey(self.title))
    hasher.combine(self.remoteId.map(textKey))
    hasher.combine(self.contentType)
  }
}
extension ReadableItem {
  public static func == (lhs: Self, rhs: Self) -> Bool {
    textKey(lhs.id) == textKey(rhs.id)
      && lhs.sourceType == rhs.sourceType
      && textKey(lhs.libraryId) == textKey(rhs.libraryId)
      && lhs.remoteId.map(textKey) == rhs.remoteId.map(textKey)
      && lhs.isLocalImport == rhs.isLocalImport
      && lhs.remoteFileId.map(textKey) == rhs.remoteFileId.map(textKey)
      && lhs.remoteFileType.map(textKey) == rhs.remoteFileType.map(textKey)
      && textKey(lhs.title) == textKey(rhs.title)
      && lhs.format == rhs.format
      && lhs.kind == rhs.kind
      && lhs.pageCount == rhs.pageCount
      && lhs.coverUrl.map(textKey) == rhs.coverUrl.map(textKey)
      && lhs.seriesCoverUrl.map(textKey) == rhs.seriesCoverUrl.map(textKey)
      && lhs.description.map(textKey) == rhs.description.map(textKey)
      && lhs.addedAtEpochMillis == rhs.addedAtEpochMillis
      && lhs.publishedYear == rhs.publishedYear
      && lhs.issueCount == rhs.issueCount
      && lhs.bookMetadata == rhs.bookMetadata
      && lhs.comicMetadata == rhs.comicMetadata
  }
  public func hash(into hasher: inout Hasher) {
    hasher.combine(textKey(self.id))
    hasher.combine(self.sourceType)
    hasher.combine(textKey(self.libraryId))
    hasher.combine(self.remoteId.map(textKey))
    hasher.combine(self.isLocalImport)
    hasher.combine(self.remoteFileId.map(textKey))
    hasher.combine(self.remoteFileType.map(textKey))
    hasher.combine(textKey(self.title))
    hasher.combine(self.format)
    hasher.combine(self.kind)
    hasher.combine(self.pageCount)
    hasher.combine(self.coverUrl.map(textKey))
    hasher.combine(self.seriesCoverUrl.map(textKey))
    hasher.combine(self.description.map(textKey))
    hasher.combine(self.addedAtEpochMillis)
    hasher.combine(self.publishedYear)
    hasher.combine(self.issueCount)
    hasher.combine(self.bookMetadata)
    hasher.combine(self.comicMetadata)
  }
}
extension ReadingProgress {
  public static func == (lhs: Self, rhs: Self) -> Bool {
    textKey(lhs.itemId) == textKey(rhs.itemId)
      && lhs.locatorType == rhs.locatorType
      && lhs.page == rhs.page
      && lhs.cfi.map(textKey) == rhs.cfi.map(textKey)
      && lhs.percent.map(doubleValueKey) == rhs.percent.map(doubleValueKey)
      && lhs.isFinished == rhs.isFinished
      && lhs.syncState == rhs.syncState
      && lhs.updatedAtEpochMillis == rhs.updatedAtEpochMillis
  }
  public func hash(into hasher: inout Hasher) {
    hasher.combine(textKey(self.itemId))
    hasher.combine(self.locatorType)
    hasher.combine(self.page)
    hasher.combine(self.cfi.map(textKey))
    hasher.combine(self.percent.map(doubleValueKey))
    hasher.combine(self.isFinished)
    hasher.combine(self.syncState)
    hasher.combine(self.updatedAtEpochMillis)
  }
}
