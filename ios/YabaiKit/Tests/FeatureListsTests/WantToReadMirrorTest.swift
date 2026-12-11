import CoreModel
import Testing

@testable import FeatureLists

struct WantToReadMirrorTest {
  func series(_ item: ReadableItem) -> String? {
    let ids: ModelStringMap<String> = ["a1": "7", "a2": "7", "b1": "9"]
    return ids[item.id]
  }
  @Test("adding books puts each of their series on the server once") func adding() {
    #expect(
      wantToReadSeriesChange(
        [issue("a1"), issue("a2"), local("x")], added: true,
        remaining: [], seriesIdOf: series) == ["7"])
  }
  @Test("a series comes off only once none of its books is left") func removing() {
    #expect(
      wantToReadSeriesChange(
        [issue("a1")], added: false, remaining: [issue("a2"), issue("b1")],
        seriesIdOf: series
      ).isEmpty)
    #expect(
      wantToReadSeriesChange(
        [issue("a1"), issue("a2")], added: false, remaining: [issue("b1")],
        seriesIdOf: series) == ["7"])
  }
  private func issue(_ id: String) -> ReadableItem {
    ReadableItem(id: id, sourceType: .KAVITA, libraryId: "k", title: id, format: .CBZ)
  }
  private func local(_ id: String) -> ReadableItem {
    ReadableItem(id: id, sourceType: .LOCAL, libraryId: "l", title: id, format: .EPUB)
  }
}
