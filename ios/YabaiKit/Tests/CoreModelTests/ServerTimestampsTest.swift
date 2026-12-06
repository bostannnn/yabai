import Foundation
import Testing

@testable import CoreModel

struct ServerTimestampsTest {
  let expected: Int64 = 1_793_875_320_000
  @Test("readsAnInstant")
  func readsAnInstant() throws {
    #expect("2026-11-05T10:42:00Z".toServerEpochMillisOrNull() == expected)
  }
  @Test("readsFractionalSecondsUpToSevenDigits")
  func readsFractionalSecondsUpToSevenDigits() throws {
    #expect("2026-11-05T10:42:00.1234567Z".toServerEpochMillisOrNull() == expected + 123)
  }
  @Test("readsAnOffset")
  func readsAnOffset() throws {
    #expect("2026-11-05T13:42:00+03:00".toServerEpochMillisOrNull() == expected)
  }
  @Test("readsALocalTimeAsUtc")
  func readsALocalTimeAsUtc() throws {
    #expect("2026-11-05T10:42:00".toServerEpochMillisOrNull() == expected)
    #expect("2026-11-05T10:42:00.5".toServerEpochMillisOrNull() == expected + 500)
  }
  @Test("trimsSurroundingSpace")
  func trimsSurroundingSpace() throws {
    #expect(" 2026-11-05T10:42:00Z\n".toServerEpochMillisOrNull() == expected)
  }
  @Test("returnsNullForNothingOrNonsense")
  func returnsNullForNothingOrNonsense() throws {
    for value: String? in [nil, "", "   ", "yesterday", "2026-11-05"] {
      #expect(value.toServerEpochMillisOrNull() == nil)
    }
  }
}
