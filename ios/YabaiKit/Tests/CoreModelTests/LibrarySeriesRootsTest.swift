import Foundation
import Testing

@testable import CoreModel

struct LibrarySeriesRootsTest {

  private func issue(
    _ id: String, _ libraryId: String, _ seriesId: String, _ title: String,
    _ source: SourceType = .KAVITA
  ) -> ReadableItem {
    ReadableItem(
      id: id, sourceType: source, libraryId: libraryId, remoteFileType: seriesId, title: title,
      format: .CBZ, kind: .COMIC, comicMetadata: ComicMetadata(series: "Series \(seriesId)"))
  }

  @Test("kavita comic issues collapse into one series container root")
  func case1() throws {
    let a1 = issue("kavita:item:1", "libA", "s1", "Series A #1")
    let a2 = issue("kavita:item:2", "libA", "s1", "Series A #2")
    let book = ReadableItem(
      id: "kavita:item:3", sourceType: .KAVITA, libraryId: "libA", title: "A Standalone Book",
      format: .EPUB, kind: .BOOK)
    let grouping = try deriveSeriesGrouping(sourceType: .KAVITA, items: [a1, a2, book])
    let rootIds = grouping.rootItems.map(\.id)
    #expect(Set(rootIds) == ["kavita:series:libA::s1", "kavita:item:3"])
    #expect(!rootIds.contains { $0 == "kavita:item:1" || $0 == "kavita:item:2" })
    let container = try #require(grouping.rootItems.first { $0.id == "kavita:series:libA::s1" })
    #expect(container.issueCount == 2)
    #expect(container.remoteId == "libA::s1")
    #expect(grouping.issuesBySeriesKey["libA::s1"] == [a1, a2])
  }
  @Test("distinct kavita series produce distinct container roots")
  func case2() throws {
    let s1 = issue("kavita:item:1", "libA", "s1", "One")
    let s2 = issue("kavita:item:2", "libA", "s2", "Two")
    let grouping = try deriveSeriesGrouping(sourceType: .KAVITA, items: [s1, s2])
    #expect(
      Set(grouping.rootItems.map(\.id)) == ["kavita:series:libA::s1", "kavita:series:libA::s2"])
    #expect(Set(grouping.issuesBySeriesKey.keys) == ["libA::s1", "libA::s2"])
  }
  @Test("stump comic issues collapse into one series container root")
  func case3() throws {
    let i1 = issue("stump:item:1", "libS", "sx", "X #1", .STUMP)
    let i2 = issue("stump:item:2", "libS", "sx", "X #2", .STUMP)
    let grouping = try deriveSeriesGrouping(sourceType: .STUMP, items: [i1, i2])
    #expect(grouping.rootItems.map(\.id) == ["stump:series:libS::sx"])
    #expect(grouping.rootItems.first?.issueCount == 2)
    #expect(grouping.issuesBySeriesKey["libS::sx"] == [i1, i2])
  }
  @Test("empty input yields empty grouping")
  func case4() throws {
    let grouping = try deriveSeriesGrouping(sourceType: .KAVITA, items: [])
    #expect(grouping.rootItems.isEmpty)
    #expect(grouping.issuesBySeriesKey.isEmpty)
  }
}
