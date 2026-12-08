import CoreModel
import Foundation
import Testing

@testable import FeatureSettings

struct SettingsFormattingTest {
  @Test("moments read as today, yesterday, a day, or a day in another year")
  func test1() {
    let now = settingsTestMoment(2026, 10, 23, 12, 0)
    #expect(formatSettingsMoment(settingsTestMoment(2026, 10, 23, 10, 42), now) == "today at 10:42")
    #expect(
      formatSettingsMoment(settingsTestMoment(2026, 10, 22, 21, 10), now) == "yesterday at 21:10")
    #expect(formatSettingsMoment(settingsTestMoment(2026, 10, 20, 9, 14), now) == "20 Oct at 09:14")
    #expect(formatSettingsMoment(settingsTestMoment(2025, 10, 20, 9, 14), now) == "20 Oct 2025")
  }
  @Test("a host drops the scheme and the trailing slash")
  func test2() {
    #expect(settingsHostLabel("http://192.168.50.60:5000/") == "192.168.50.60:5000")
    #expect(settingsHostLabel(" https://books.example.org ") == "books.example.org")
  }
}
