import CoreModel
import Foundation
import Testing

@testable import FeatureLibrary

struct LibrarySearchReadStateTest {

  @Test("a search result says where its reading stands") func test1() throws {
    libraryAssertNil(try librarySearchReadState(progress: nil))
    libraryAssertNil(
      try librarySearchReadState(progress: ItemProgressSummary(label: "", fraction: 0.002)))
    libraryAssertEqual(
      "12% read", try librarySearchReadState(progress: ItemProgressSummary(label: "", fraction: 0.12)))
    libraryAssertEqual(
      "Finished",
      try librarySearchReadState(
        progress: ItemProgressSummary(label: "", fraction: 1, isFinished: true)))
  }
}
