import CoreModel
import Foundation
import Testing

@testable import FeatureSettings

struct ThemeSettingsPageTest {
  @Test("Follow device stays separate from Dark and Light")
  func followDeviceIsSeparate() {
    let ordered = themeTileGroups(ThemeMode.settingsEntries)
    let groups = Dictionary(uniqueKeysWithValues: ordered)
    #expect(ordered.map(\.0) == ["Device", "Dark", "Light"])
    #expect(groups["Device"] == [.system])
    #expect(groups["Light"]?.contains(.system) == false)
    #expect(groups.values.reduce(0) { $0 + $1.count } == ThemeMode.settingsEntries.count)
  }

  @Test func withoutWallpaperOnlyDarkThenLightAreShown() {
    let themes = ThemeMode.settingsEntries.filter { !$0.followsDevice }
    #expect(themeTileGroups(themes).map(\.0) == ["Dark", "Light"])
  }

  @Test func followDeviceResolvesPaperOrGraphiteAndLeavesPickedThemesAlone() {
    #expect(ThemeMode.system.appTheme(systemIsDark: false).id == .paper)
    #expect(ThemeMode.system.appTheme(systemIsDark: true).id == .graphite)
    #expect(ThemeMode.sepiaReading.appTheme(systemIsDark: true) == ThemeMode.sepiaReading.appTheme(systemIsDark: false))
  }

  @Test func bothDeviceThemesShowTheirTimeAndRing() {
    for dark in [false, true] {
      let tiles = ThemeTileGroup.groups(selected: .system, systemIsDark: dark).flatMap(\.tiles)
      #expect(tiles.filter { $0.ringWidth == 2 }.count == 2)
      #expect(tiles.first { $0.mode == .paper }?.partOfDay == "by day")
      #expect(tiles.first { $0.mode == .graphite }?.partOfDay == "by night")
      #expect(tiles.first { $0.selected }?.value == "In use now")
    }
    #expect(ThemeTileGroup.groups(selected: .paper, systemIsDark: false).flatMap(\.tiles).allSatisfy { $0.partOfDay == nil })
  }

  @Test func savedSystemStillFollowsDevice() {
    #expect(ThemeMode.fromStorageValue("system") == .system)
  }
}
