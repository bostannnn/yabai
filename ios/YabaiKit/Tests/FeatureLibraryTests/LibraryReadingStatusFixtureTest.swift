import Foundation
import CoreModel
import Testing
@testable import FeatureLibrary

struct LibraryReadingStatusFixtureTest {
  struct Sample: Decodable {
    let fraction: Float
    let currentPage, pageCount: Int?
    let isFinished: Bool
    var value: ItemProgressSummary {
      .init(label: "", fraction: fraction, currentPage: currentPage, pageCount: pageCount, isFinished: isFinished)
    }
  }
  struct Case: Decodable {
    struct Input: Decodable {
      let progress: Sample?
      let issues: [Sample?]?
    }
    let name, output: String
    let input: Input
  }
  struct Fixture: Decodable { let functions: [String: [Case]] }

  @Test func kotlinFixtures() throws {
    let url = try #require(Bundle.module.url(forResource: "LibraryReadingStatus", withExtension: "json", subdirectory: "Fixtures"))
    let functions = try JSONDecoder().decode(Fixture.self, from: Data(contentsOf: url)).functions
    let books = try #require(functions["ItemProgressSummary.readingStatus"])
    let series = try #require(functions["seriesReadingStatus"])
    #expect(books.count == 10 && series.count == 100 && functions.count == 2)
    for book in books {
      let progress = book.input.progress?.value
      #expect(progress.readingStatus().rawValue == book.output, "\(book.name)")
    }
    for pair in series {
      let issues = try #require(pair.input.issues)
      #expect(seriesReadingStatus(issues.map { $0?.value }).rawValue == pair.output, "\(pair.name)")
    }
  }
}
