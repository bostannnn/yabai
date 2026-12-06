import Foundation
import Testing

@testable import CoreModel

struct PublishedYearTest {

  @Test("a server date gives its year")
  func case1() throws {
    #expect(publishedYearOf("2021-05-04") == 2021)
    #expect(publishedYearOf("2012-03-14T00:00:00Z") == 2012)
  }
  @Test("a missing or placeholder date gives no year")
  func case2() throws {
    for value: String? in [nil, "", "0001-01-01T00:00:00", "n/a"] {
      #expect(publishedYearOf(value) == nil)
    }
  }
  @Test("only a Grimmory EPUB's page count is a printed length")
  func case3() throws {
    let grimmory = ReadableItem(
      id: "grimmory:item:1", sourceType: .GRIMMORY, libraryId: "grimmory:library:1", title: "Book",
      format: .EPUB, pageCount: 352)
    #expect(grimmory.printedPageCount() == 352)
    #expect(grimmory.copy { $0.sourceType = .KAVITA }.printedPageCount() == nil)
    #expect(grimmory.copy { $0.format = .PDF }.printedPageCount() == nil)
    #expect(grimmory.copy { $0.pageCount = 0 }.printedPageCount() == nil)
  }
}
