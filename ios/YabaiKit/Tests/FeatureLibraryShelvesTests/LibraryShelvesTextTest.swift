import Foundation
import Testing

@testable import FeatureLibraryShelves

struct LibraryShelvesTextTest {
  @Test("a book finished more than a week ago shows the date as the book page writes it")
  func oldDate() throws {
    let finished = shelfFinished(try shelfMillis("2026-10-17T21:00:00Z"))
    let now = try shelfMillis("2026-10-25T17:00:00Z")
    #expect(
      finished.tileMetaText(nowEpochMillis: now, zone: .gmt, locale: Locale(identifier: "en_GB"))
        == "17 Oct")
  }
  @Test("a book finished in another year shows the year") func anotherYear() throws {
    let finished = shelfFinished(try shelfMillis("2025-12-30T09:00:00Z"))
    let now = try shelfMillis("2026-01-20T09:00:00Z")
    #expect(
      finished.tileMetaText(nowEpochMillis: now, zone: .gmt, locale: Locale(identifier: "en_GB"))
        == "30 Dec 2025")
  }
}

struct LibraryShelvesRelativeTextAddedTest {
  @Test("Added: relative minute, hour and named-day labels match Android English") func relative() {
    let now: Int64 = 1_800_000_000_000
    let locale = Locale(identifier: "en_GB")
    #expect(shelfFinished(now).tileMetaText(nowEpochMillis: now, locale: locale) == "0 min ago")
    #expect(
      shelfFinished(now - 90_000).tileMetaText(nowEpochMillis: now, locale: locale) == "1 min ago")
    #expect(
      shelfFinished(now - 5_400_000).tileMetaText(nowEpochMillis: now, locale: locale) == "1 hr ago"
    )
    #expect(
      shelfFinished(now - 86_400_000).tileMetaText(nowEpochMillis: now, locale: locale)
        == "Yesterday")
    #expect(
      shelfFinished(now - 3 * 86_400_000).tileMetaText(nowEpochMillis: now, locale: locale)
        == "3 days ago")
    #expect(
      shelfFinished(now + 90_000).tileMetaText(nowEpochMillis: now, locale: locale) == "In 1 min")
  }

  @Test("Added (review P2): under a minute stays in the past outside English")
  func russianZeroMinutesStayPast() {
    let now: Int64 = 1_800_000_000_000
    let locale = Locale(identifier: "ru_RU")
    for elapsed: Int64 in [0, 30_000, 59_999] {
      #expect(
        shelfFinished(now - elapsed).tileMetaText(nowEpochMillis: now, locale: locale)
          == "0 мин. назад")
    }
  }

  @Test("Added (review P3): minutes use Android's short style outside English")
  func russianMinutesUseShortStyle() {
    let now: Int64 = 1_800_000_000_000
    let locale = Locale(identifier: "ru_RU")
    #expect(
      shelfFinished(now - 90_000).tileMetaText(nowEpochMillis: now, locale: locale)
        == "1 мин. назад")
  }
}
