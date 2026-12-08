import CoreModel
import CoreNetwork
import Foundation
import Testing

@testable import DataStump

struct StumpDtosTest {
  @Test("series detail maps metadata facets onto media entries")
  func seriesDetailMapsMetadataFacetsOntoMediaEntries() throws {
    let cover = "https://stump.example/api/v2/series/series-1/thumbnail"
    let series = StumpSeriesEntry(
      id: "series-1", libraryId: "library-1", title: "Saga", coverUrl: cover)
    let entries = StumpSeriesDetailDto(
      metadata: StumpSeriesMetadataDto(publisher: "Image", genres: ["Sci-Fi"]),
      tags: [StumpTagDto(name: "Space Opera")],
      media: [
        StumpMediaNodeDto(
          id: "media-1", extension: "cbz",
          metadata: StumpMediaMetadataDto(
            title: "Issue 1", publisher: "Image", genres: ["Sci-Fi"], language: "English"),
          tags: [StumpTagDto(name: "Space Opera")])
      ]
    ).toCatalogEntries(baseUrl: "https://stump.example", series: series)
    #expect(entries.count == 1)
    let entry = try #require(entries.first)
    #expect(entry.item.comicMetadata?.publishers == ["Image"])
    #expect(entry.item.comicMetadata?.genres == ["Sci-Fi"])
    #expect(entry.item.comicMetadata?.tags == ["Space Opera"])
    #expect(entry.item.comicMetadata?.languages == ["English"])
    #expect(entry.item.seriesCoverUrl == cover)
  }
  @Test("active read progress keeps fractional stump percentages")
  func activeReadProgressKeepsFractionalStumpPercentages() throws {
    let progress = try #require(active("0.75"))
    #expect(progress.page == 2)
    #expect(abs((progress.percent ?? 0) - 0.75) < 0.0001)
    #expect(!progress.isFinished)
  }
  @Test("active read progress accepts whole-number stump percentages")
  func activeReadProgressAcceptsWholeNumberStumpPercentages() throws {
    let progress = try #require(active("75"))
    #expect(abs((progress.percent ?? 0) - 0.75) < 0.0001)
  }
  @Test("active read progress treats ambiguous whole-number one as one percent before final page")
  func activeReadProgressTreatsAmbiguousWholeNumberOneAsOnePercentBeforeFinalPage() throws {
    let progress = try #require(active("1"))
    #expect(abs((progress.percent ?? 0) - 0.01) < 0.0001)
    #expect(!progress.isFinished)
  }
  @Test("finished read history maps to finished progress")
  func finishedReadHistoryMapsToFinishedProgress() throws {
    let progress = try #require(
      StumpMediaProgressDto(readHistory: [
        StumpFinishedReadingSessionDto(completedAt: "2026-04-02T12:00:00Z")
      ])
      .toReadingProgress(itemId: "stump:item-1", pageCount: 10))
    #expect(progress.page == 9)
    #expect(abs((progress.percent ?? 0) - 1) < 0.0001)
    #expect(progress.isFinished)
    #expect(progress.updatedAtEpochMillis == 1_775_131_200_000)
  }
  @Test("newer finished read history wins over stale active progress")
  func newerFinishedReadHistoryWinsOverStaleActiveProgress() throws {
    let progress = try #require(active("0.3", history: "2026-04-02T12:00:00Z"))
    #expect(progress.page == 9)
    #expect(abs((progress.percent ?? 0) - 1) < 0.0001)
    #expect(progress.isFinished)
  }
  @Test("newer active progress wins over old finished read history")
  func newerActiveProgressWinsOverOldFinishedReadHistory() throws {
    let progress = try #require(
      active("0.3", updated: "2026-04-02T12:00:00Z", history: "2026-04-01T12:00:00Z"))
    #expect(progress.page == 2)
    #expect(abs((progress.percent ?? 0) - 0.3) < 0.0001)
    #expect(!progress.isFinished)
  }
  @Test("missing stump progress marks catalog entry as explicit unread reset")
  func missingStumpProgressMarksCatalogEntryAsExplicitUnreadReset() throws {
    let entries = StumpSeriesDetailDto(media: [
      StumpMediaNodeDto(
        id: "media-1", extension: "cbz",
        metadata: StumpMediaMetadataDto(title: "Issue 1"))
    ]).toCatalogEntries(
      baseUrl: "https://stump.example",
      series: StumpSeriesEntry(id: "series-1", libraryId: "library-1", title: "Saga", coverUrl: nil)
    )
    #expect(entries.count == 1)
    let entry = try #require(entries.first)
    #expect(entry.progress == nil)
    #expect(entry.isExplicitUnreadReset)
  }
  private func active(
    _ percent: String, updated: String = "2026-04-01T12:00:00Z", history: String? = nil
  ) -> ReadingProgress? {
    StumpMediaProgressDto(
      readProgress: StumpActiveReadingSessionDto(
        page: 3, percentageCompleted: .number(percent), updatedAt: updated),
      readHistory: history.map { [StumpFinishedReadingSessionDto(completedAt: $0)] }
    )
    .toReadingProgress(itemId: "stump:item-1", pageCount: 10)
  }
}
