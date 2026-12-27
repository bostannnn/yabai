import CoreModel
import Foundation
import Testing
@testable import FeatureLibrary

struct LibrarySeriesFixtureTest {
  private struct Fixture: Decodable { let series: [Series] }
  private struct Series: Decodable {
    let size, first, front: Int
    let form, kind, description: String
    let keepFront: Bool
    let time: Int64?
    let progress: [Progress]
    let next: Next?
    let stack: [Int]?
    let grid, missing: [Int]
    let batches: [Batch]
    let pile: [Book]

    func issue(_ index: Int) -> ReadableItem {
      let number = String(first + index)
      let token: String? = switch form {
      case "none": nil
      case "volume": "v" + number
      case "half": number + ".5"
      default: number
      }
      return .init(id: "i\(index)", sourceType: .KAVITA, libraryId: "library",
                   title: "Moth Parade " + number, format: .CBZ,
                   comicMetadata: .init(series: "Moth Parade",
                                        issueTitle: form == "named" ? "The Lamp " + number : nil,
                                        issueNumber: token))
    }
  }

  private struct Batch: Decodable {
    let indices: [Int]
    let active: Bool
    init(from decoder: any Decoder) throws {
      var row = try decoder.unkeyedContainer()
      indices = try row.decode([Int].self)
      active = try row.decode(Bool.self)
    }
  }

  private struct Progress: Decodable {
    let index: Int
    let summary: ItemProgressSummary
    init(from decoder: any Decoder) throws {
      var row = try decoder.unkeyedContainer()
      index = try row.decode(Int.self)
      let fraction = try row.decode(Float.self)
      let finished = try row.decode(Bool.self)
      let page = try row.decodeIfPresent(Int.self)
      let pages = try row.decodeIfPresent(Int.self)
      let at = try row.decode(Int64.self)
      summary = .init(label: "", fraction: fraction, currentPage: page, pageCount: pages,
                      lastReadAtEpochMillis: at, isFinished: finished)
    }
  }

  private struct Next: Decodable {
    let index: Int
    let started: Bool
    init(from decoder: any Decoder) throws {
      var row = try decoder.unkeyedContainer()
      index = try row.decode(Int.self)
      started = try row.decode(Bool.self)
    }
  }

  private struct Book: Decodable {
    let place, index: Int
    let time: Int64
    let title, action, spoken: String
    let line: String?
    let share: Float
    let parts: Int?
    let facts: [String]
    init(from decoder: any Decoder) throws {
      var row = try decoder.unkeyedContainer()
      place = try row.decode(Int.self)
      index = try row.decode(Int.self)
      time = try row.decode(Int64.self)
      title = try row.decode(String.self)
      line = try row.decodeIfPresent(String.self)
      share = try row.decode(Float.self)
      parts = try row.decodeIfPresent(Int.self)
      facts = try row.decode([String].self)
      action = try row.decode(String.self)
      spoken = try row.decode(String.self)
    }
  }

  @Test func kotlinSeries() throws {
    let url = try #require(Bundle.module.url(forResource: "LibrarySeries", withExtension: "json", subdirectory: "Fixtures"))
    let cases = try JSONDecoder().decode(Fixture.self, from: Data(contentsOf: url)).series
    #expect(cases.count == 201)
    for (number, sample) in cases.enumerated() {
      let issues = (0..<sample.size).map(sample.issue)
      let progress = ModelStringMap(sample.progress.map { ("i\($0.index)", $0.summary) })
      let local = ModelStringSet(issues.indices.filter { $0 % 3 == 1 }.map { issues[$0].id })
      let pages = ModelStringMap(issues.indices.filter { $0 % 2 == 0 }.map { ("i\($0)", 1000 + $0) })
      let next = librarySeriesNextIssue(issues: issues, progressByItemId: progress)
      #expect(next?.item.id == sample.next.map { "i\($0.index)" }, "case \(number)")
      #expect(next?.inProgress == sample.next?.started)
      #expect(librarySeriesFront(issues: issues, progressByItemId: progress)?.id == "i\(sample.front)")
      let stack = librarySeriesStack(issues: issues, progressByItemId: progress)
      #expect(stack.map { [$0.front.id] + $0.behind.map(\.id) } == sample.stack?.map { "i\($0)" })
      let grid = librarySeriesGrid(visible: issues, progressByItemId: progress, unreadFirst: true, searching: false)
      #expect(grid.map(\.id) == sample.grid.map { "i\($0)" })
      let missing = librarySeriesMissing(issues: issues, progress: progress, onDevice: local)
      #expect(missing.map(\.id) == sample.missing.map { "i\($0)" })
      try #require(sample.batches.count == 3)
      for (expected, count) in zip(sample.batches, [0, 1, missing.count]) {
        let queued = ModelStringSet(missing.prefix(count).map(\.id))
        let batch = librarySeriesDownloadBatch(missing: missing, queued: queued, active: [])
        #expect(batch.items.map(\.id) == expected.indices.map { "i\($0)" }, "case \(number)")
        #expect(batch.active == expected.active, "case \(number)")
      }
      #expect(librarySeriesKind(issues: issues).plural == sample.kind)
      let pile = librarySeriesPile(issues: issues, progressByItemId: progress, pageCountByItemId: pages) { _, _ in sample.time }
      #expect(pile.description == sample.description && pile.keepFront == sample.keepFront)
      #expect(pile.books.count == sample.pile.count)
      for (book, expected) in zip(pile.books, sample.pile) {
        #expect(book.item.id == "i\(expected.place)")
        #expect(book.entry.series?.index == expected.index)
        #expect(book.entry.lastReadAtEpochMillis == expected.time)
        let words = libraryPileWords(book, locale: Locale(identifier: "en_US"))
        #expect(words.title == expected.title && words.line == expected.line, "case \(number)")
        #expect(abs(words.share - expected.share) < 0.000001)
        #expect(words.series?.count == expected.parts)
        #expect(words.facts == expected.facts, "case \(number)")
        #expect(words.action == expected.action)
        #expect(words.spoken == expected.spoken, "case \(number)")
      }
    }
  }
}
