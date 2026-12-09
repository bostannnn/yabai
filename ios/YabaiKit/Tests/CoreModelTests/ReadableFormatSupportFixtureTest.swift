import Foundation
import Testing
@testable import CoreModel

struct ReadableFormatSupportFixtureTest {
  @Test(.enabled(if: fixtureExists("ReadableFormatSupport")))
  func kotlinFixtures() throws {
    try runFixtures("ReadableFormatSupport", handlers: [
      "FormatType.isBookReaderFormat": { i in
        try ((i.value("format", FormatType.self)).isBookReaderFormat()).fixtureJSON
      },
      "FormatType.isComicReaderFormat": { i in
        try ((i.value("format", FormatType.self)).isComicReaderFormat()).fixtureJSON
      },
      "BookReaderFormats": { i in
        BookReaderFormats.fixtureJSON
      },
      "ComicReaderFormats": { i in
        ComicReaderFormats.fixtureJSON
      },
      "AppReadableFormats": { i in
        AppReadableFormats.fixtureJSON
      },
      "String?.toReadableFormatTypeOrNull": { i in
        try (toReadableFormatTypeOrNull(i.value("text"))).fixtureJSON
      },
      "readableFormatFromTypeOrExtension": { i in
        try (readableFormatFromTypeOrExtension(type: i.value("type"), extension: i.value("extension"), fileName: i.value("fileName"))).fixtureJSON
      },
    ])
  }
}
