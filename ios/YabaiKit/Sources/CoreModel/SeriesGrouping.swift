// Port of SeriesGrouping.kt. Policy identity matches Kotlin's ordinary class.
import Foundation

public final class SeriesGrouping: Hashable, Sendable {
  let containerIdPrefix: String
  let coverUrl: @Sendable (ReadableItem) -> String?
  let usesRemoteFileId: Bool
  let includesLocations: Bool

  init(containerIdPrefix: String, coverUrl: @escaping @Sendable (ReadableItem) -> String?,
       usesRemoteFileId: Bool, includesLocations: Bool) {
    self.containerIdPrefix = containerIdPrefix
    self.coverUrl = coverUrl
    self.usesRemoteFileId = usesRemoteFileId
    self.includesLocations = includesLocations
  }
  public static func == (lhs: SeriesGrouping, rhs: SeriesGrouping) -> Bool { lhs === rhs }
  public func hash(into hasher: inout Hasher) { hasher.combine(ObjectIdentifier(self)) }
}

let KavitaSeriesGrouping = SeriesGrouping(
  containerIdPrefix: "\(rootLower(SourceType.KAVITA.rawValue)):series:",
  coverUrl: { $0.kavitaSeriesCoverUrl() ?? $0.coverUrl },
  usesRemoteFileId: false, includesLocations: true)

/// Kotlin first() throws NoSuchElementException; requireNotNull throws IllegalArgumentException.
public enum SeriesContainerError: Error { case emptyIssues, missingSeriesGrouping }

public func buildSeriesContainer(sourceType: SourceType, seriesKey: String, issues: [ReadableItem])
  throws -> ReadableItem
{
  guard let grouping = sourceType.profile.seriesGrouping else {
    throw SeriesContainerError.missingSeriesGrouping
  }
  guard let first = issues.first else { throw SeriesContainerError.emptyIssues }
  // Only these five facets survive on the container. Normalizing the concatenation
  // once keeps the first trimmed spelling across books and comics in issue order.
  var publishers = [String](), genres = [String](), tags = [String]()
  var languages = [String](), locations = [String]()
  var added: Int64?
  var year: Int?
  for issue in issues {
    if let book = issue.bookMetadata {
      publishers += book.publishers
      genres += book.genres
      tags += book.tags
      languages += book.languages
    }
    if let comic = issue.comicMetadata {
      publishers += comic.publishers
      genres += comic.genres
      tags += comic.tags
      languages += comic.languages
      if grouping.includesLocations { locations += comic.locations }
    }
    if let time = issue.addedAtEpochMillis { added = max(added ?? time, time) }
    if let value = issue.publishedYear { year = min(year ?? value, value) }
  }
  func firstNonblank(_ value: (ReadableItem) -> String?) -> String? {
    for issue in issues {
      if let match = nonblank(value(issue)) { return match }
    }
    return nil
  }
  let title = firstNonblank { $0.comicMetadata?.series } ?? first.title
  return ReadableItem(
    id: try seriesContainerId(sourceType: sourceType, seriesKey: seriesKey),
    sourceType: sourceType, libraryId: first.libraryId, remoteId: seriesKey,
    remoteFileId: grouping.usesRemoteFileId ? first.remoteFileType : nil,
    title: title, format: first.format, kind: .COMIC,
    coverUrl: grouping.coverUrl(first),
    description: firstNonblank(\.description),
    addedAtEpochMillis: added,
    publishedYear: year, issueCount: issues.count,
    comicMetadata: ComicMetadata(
      series: title, issueTitle: comicCountLabel(
        count: issues.count, volumes: issues.contains { $0.comicMetadata?.volumeNumber() != nil }),
      publishers: normalizedMetadataValues(publishers), genres: normalizedMetadataValues(genres),
      tags: normalizedMetadataValues(tags),
      languages: normalizedMetadataValues(languages),
      locations: normalizedMetadataValues(locations))
  )
}

extension ReadableItem {
  fileprivate func kavitaSeriesCoverUrl() -> String? {
    guard let seriesId = nonblank(remoteFileType), let cover = nonblank(coverUrl),
      let range = cover.range(of: "/api/Image/", options: .literal),
      let base = nonblank(String(cover[..<range.lowerBound]))
    else { return nil }
    let key = cover.range(of: "apiKey=", options: .literal).flatMap {
      nonblank(String(cover[$0.upperBound...].prefix { $0 != "&" }))
    }
    return String(base.reversed().drop(while: { $0 == "/" }).reversed())
      + "/api/Image/series-cover?seriesId=" + seriesId + (key.map { "&apiKey=\($0)" } ?? "")
  }
}
