import CoreModel
import Foundation

extension Library {
  public func toEntity() -> LibraryEntity {
    LibraryEntity(
      id: id,
      sourceType: sourceType.rawValue,
      title: title,
      remoteId: remoteId,
      contentType: contentType.rawValue
    )
  }
}

extension Library {
  public func toRemoteLibraryCacheEntity(baseUrl: String, username: String)
    -> RemoteLibraryCacheEntity
  {
    RemoteLibraryCacheEntity(
      sourceType: sourceType.rawValue,
      baseUrl: baseUrl,
      username: username,
      libraryId: id,
      title: title,
      remoteId: remoteId,
      contentType: contentType.rawValue
    )
  }
}

extension LibraryEntity {
  public func toDomainOrNull() -> Library? {
    guard let source = SourceType(rawValue: sourceType) else { return nil }
    return Library(
      id: id,
      sourceType: source,
      title: title,
      remoteId: remoteId,
      contentType: LibraryContentType(rawValue: contentType) ?? .UNKNOWN
    )
  }
}

extension RemoteLibraryCacheEntity {
  public func toDomainOrNull() -> Library? {
    guard let source = SourceType(rawValue: sourceType) else { return nil }
    return Library(
      id: libraryId,
      sourceType: source,
      title: title,
      remoteId: remoteId,
      contentType: LibraryContentType(rawValue: contentType) ?? .UNKNOWN
    )
  }
}

extension ReadableItem {
  public func toEntity(updatedAtEpochMillis: Int64) -> ReadableItemEntity {
    ReadableItemEntity(
      id: id,
      sourceType: sourceType.rawValue,
      libraryId: libraryId,
      remoteId: remoteId,
      isLocalImport: isLocalImport,
      remoteFileId: remoteFileId,
      remoteFileType: remoteFileType,
      title: title,
      format: format.rawValue,
      kind: kind.rawValue,
      pageCount: pageCount,
      coverUrl: coverUrl,
      seriesCoverUrl: seriesCoverUrl,
      description: description,
      addedAtEpochMillis: addedAtEpochMillis,
      publishedYear: publishedYear,
      bookAuthor: bookMetadata?.primaryAuthor(),
      bookAuthorsJson: encodeMetadataValues(bookMetadata?.normalizedAuthors()),
      bookSeriesName: bookMetadata?.seriesName,
      bookPublishersJson: encodeMetadataValues(bookMetadata?.publishers),
      bookGenresJson: encodeMetadataValues(bookMetadata?.genres),
      bookTagsJson: encodeMetadataValues(bookMetadata?.tags),
      bookLanguagesJson: encodeMetadataValues(bookMetadata?.languages),
      bookMoodsJson: encodeMetadataValues(bookMetadata?.moods),
      comicSeries: comicMetadata?.series,
      comicIssueTitle: comicMetadata?.issueTitle,
      comicVolume: comicMetadata?.volume,
      comicIssueNumber: comicMetadata?.issueNumber,
      comicWritersJson: encodeMetadataValues(comicMetadata?.writers),
      comicPencillersJson: encodeMetadataValues(comicMetadata?.pencillers),
      comicPublishersJson: encodeMetadataValues(comicMetadata?.publishers),
      comicGenresJson: encodeMetadataValues(comicMetadata?.genres),
      comicTagsJson: encodeMetadataValues(comicMetadata?.tags),
      comicLanguagesJson: encodeMetadataValues(comicMetadata?.languages),
      comicLocationsJson: encodeMetadataValues(comicMetadata?.locations),
      updatedAtEpochMillis: updatedAtEpochMillis
    )
  }
}

