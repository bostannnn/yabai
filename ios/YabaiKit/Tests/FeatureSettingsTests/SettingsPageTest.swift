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
  @Test("a page that slides off closes only what is still open")
  @MainActor func test4() {
    let account = SettingsPage.sourceDetail(.KAVITA, .account)
    var live: SettingsPage? = account
    // The bindings of a page that is no longer refreshed: they keep the page they were made with.
    let stale = SettingsRoute(page: account, onPageChanged: { live = $0 }, current: { live })
    stale.presentsChild.wrappedValue = false
    #expect(live == .source(.KAVITA))
    stale.presentsPage.wrappedValue = false
    #expect(live == nil)
    // The Settings tab has closed everything, and then the pages report that they are gone.
    stale.presentsChild.wrappedValue = false
    stale.presentsPage.wrappedValue = false
    #expect(live == nil)
    live = .theme
    stale.presentsChild.wrappedValue = false
    #expect(live == .theme)
  }
}
private func save(_ page: SettingsPage?) -> String { page?.key ?? "" }
