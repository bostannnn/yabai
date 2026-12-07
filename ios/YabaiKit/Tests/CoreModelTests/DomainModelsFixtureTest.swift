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
      "ReadableItem.isKavitaSeriesContainer": { i in
        try ((i.value("item", ReadableItem.self)).isKavitaSeriesContainer()).fixtureJSON
      },
      "ReadableItem.isStumpSeriesContainer": { i in
        try ((i.value("item", ReadableItem.self)).isStumpSeriesContainer()).fixtureJSON
      },
      "ReadableItem.supportsManualReadStatusAction": { i in
        try ((i.value("item", ReadableItem.self)).supportsManualReadStatusAction()).fixtureJSON
      },
      "ReadableItem.kavitaSeriesGroupKey": { i in
        try ((i.value("item", ReadableItem.self)).kavitaSeriesGroupKey()).fixtureJSON
      },
      "ReadableItem.stumpSeriesGroupKey": { i in
        try ((i.value("item", ReadableItem.self)).stumpSeriesGroupKey()).fixtureJSON
      },
      "ReadableItem.comicSeriesPreferenceKey": { i in
        try ((i.value("item", ReadableItem.self)).comicSeriesPreferenceKey()).fixtureJSON
      },
      "ReadableItem.kavitaCatalogSeriesKey": { i in
        try ((i.value("item", ReadableItem.self)).kavitaCatalogSeriesKey()).fixtureJSON
      },
      "ReadableItem.belongsToKavitaSeries": { i in
        try ((i.value("item", ReadableItem.self)).belongsToKavitaSeries(i.value("seriesKey"))).fixtureJSON
      },
      "ReadableItem.belongsToStumpSeries": { i in
        try ((i.value("item", ReadableItem.self)).belongsToStumpSeries(i.value("seriesKey"))).fixtureJSON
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
      "kavitaSeriesContainerId": { i in
        try (kavitaSeriesContainerId(i.value("seriesKey"))).fixtureJSON
      },
      "stumpSeriesContainerId": { i in
        try (stumpSeriesContainerId(i.value("seriesKey"))).fixtureJSON
      },
      "buildKavitaSeriesContainer": { i in
        try (buildKavitaSeriesContainer(seriesKey: i.value("seriesKey"), issues: i.value("issues"))).fixtureJSON
      },
      "buildStumpSeriesContainer": { i in
        try (buildStumpSeriesContainer(seriesKey: i.value("seriesKey"), issues: i.value("issues"))).fixtureJSON
      },
    ])
  }
}
