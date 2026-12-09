import CoreModel
import Foundation
import Testing
import YabaiUI

@testable import FeatureLibrary

struct LibraryRatingBadgeStateTest {
  @Test("rating badge state formats half star ratings") func test0() throws {
    let state = ratingBadgeState(7)

    libraryAssertEqual("3.5", state.label)
    libraryAssertEqual("Rated 3.5", state.contentDescription)
  }

  @Test("rating badge state clamps unsupported values") func test1() throws {
    libraryAssertEqual("0.5", ratingBadgeState(0).label)
    libraryAssertEqual("5.0", ratingBadgeState(12).label)
  }
}
