import CoreModel
import Foundation
import Testing

@testable import FeatureLibrary

struct LibraryNavigationControlsTest {
  @Test("alphabet sections group numeric and symbolic titles under hash") func test1() throws {
    let sections = alphabetNavigationSections(sectionKeys: ["B", "#", "A", "#", "Ж"])

    libraryAssertEqual(["#", "A", "B", "Ж"], sections)
    libraryAssertEqual("#", "3 Devils".filterLetter { $0 })
    libraryAssertEqual("#", "...And Then Emily Was Gone".filterLetter { $0 })
    libraryAssertEqual("A", "akira".filterLetter { $0 })
  }

  @Test("section starts preserve first item for each section") func test2() throws {
    let starts = alphabetSectionStarts(sectionKeys: ["#", "A", "A", "B", "B"])

    libraryAssertEqual(["#": 0, "A": 1, "B": 3], starts)
  }

  @Test("active section ignores leading grid content") func test3() throws {
    let sections = ["#", "A", "B"]

    libraryAssertEqual(
      nil,
      activeAlphabetSection(
        sectionKeys: sections, firstVisibleItemIndex: 1, leadingContentItemCount: 2))
    libraryAssertEqual(
      "#",
      activeAlphabetSection(
        sectionKeys: sections, firstVisibleItemIndex: 2, leadingContentItemCount: 2))
    libraryAssertEqual(
      "B",
      activeAlphabetSection(
        sectionKeys: sections, firstVisibleItemIndex: 4, leadingContentItemCount: 2))
  }

  @Test("back to top appears after two grid rows") func test4() throws {
    #expect(
      !(shouldShowLibraryBackToTop(
        firstVisibleItemIndex: 8, firstVisibleItemScrollOffset: 0, leadingContentItemCount: 2,
        columnCount: 4)))
    #expect(
      shouldShowLibraryBackToTop(
        firstVisibleItemIndex: 1, firstVisibleItemScrollOffset: 1, leadingContentItemCount: 2,
        columnCount: 4))
    #expect(
      shouldShowLibraryBackToTop(
        firstVisibleItemIndex: 10, firstVisibleItemScrollOffset: 0, leadingContentItemCount: 2,
        columnCount: 4))
  }
}
