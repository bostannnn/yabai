import CoreCommon
import CoreModel
import Testing

@testable import FeatureNavigation

struct SourceOrderReorderTest {
  @Test("a full order is normalized so every source keeps a slot")
  func normalize() {
    let normalized = normalizeSourceOrder([.LOCAL, .STUMP])
    #expect(normalized[0] == .LOCAL)
    #expect(normalized[1] == .STUMP)
    #expect(normalized.count == SourceType.allCases.count)
    #expect(Set(normalized) == Set(SourceType.allCases))
  }
}
