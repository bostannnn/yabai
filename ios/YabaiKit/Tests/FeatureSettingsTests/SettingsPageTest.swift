import CoreModel
import Foundation
import Testing

@testable import FeatureSettings

struct SettingsPageTest {
  @Test("every page survives a save and restore through its key")
  func test1() {
    let pages: [SettingsPage] =
      [.theme, .filterChips, .drawerOrder, .syncStatus, .licenses]
      + SourceType.allCases.map(SettingsPage.source)
    for page in pages {
      #expect(SettingsPage.fromKey(page.key) == page)
      #expect(SettingsPage.fromKey(save(page)) == page)
    }
  }
  @Test("the hub saves as an empty key and unknown keys restore to the hub")
  func test2() {
    #expect(save(nil) == "")
    #expect(SettingsPage.fromKey("") == nil)
    #expect(SettingsPage.fromKey(nil) == nil)
    #expect(SettingsPage.fromKey("source:NOPE") == nil)
    #expect(SettingsPage.fromKey("garbage") == nil)
  }
}
private func save(_ page: SettingsPage?) -> String { page?.key ?? "" }
