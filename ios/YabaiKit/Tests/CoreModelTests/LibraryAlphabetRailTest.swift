import Foundation
import Testing

@testable import CoreModel

struct LibraryAlphabetRailTest {

  @Test("assembles sections with cumulative offsets, hash first, blanks unsectioned")
  func case1() throws {
    let sections = assembleLibraryAlphabetSections([
      LibraryAlphabetBucket(firstChar: "", count: 1),
      LibraryAlphabetBucket(firstChar: "1", count: 2),
      LibraryAlphabetBucket(firstChar: "a", count: 3),
      LibraryAlphabetBucket(firstChar: "b", count: 2),
    ])
    #expect(
      sections == [
        LibraryAlphabetSection(letter: "#", itemOffset: 1),
        LibraryAlphabetSection(letter: "A", itemOffset: 3),
        LibraryAlphabetSection(letter: "B", itemOffset: 6),
      ])
  }
  @Test("multiple non-letter buckets collapse to a single hash section at the first offset")
  func case2() throws {
    let sections = assembleLibraryAlphabetSections([
      LibraryAlphabetBucket(firstChar: "1", count: 2),
      LibraryAlphabetBucket(firstChar: "-", count: 1),
      LibraryAlphabetBucket(firstChar: "c", count: 4),
    ])
    #expect(
      sections == [
        LibraryAlphabetSection(letter: "#", itemOffset: 0),
        LibraryAlphabetSection(letter: "C", itemOffset: 3),
      ])
  }
  @Test("empty buckets produce no sections")
  func case3() throws {
    #expect(assembleLibraryAlphabetSections([]).isEmpty)
  }
}
