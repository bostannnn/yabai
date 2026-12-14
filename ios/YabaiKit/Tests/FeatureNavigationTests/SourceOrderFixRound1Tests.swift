#if os(macOS)
  import AppKit
  import CoreModel
  import SwiftUI
  import Testing
  import YabaiUI

  @testable import FeatureNavigation

  @MainActor struct SourceOrderFixRound1Tests {
    @Test func replacementDuringDragKeepsLocalOrderAndCallsNewHost() throws {
      let order: [SourceType] = [.KAVITA, .GRIMMORY, .LOCAL]
      var old = 0
      var edits: [[SourceType]] = []
      let group = SourceOrderSettingsGroup(sourceOrder: order) { _ in old += 1 }
      let state = try #require(
        Mirror(reflecting: group).descendant("_reorder") as? State<AppReorderState>)
      let drag = state.wrappedValue
      let host = NSHostingView(rootView: group)
      host.frame = CGRect(x: 0, y: 0, width: 393, height: 600)
      host.layoutSubtreeIfNeeded()
      drag.onMove(0, 1)
      host.rootView = SourceOrderSettingsGroup(sourceOrder: order) { edits.append($0) }
      host.layoutSubtreeIfNeeded()
      drag.onMove(1, 2)
      #expect(old == 1)
      #expect(edits == [[.GRIMMORY, .LOCAL, .KAVITA]])
    }
  }
#endif
