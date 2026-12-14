import Foundation
import Testing
@testable import CoreModel

struct DomainModelsFixtureTest {
  @Test(.enabled(if: fixtureExists("DomainModels")))
  func kotlinFixtures() throws {
    try runFixtures("DomainModels", handlers: [
      "ReadableItem.libraryPrimaryText": { i in
        try ((i.value("item", ReadableItem.self)).libraryPrimaryText()).fixtureJSON
      },
      "ReadableItem.librarySecondaryText": { i in
        try ((i.value("item", ReadableItem.self)).librarySecondaryText()).fixtureJSON
      },
      "ReadableItem.libraryDisplayLabel": { i in
        try ((i.value("item", ReadableItem.self)).libraryDisplayLabel()).fixtureJSON
      },
      "ReadableItem.isSeriesContainer": { i in
        try ((i.value("item", ReadableItem.self)).isSeriesContainer()).fixtureJSON
      },
      "ReadableItem.supportsManualReadStatusAction": { i in
        try ((i.value("item", ReadableItem.self)).supportsManualReadStatusAction()).fixtureJSON
      },
      "ReadableItem.seriesGroupKey": { i in
        try ((i.value("item", ReadableItem.self)).seriesGroupKey()).fixtureJSON
      },
      "ReadableItem.comicSeriesPreferenceKey": { i in
        try ((i.value("item", ReadableItem.self)).comicSeriesPreferenceKey()).fixtureJSON
      },
      "ReadableItem.kavitaCatalogSeriesKey": { i in
        try ((i.value("item", ReadableItem.self)).kavitaCatalogSeriesKey()).fixtureJSON
      },
      "ReadableItem.belongsToSeries": { i in
        try ((i.value("item", ReadableItem.self)).belongsToSeries(i.value("seriesKey"))).fixtureJSON
      },
      "SourceType.remoteLibraryId": { i in
        try ((i.value("sourceType", SourceType.self)).remoteLibraryId(i.value("remoteId"))).fixtureJSON
      },
      "SourceType.remoteItemId": { i in
        try ((i.value("sourceType", SourceType.self)).remoteItemId(i.value("remoteId"))).fixtureJSON
      },
      "remoteItemSourceType": { i in
        try (remoteItemSourceType(i.value("itemId"))).fixtureJSON
      },
      "seriesContainerId": { i in
        try (seriesContainerId(sourceType: i.value("sourceType"), seriesKey: i.value("seriesKey"))).fixtureJSON
      },
      "buildSeriesContainer": { i in
        try (buildSeriesContainer(sourceType: i.value("sourceType"), seriesKey: i.value("seriesKey"), issues: i.value("issues"))).fixtureJSON
      },
    ])
  }
}
