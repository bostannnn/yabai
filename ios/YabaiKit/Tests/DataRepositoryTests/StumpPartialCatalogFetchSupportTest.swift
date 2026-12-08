import CoreModel
import DataRepository
import DataStump
import Foundation
import Testing

struct StumpPartialCatalogFetchSupportTest {
  @Test("partial series detail failures preserve cached entries for affected stump series")
  func partialSeriesDetailFailuresPreserveCachedEntriesForAffectedStumpSeries() async throws {
    let writer = RecordingCatalogWriter(existingItems: [
      stumpItem("failed-old", "series-failed"), stumpItem("partial-old", "series-partial"),
      stumpItem("unrelated-old", "series-unrelated"),
    ])
    let seriesByLibraryId: ModelStringMap<[StumpSeriesEntry]> = [
      "library-1":
        [stumpSeries("series-ok"), stumpSeries("series-failed"), stumpSeries("series-partial")]
    ]
    let api = PartialFetchApi(
      series: { libraryId in seriesByLibraryId[libraryId] ?? [] },
      detail: { series in
        switch series.id {
        case "series-failed": throw TestError("detail failed for \(series.id)")
        case "series-ok":
          return StumpSeriesDetailResult(entries: [stumpEntry("ok-new", "series-ok")])
        case "series-partial":
          return StumpSeriesDetailResult(
            entries: [stumpEntry("partial-new", "series-partial", reset: true)],
            errors: [
              StumpGraphQlErrorDetail(
                message: "read history failed", path: ["seriesById", "media", "readHistory"])
            ])
        default: return StumpSeriesDetailResult(entries: [])
        }
      })
    let result = try await fetchStumpCatalogWithPartialSeriesRecovery(
      api: api, accessToken: "access-token",
      libraries: [stumpLibrary("library-1")], remoteCatalogWriter: writer, onProgress: { _, _ in })
    #expect(
      result.fetch.entries.map { $0.item.id } == [
        "stump:item:ok-new", "stump:item:partial-new", "stump:item:failed-old",
        "stump:item:partial-old",
      ])
    #expect(
      try #require(result.fetch.entries.first { $0.item.id == "stump:item:partial-new" })
        .isExplicitUnreadReset == false)
    #expect(result.warning?.failedSeriesCount == 1)
    #expect(result.warning?.incompleteSeriesCount == 1)
    #expect(result.warning?.preservedItemCount == 2)
    #expect(
      result.warning?.firstGraphQlMessage == "seriesById.media.readHistory: read history failed")
    #expect(
      try #require(result.fetch.entries.first { $0.item.id == "stump:item:failed-old" }).progress
        == nil)
  }
}
func stumpLibrary(_ id: String) -> Library {
  Library(
    id: SourceType.STUMP.remoteLibraryId(id), sourceType: .STUMP, title: "Library \(id)",
    remoteId: id, contentType: .COMICS)
}
func stumpSeries(_ id: String) -> StumpSeriesEntry {
  StumpSeriesEntry(id: id, libraryId: "library-1", title: "Series \(id)", coverUrl: nil)
}
func stumpEntry(_ id: String, _ series: String, reset: Bool = false) -> StumpMediaCatalogEntry {
  StumpMediaCatalogEntry(item: stumpItem(id, series), progress: nil, isExplicitUnreadReset: reset)
}
func stumpItem(_ id: String, _ series: String) -> ReadableItem {
  ReadableItem(
    id: SourceType.STUMP.remoteItemId(id), sourceType: .STUMP,
    libraryId: SourceType.STUMP.remoteLibraryId("library-1"),
    remoteId: id, remoteFileType: series, title: "Issue \(id)", format: .CBZ, pageCount: 24)
}
struct PartialFetchApi: StumpApi {
  var series: @Sendable (String) async throws -> [StumpSeriesEntry]
  var detail: @Sendable (StumpSeriesEntry) async throws -> StumpSeriesDetailResult
  func getSeries(accessToken: String, libraryId: String) async throws -> [StumpSeriesEntry] {
    try await series(libraryId)
  }
  func getSeriesDetailResult(accessToken: String, series: StumpSeriesEntry) async throws
    -> StumpSeriesDetailResult
  { try await detail(series) }
  func getSeriesDetail(accessToken: String, series: StumpSeriesEntry) async throws
    -> [StumpMediaCatalogEntry]
  { try await detail(series).entries }
  func login(username: String, password: String) async throws -> StumpSession {
    throw TestError("Not needed in test")
  }
  func refreshSession(refreshToken: String) async throws -> StumpSession {
    throw TestError("Not needed in test")
  }
  func getLibraries(accessToken: String) async throws -> [Library] {
    throw TestError("Not needed in test")
  }
  func getProgress(accessToken: String, mediaId: String, itemId: String, pageCount: Int?)
    async throws -> ReadingProgress?
  { throw TestError("Not needed in test") }
  func updatePagedProgress(accessToken: String, mediaId: String, pageIndex: Int) async throws {
    throw TestError("Not needed in test")
  }
  func markMediaComplete(accessToken: String, mediaId: String, isComplete: Bool, pageIndex: Int?)
    async throws
  { throw TestError("Not needed in test") }
  func downloadPageImage(accessToken: String, mediaId: String, pageIndex: Int) async throws -> Data
  { throw TestError("Not needed in test") }
  func downloadThumbnail(accessToken: String, mediaId: String) async throws -> Data {
    throw TestError("Not needed in test")
  }
  func downloadSeriesThumbnail(accessToken: String, seriesId: String) async throws -> Data {
    throw TestError("Not needed in test")
  }
  func downloadUrl(accessToken: String, url: String) async throws -> Data {
    throw TestError("Not needed in test")
  }
  func downloadMediaFile(accessToken: String, mediaId: String, destination: URL) async throws {
    throw TestError("Not needed in test")
  }
}
