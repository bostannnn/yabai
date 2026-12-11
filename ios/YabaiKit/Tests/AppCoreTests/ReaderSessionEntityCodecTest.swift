import CoreDatabase
import CoreModel
import FeatureReaderComics
import FeatureReaderCore
import Testing

@testable import AppCore

struct ReaderSessionEntityCodecTest {
  // JSONObject assertions use the existing reader preference JSON codec; @testable replaces TestAccess.
  @Test("to snapshot prefers structured preferences json over legacy columns")
  func toSnapshotPrefersStructuredPreferencesJsonOverLegacyColumns() {
    let snapshot = ReaderSessionStateEntity(
      itemId: "comic-42", page: nil, pageCount: 18,
      readingDirection: "LTR", pageFitMode: "FitPage", spreadMode: "Auto",
      preferencesJson: ModelStringMap([
        ("readingDirection", "RTL"), ("pageFitMode", "FitWidth"), ("spreadMode", "Double"),
        ("customTheme", "sepia"),
      ]).toReaderPreferencesJson(), updatedAtEpochMillis: 1234
    ).toSnapshot()
    #expect(snapshot.itemId == "comic-42")
    #expect(snapshot.pageCount == 18)
    #expect(snapshot.preferences[ComicsReadingDirectionKey] == "RTL")
    #expect(snapshot.preferences[ComicsPageFitModeKey] == "FitWidth")
    #expect(snapshot.preferences[ComicsSpreadModeKey] == "Double")
    #expect(snapshot.preferences["customTheme"] == "sepia")
  }
  @Test("to snapshot falls back to legacy columns when preferences json is invalid")
  func toSnapshotFallsBackToLegacyColumnsWhenPreferencesJsonIsInvalid() {
    let snapshot = ReaderSessionStateEntity(
      itemId: "comic-legacy", page: nil, pageCount: 9,
      readingDirection: "RTL", pageFitMode: "FitHeight", spreadMode: "Single",
      preferencesJson: "{not-valid-json", updatedAtEpochMillis: 1234
    ).toSnapshot()
    #expect(snapshot.preferences[ComicsReadingDirectionKey] == "RTL")
    #expect(snapshot.preferences[ComicsPageFitModeKey] == "FitHeight")
    #expect(snapshot.preferences[ComicsSpreadModeKey] == "Single")
  }
  @Test("to entity mirrors core reader preferences into legacy columns and json")
  func toEntityMirrorsCoreReaderPreferencesIntoLegacyColumnsAndJson() {
    let entity = ReaderSessionSnapshot(
      itemId: "comic-7", pageCount: 22,
      preferences: [
        ComicsReadingDirectionKey: "RTL", ComicsPageFitModeKey: "FitHeight",
        ComicsSpreadModeKey: "Single", "customTheme": "night",
      ]
    ).toEntity(clock: { 999 })
    let json = entity.preferencesJson.toReaderPreferencesMap()
    #expect(entity.itemId == "comic-7")
    #expect(entity.page == nil)
    #expect(entity.pageCount == 22)
    #expect(entity.readingDirection == "RTL")
    #expect(entity.pageFitMode == "FitHeight")
    #expect(entity.spreadMode == "Single")
    #expect(json[ComicsReadingDirectionKey] == "RTL")
    #expect(json[ComicsPageFitModeKey] == "FitHeight")
    #expect(json[ComicsSpreadModeKey] == "Single")
    #expect(json["customTheme"] == "night")
    #expect(entity.updatedAtEpochMillis == 999)
  }
}
