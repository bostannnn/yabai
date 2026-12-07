import Foundation
import Testing
@testable import CoreModel

struct ComicVolumeNamesFixtureTest {
  @Test(.enabled(if: fixtureExists("ComicVolumeNames")))
  func kotlinFixtures() throws {
    try runFixtures("ComicVolumeNames", handlers: [
      "comicVolumeNumber": { i in
        try (comicVolumeNumber(i.value("issueNumber", String?.self))).fixtureJSON
      },
      "comicVolumeLabel": { i in
        try (comicVolumeLabel(i.value("volumeNumber", String.self))).fixtureJSON
      },
      "isGeneratedComicVolumeTitle": { i in
        try (isGeneratedComicVolumeTitle(i.value("title", String.self))).fixtureJSON
      },
      "ComicMetadata.volumeNumber": { i in
        try ((i.value("metadata", ComicMetadata.self)).volumeNumber()).fixtureJSON
      },
      "ComicMetadata.ownIssueTitle": { i in
        try ((i.value("metadata", ComicMetadata.self)).ownIssueTitle()).fixtureJSON
      },
    ])
  }
}