extension ReadableItemEntity {
  public func toDomainOrNull() -> ReadableItem? {
    guard let source = SourceType(rawValue: sourceType) else { return nil }
    return ReadableItem(
      id: id,
      sourceType: source,
      libraryId: libraryId,
      remoteId: remoteId,
      isLocalImport: isLocalImport,
      remoteFileId: remoteFileId,
      remoteFileType: remoteFileType,
      title: title,
      format: FormatType(rawValue: format) ?? .EPUB,
      kind: ReadableItemKind(rawValue: kind) ?? .BOOK,
      pageCount: pageCount,
      coverUrl: coverUrl,
      seriesCoverUrl: seriesCoverUrl,
      description: description,
      addedAtEpochMillis: addedAtEpochMillis,
      publishedYear: publishedYear,
      bookMetadata: bookMetadataOrNull(),
      comicMetadata: comicMetadataOrNull()
    )
  }
}

extension ReadableItemLibraryEntity {
  public func toDomainOrNull() -> ReadableItem? {
    guard let source = SourceType(rawValue: sourceType) else { return nil }
    return ReadableItem(
      id: id,
      sourceType: source,
      libraryId: libraryId,
      remoteId: remoteId,
      isLocalImport: isLocalImport,
      remoteFileId: remoteFileId,
      remoteFileType: remoteFileType,
      title: title,
      format: FormatType(rawValue: format) ?? .EPUB,
      kind: ReadableItemKind(rawValue: kind) ?? .BOOK,
      pageCount: pageCount,
      coverUrl: coverUrl,
      seriesCoverUrl: seriesCoverUrl,
      description: description,
      addedAtEpochMillis: addedAtEpochMillis,
      publishedYear: publishedYear,
      bookMetadata: bookMetadataOrNull(),
      comicMetadata: comicMetadataOrNull()
    )
  }
}

extension ReadableItem {
  public func toGridRootEntity() -> LibraryGridRootEntity {
    LibraryGridRootEntity(
      id: id,
      sourceType: sourceType.rawValue,
      libraryId: libraryId,
      remoteId: remoteId,
      isLocalImport: isLocalImport,
      remoteFileId: remoteFileId,
      remoteFileType: remoteFileType,
      title: title,
      format: format.rawValue,
      kind: kind.rawValue,
      pageCount: pageCount,
      coverUrl: coverUrl,
      seriesCoverUrl: seriesCoverUrl,
      description: description,
      addedAtEpochMillis: addedAtEpochMillis,
      issueCount: issueCount,
      bookAuthor: bookMetadata?.primaryAuthor(),
      bookAuthorsJson: encodeMetadataValues(bookMetadata?.normalizedAuthors()),
      bookSeriesName: bookMetadata?.seriesName,
      bookPublishersJson: encodeMetadataValues(bookMetadata?.publishers),
      bookGenresJson: encodeMetadataValues(bookMetadata?.genres),
      bookTagsJson: encodeMetadataValues(bookMetadata?.tags),
      bookLanguagesJson: encodeMetadataValues(bookMetadata?.languages),
      comicSeries: comicMetadata?.series,
      comicIssueTitle: comicMetadata?.issueTitle,
      comicVolume: comicMetadata?.volume,
      comicIssueNumber: comicMetadata?.issueNumber,
      comicWritersJson: encodeMetadataValues(comicMetadata?.writers),
      comicPencillersJson: encodeMetadataValues(comicMetadata?.pencillers),
      comicPublishersJson: encodeMetadataValues(comicMetadata?.publishers),
      comicGenresJson: encodeMetadataValues(comicMetadata?.genres),
      comicTagsJson: encodeMetadataValues(comicMetadata?.tags),
      comicLanguagesJson: encodeMetadataValues(comicMetadata?.languages),
      sortTitleKey: librarySortIndexKey(LibrarySortMode.TITLE),
      sortAuthorKey: librarySortIndexKey(LibrarySortMode.AUTHOR),
      sortSeriesKey: librarySortIndexKey(LibrarySortMode.SERIES)
    )
  }
}

