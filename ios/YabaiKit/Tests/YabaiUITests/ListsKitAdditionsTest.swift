import SwiftUI
import Testing

@testable import YabaiUI

@MainActor struct ListsKitAdditionsTest {
  @Test func addedListStylesAndNativeMenuReason() {
    #expect(AppListCoverDefaults.titleStyle.size == 14)
    #expect(AppListCoverDefaults.underWayTitleStyle.size == 24)
    let action = AppContextAction(
      id: "edit", title: "Edit", supporting: "Someone else's: read-only", enabled: false
    ) {}
    #expect(!action.enabled && action.supporting == "Someone else's: read-only")
    _ = AppNativeMenu(
      "New list", icon: .Add, sections: [.init(id: "new", title: "", actions: [action])])
  }
  @Test func addedListNumberBadgeRenders() throws {
    let renderer = ImageRenderer(content: AppListNumberBadge(14).appTheme(DesignTokens.graphite))
    let image = try #require(renderer.cgImage)
    #expect(image.width > 14 && image.height > 10)
  }
}
