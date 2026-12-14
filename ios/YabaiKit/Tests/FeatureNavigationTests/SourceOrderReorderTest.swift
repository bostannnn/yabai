import CoreCommon
import CoreModel
import Testing

@testable import FeatureNavigation

struct SourceOrderReorderTest {
  @Test("a full order is normalized so every source keeps a slot")
  func normalize() {
    let normalized = normalizeSourceOrder([.LOCAL, .GRIMMORY])
    #expect(normalized[0] == .LOCAL)
    #expect(normalized[1] == .GRIMMORY)
    #expect(normalized.count == SourceType.allCases.count)
    #expect(Set(normalized) == Set(SourceType.allCases))
  }

  @MainActor @Test func sourceMenuMovesTheNamedSourceAndHonorsEdges() throws {
    var saved = [[SourceType]]()
    let state = SourceOrderSettingsState(sourceOrder: [.LOCAL, .GRIMMORY, .KAVITA]) {
      saved.append($0)
    }
    #expect(state.moves(for: .LOCAL).map(\.title) == ["Move down"])
    #expect(state.moves(for: .KAVITA).map(\.title) == ["Move up"])
    let up = try #require(state.moves(for: .GRIMMORY).first)
    up.action()
    up.action()
    #expect(saved == [[.GRIMMORY, .LOCAL, .KAVITA]])
    state.receive([.LOCAL])
    #expect(state.moves(for: .LOCAL).isEmpty)
    up.action()
    #expect(saved.count == 1)
  }
}