extension LibraryGridRootEntity {
  public func toDomainOrNull() -> ReadableItem? {
    guard let source = SourceType(rawValue: sourceType) else { return nil }
    return ReadableItem(
      id: id,
      sourceType: source,
      libraryId: libraryId,
      remoteId: remoteId,
      isLocalImport: isLocalImport,
      remoteFileId: remoteFileId,
      remoteFileType: remoteFileType,
      title: title,
      format: FormatType(rawValue: format) ?? .EPUB,
      kind: ReadableItemKind(rawValue: kind) ?? .BOOK,
      pageCount: pageCount,
      coverUrl: coverUrl,
      seriesCoverUrl: seriesCoverUrl,
      description: description,
      addedAtEpochMillis: addedAtEpochMillis,
      issueCount: issueCount,
      bookMetadata: bookMetadataOrNull(),
      comicMetadata: comicMetadataOrNull()
    )
  }
}

extension LibraryMemberBadgeProjection {
  public func toDomainOrNull() -> ReadableItem? {
    guard let source = SourceType(rawValue: sourceType) else { return nil }
    return ReadableItem(
      id: id,
      sourceType: source,
      libraryId: libraryId,
      remoteId: remoteId,

      remoteFileId: remoteFileId,
      remoteFileType: remoteFileType,
      title: title,
      format: FormatType(rawValue: format) ?? .EPUB,
      kind: ReadableItemKind(rawValue: kind) ?? .BOOK,
      pageCount: pageCount,
      comicMetadata: comicSeries.map { ComicMetadata(series: $0) }
    )
  }
}

extension ReadableItemEntity {
  fileprivate func comicMetadataOrNull() -> ComicMetadata? {
    if comicSeries == nil && comicIssueTitle == nil && comicVolume == nil && comicIssueNumber == nil
      && comicWritersJson == nil && comicPencillersJson == nil && comicPublishersJson == nil
      && comicGenresJson == nil && comicTagsJson == nil && comicLanguagesJson == nil
      && comicLocationsJson == nil
    {
      return nil
    }
    return ComicMetadata(
      series: comicSeries,
      issueTitle: comicIssueTitle,
      volume: comicVolume,
      issueNumber: comicIssueNumber,
      writers: decodeMetadataValues(comicWritersJson),
      pencillers: decodeMetadataValues(comicPencillersJson),
      publishers: decodeMetadataValues(comicPublishersJson),
      genres: decodeMetadataValues(comicGenresJson),
      tags: decodeMetadataValues(comicTagsJson),
      languages: decodeMetadataValues(comicLanguagesJson),
      locations: decodeMetadataValues(comicLocationsJson)
    )
  }
}

extension ReadableItemLibraryEntity {
  fileprivate func comicMetadataOrNull() -> ComicMetadata? {
    if comicSeries == nil && comicIssueTitle == nil && comicVolume == nil && comicIssueNumber == nil
      && comicWritersJson == nil && comicPencillersJson == nil && comicPublishersJson == nil
      && comicGenresJson == nil && comicTagsJson == nil && comicLanguagesJson == nil
      && comicLocationsJson == nil
    {
      return nil
    }
    return ComicMetadata(
      series: comicSeries,
      issueTitle: comicIssueTitle,
      volume: comicVolume,
      issueNumber: comicIssueNumber,
      writers: decodeMetadataValues(comicWritersJson),
      pencillers: decodeMetadataValues(comicPencillersJson),
      publishers: decodeMetadataValues(comicPublishersJson),
      genres: decodeMetadataValues(comicGenresJson),
      tags: decodeMetadataValues(comicTagsJson),
      languages: decodeMetadataValues(comicLanguagesJson),
      locations: decodeMetadataValues(comicLocationsJson)
    )
  }
}

extension ReadableItemEntity {
  fileprivate func bookMetadataOrNull() -> BookMetadata? {
    if bookAuthor == nil && bookAuthorsJson == nil && bookSeriesName == nil
      && bookPublishersJson == nil && bookGenresJson == nil && bookTagsJson == nil
      && bookLanguagesJson == nil && bookMoodsJson == nil
    {
      return nil
    }
    return BookMetadata(
      author: bookAuthor,
      authors: decodeMetadataValues(bookAuthorsJson),
      seriesName: bookSeriesName,
      publishers: decodeMetadataValues(bookPublishersJson),
      genres: decodeMetadataValues(bookGenresJson),
      tags: decodeMetadataValues(bookTagsJson),
      languages: decodeMetadataValues(bookLanguagesJson),
      moods: decodeMetadataValues(bookMoodsJson)
    )
  }
}

