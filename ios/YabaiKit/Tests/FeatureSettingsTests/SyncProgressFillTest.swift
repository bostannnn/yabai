import CoreModel
import Foundation
import Testing

@testable import FeatureSettings

struct SyncProgressFillTest {
  @Test("the bar moves until a step can count its work")
  func test1() {
    #expect(syncProgressFillAfter(current: nil, reported: nil) == nil)
    #expect(syncProgressFillAfter(current: nil, reported: 0.02) == 0.02)
  }
  @Test("a retried step doesn't send the fill back")
  func test2() {
    #expect(syncProgressFillAfter(current: 0.95, reported: 0.08) == 0.95)
    #expect(syncProgressFillAfter(current: 0.95, reported: 0.96) == 0.96)
  }
  @Test("a step that can't count keeps the fill")
  func test3() {
    #expect(syncProgressFillAfter(current: 0.4, reported: nil) == 0.4)
  }
  @Test("the fill stays within the bar")
  func test4() {
    #expect(syncProgressFillAfter(current: nil, reported: 1.4) == 1)
  }
}
