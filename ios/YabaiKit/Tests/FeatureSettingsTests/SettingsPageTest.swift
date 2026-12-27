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
      + SourceTopic.allCases.map { .sourceDetail(.KAVITA, $0) }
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
    #expect(SettingsPage.fromKey("source_covers:NOPE") == nil)
    #expect(SettingsPage.fromKey("garbage") == nil)
  }
  @Test("back from a server's detail page returns to the server")
  func test3() {
    for topic in SourceTopic.allCases {
      let page = SettingsPage.sourceDetail(.GRIMMORY, topic)
      #expect(page.parent == .source(.GRIMMORY) && page.title == topic.title)
    }
    #expect(SettingsPage.source(.GRIMMORY).parent == nil)
  }
  @Test("a page and what it opens are two steps of the tab's path")
  func test4() {
    #expect(SettingsStep.open(for: nil).isEmpty)
    #expect(SettingsStep.open(for: .theme) == [.page])
    #expect(SettingsStep.open(for: .source(.KAVITA)) == [.page])
    #expect(SettingsStep.open(for: .sourceDetail(.KAVITA, .account)) == [.page, .child])
    #expect(SettingsStep.open(for: .license("Manrope")) == [.page, .child])
  }
}
private func save(_ page: SettingsPage?) -> String { page?.key ?? "" }