extension ReadableItemLibraryEntity {
  fileprivate func bookMetadataOrNull() -> BookMetadata? {
    if bookAuthor == nil && bookAuthorsJson == nil && bookSeriesName == nil
      && bookPublishersJson == nil && bookGenresJson == nil && bookTagsJson == nil
      && bookLanguagesJson == nil && bookMoodsJson == nil
    {
      return nil
    }
    return BookMetadata(
      author: bookAuthor,
      authors: decodeMetadataValues(bookAuthorsJson),
      seriesName: bookSeriesName,
      publishers: decodeMetadataValues(bookPublishersJson),
      genres: decodeMetadataValues(bookGenresJson),
      tags: decodeMetadataValues(bookTagsJson),
      languages: decodeMetadataValues(bookLanguagesJson),
      moods: decodeMetadataValues(bookMoodsJson)
    )
  }
}

extension LibraryGridRootEntity {
  fileprivate func comicMetadataOrNull() -> ComicMetadata? {
    if comicSeries == nil && comicIssueTitle == nil && comicVolume == nil && comicIssueNumber == nil
      && comicWritersJson == nil && comicPencillersJson == nil && comicPublishersJson == nil
      && comicGenresJson == nil && comicTagsJson == nil && comicLanguagesJson == nil
    {
      return nil
    }
    return ComicMetadata(
      series: comicSeries,
      issueTitle: comicIssueTitle,
      volume: comicVolume,
      issueNumber: comicIssueNumber,
      writers: decodeMetadataValues(comicWritersJson),
      pencillers: decodeMetadataValues(comicPencillersJson),
      publishers: decodeMetadataValues(comicPublishersJson),
      genres: decodeMetadataValues(comicGenresJson),
      tags: decodeMetadataValues(comicTagsJson),
      languages: decodeMetadataValues(comicLanguagesJson)
    )
  }
}

extension LibraryGridRootEntity {
  fileprivate func bookMetadataOrNull() -> BookMetadata? {
    if bookAuthor == nil && bookAuthorsJson == nil && bookSeriesName == nil
      && bookPublishersJson == nil && bookGenresJson == nil && bookTagsJson == nil
      && bookLanguagesJson == nil
    {
      return nil
    }
    return BookMetadata(
      author: bookAuthor,
      authors: decodeMetadataValues(bookAuthorsJson),
      seriesName: bookSeriesName,
      publishers: decodeMetadataValues(bookPublishersJson),
      genres: decodeMetadataValues(bookGenresJson),
      tags: decodeMetadataValues(bookTagsJson),
      languages: decodeMetadataValues(bookLanguagesJson)
    )
  }
}

extension LibraryGridRoot {
  public func toMemberEntities() -> [LibraryRootMemberEntity] {
    memberItemIds.map {
      LibraryRootMemberEntity(
        rootId: root.id, itemId: $0,
        sourceType: root.sourceType.rawValue, libraryId: root.libraryId)
    }
  }
}

extension ReadableItem {
  public func toRootFacetEntities() -> [LibraryRootFacetEntity] {
    libraryRootFacetEntries().map {
      LibraryRootFacetEntity(
        rootId: id,
        sourceType: sourceType.rawValue, libraryId: libraryId,
        dimension: $0.dimension.rawValue, value: $0.value)
    }
  }
}

private func encodeMetadataValues(_ values: [String]?) -> String? {
  guard let values else { return nil }
  let normalized = distinctBy(values.map(trimmed).filter { !$0.isEmpty }) { textKey(rootLower($0)) }
  return normalized.isEmpty ? nil : normalized.joined(separator: "\u{001F}")
}

private func decodeMetadataValues(_ values: String?) -> [String] {
  guard let values else { return [] }
  return distinctBy(values.components(separatedBy: "\u{001F}").map(trimmed).filter { !$0.isEmpty })
  {
    textKey(rootLower($0))
  }
}
