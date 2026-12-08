import CoreModel
import Foundation
import Testing

@testable import FeatureSettings

struct ThemeSettingsPageTest {
  @Test("System Dynamic gets its own group, not Light")
  func test1() {
    let ordered = themeTileGroups(ThemeMode.settingsEntries)
    let groups = Dictionary(uniqueKeysWithValues: ordered)
    #expect(ordered.map(\.0) == ["Device", "Light", "Dark"])
    #expect(groups["Device"] == [.system])
    #expect(groups["Light"]?.contains(.system) == false)
    #expect(groups.values.reduce(0) { $0 + $1.count } == ThemeMode.settingsEntries.count)
  }
}
