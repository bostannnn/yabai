import Testing
@testable import CoreModel

struct LibraryPanelScanTests {
  @Test func onlyLastOfFiveScansReachesLastBook() async throws {
    let books = (0..<12).map {
      ReadableItem(id: String($0), sourceType: .LOCAL, libraryId: "lib", title: "Apple \($0)", format: .PDF)
    }
    var finished: [String] = []
    for query in ["a", "ap", "app", "appl", "apple"] {
      let scan = Task {
        var index = LibrarySearchIndex.Incremental(books)
        var visits = 0
        do {
          _ = try index.matches(query: query, tieBreaker: nil) {
            visits += 1
            if visits == 2 && query != "apple" { withUnsafeCurrentTask { $0?.cancel() } }
          }
          #expect(query == "apple")
        } catch is CancellationError {
          #expect(visits == 2)
        }
        return visits
      }
      if try await scan.value == books.count { finished.append(query) }
    }
    #expect(finished == ["apple"])
  }
}
