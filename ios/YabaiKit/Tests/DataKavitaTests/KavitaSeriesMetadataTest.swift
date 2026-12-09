import CoreModel
import Foundation
import Testing

@testable import DataKavita

struct KavitaSeriesMetadataTest {
  @Test("series metadata reads the series' own genres, tags and people") func metadata()
    async throws
  {
    let http = HTTPFixture { request in
      expectRequest(request, "GET", "http://kavita.example/api/Series/metadata?seriesId=12")
      return StubReply(
        #"{"id":3,"seriesId":12,"summary":"A long war.","genres":[{"id":1,"title":"Science Fiction"},{"id":2,"title":" Fantasy "}],"tags":[{"id":4,"title":"Space Opera"},{"id":5,"title":"space opera"}],"writers":[{"id":7,"name":"Brian K. Vaughan"}],"pencillers":[{"id":8,"name":"Fiona Staples"}],"publishers":[{"id":9,"name":"Image"}],"language":"en","genresLocked":true}"#
      )
    }
    let metadata = try await http.api.getSeriesMetadata(accessToken: "token", seriesId: "12")
    #expect(
      metadata
        == KavitaSeriesMetadata(
          summary: "A long war.", genres: ["Science Fiction", "Fantasy"], tags: ["Space Opera"],
          writers: ["Brian K. Vaughan"], pencillers: ["Fiona Staples"], publishers: ["Image"],
          languages: ["en"]))
    #expect(
      try await http.api.getSeriesSummary(accessToken: "token", seriesId: "12") == "A long war.")
  }
  @Test("a book carries its own genres and tags and the series' ones") func chapterFacets() throws {
    let series = seriesEntry().withMetadata(
      KavitaSeriesMetadata(
        genres: ["Fantasy", "Mystery"], tags: ["Found Family"], writers: ["Series Writer"]))
    let entry = KavitaSeriesDetailDto(chapters: [
      KavitaChapterDto(
        id: 21, pages: 300, writers: [KavitaPersonDto(name: "Book Writer")],
        genres: [KavitaGenreTagDto(title: "fantasy"), KavitaGenreTagDto(title: "Romance")])
    ]).toCatalogEntries(series: series).single()
    let metadata = try #require(entry.item.comicMetadata)
    #expect(metadata.genres == ["fantasy", "Romance", "Mystery"])
    #expect(metadata.tags == ["Found Family"])
    #expect(metadata.writers == ["Book Writer"])
  }
  @Test("metadata adds to the series without repeating what it has") func merging() {
    let series = seriesEntry().copy { $0.genres = ["Fantasy"] }.withMetadata(
      KavitaSeriesMetadata(genres: ["FANTASY", "Horror"], languages: ["en"]))
    #expect(series.genres == ["Fantasy", "Horror"])
    #expect(series.languages == ["en"])
  }
  private func seriesEntry() -> KavitaSeriesEntry {
    KavitaSeriesEntry(
      id: "12", libraryId: "5", title: "Saga", format: .EPUB, addedAtEpochMillis: nil, coverUrl: nil
    )
  }
}
