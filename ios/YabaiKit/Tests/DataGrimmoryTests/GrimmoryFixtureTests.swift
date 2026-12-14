import CoreModel
import CoreNetwork
import Foundation
import Testing

@testable import DataGrimmory

private func decoded<T: Decodable>(_ input: FixtureJSON, _ type: T.Type) throws -> T {
  try grimmoryDecode(type, from: Data(input.value("body", String.self).utf8))
}
struct GrimmoryFixtureTests {
  @Test func dtos() throws {
    try runFixtures(
      "dtos",
      handlers: [
        "JsonObject.toLoginSession": {
          try GrimmoryJSON.parse(Data($0.value("body", String.self).utf8)).toLoginSession()
            .fixtureJSON
        },
        "GrimmoryLoginResponseDto.toSession": {
          try decoded($0, GrimmoryLoginResponseDto.self).toSession().fixtureJSON
        },
        "GrimmoryApiErrorDto.toUserMessage": {
          try decoded($0, GrimmoryApiErrorDto.self).toUserMessage(
            statusDescription: $0.value("statusDescription")
          ).fixtureJSON
        },
        "GrimmoryLibraryDto.toDomain": {
          try decoded($0, GrimmoryLibraryDto.self).toDomain().fixtureJSON
        },
        "GrimmoryBookDto.toDomain": {
          try decoded($0, GrimmoryBookDto.self).toDomain(baseUrl: $0.value("baseUrl")).fixtureJSON
        },
        "GrimmoryBookDto.toCatalogEntry": {
          try decoded($0, GrimmoryBookDto.self).toCatalogEntry(
            baseUrl: $0.value("baseUrl"), progressStateIncluded: $0.value("progressStateIncluded")
          ).fixtureJSON
        },
        "GrimmoryMagicShelfResponseDto.toMagicShelf": {
          try decoded($0, GrimmoryMagicShelfResponseDto.self).toMagicShelf().fixtureJSON
        },
        "GrimmoryShelfDto.toShelf": {
          try decoded($0, GrimmoryShelfDto.self).toShelf().fixtureJSON
        },
        "grimmoryBookCoverUrl": {
          try grimmoryBookCoverUrl(
            baseUrl: $0.value("baseUrl"), bookId: $0.value("bookId"),
            coverUpdatedOn: $0.value("coverUpdatedOn")
          ).fixtureJSON
        },
      ])
  }
  @Test func progress() throws {
    try runFixtures(
      "progress",
      handlers: [
        "GrimmoryBookDto.toReadingProgress": {
          try decoded($0, GrimmoryBookDto.self).toReadingProgress(item: $0.value("item"))
            .fixtureJSON
        },
        "String.toEncodedEpubHref": {
          try $0.value("receiver", String.self).toEncodedEpubHref().fixtureJSON
        },
        "GrimmoryEpubProgressUpdate.toGenericProgressUpdate": {
          try $0.value("update", GrimmoryEpubProgressUpdate.self).toGenericProgressUpdate()
            .fixtureJSON
        },
        "GrimmoryEpubProgressUpdate.toRequestDto": {
          try $0.value("update", GrimmoryEpubProgressUpdate.self).toRequestDto().grimmoryWireJSON()
            .fixtureJSON
        },
        "GrimmoryProgressUpdate.toRequestDto": {
          try $0.value("update", GrimmoryProgressUpdate.self).toRequestDto().grimmoryWireJSON()
            .fixtureJSON
        },
      ])
  }
  @Test func rules() throws {
    try runFixtures(
      "rules",
      handlers: [
        "ListRules.toGrimmoryFilterJson": { input in
          let names: ModelStringMap<String> = try input.value("shelfIdByName")
          return try input.value("rules", ListRules.self).toGrimmoryFilterJson { names[$0] }
            .fixtureJSON
        },
        "grimmoryFilterJsonToListRules": { input in
          let names: ModelStringMap<String> = try input.value("shelfNameById")
          return try grimmoryFilterJsonToListRules(json: input.value("json")) { names[$0] }
            .fixtureJSON
        },
      ])
  }
  @Test func journal() throws {
    try runFixtures(
      "journal",
      handlers: [
        "GrimmoryBookCatalogEntry.shouldFetchReadingSessions": {
          try $0.value("entry", GrimmoryBookCatalogEntry.self).shouldFetchReadingSessions()
            .fixtureJSON
        },
        "GrimmoryBookCatalogEntry.lastReadOrFinishedAtEpochMillis": {
          try $0.value("entry", GrimmoryBookCatalogEntry.self).lastReadOrFinishedAtEpochMillis()
            .fixtureJSON
        },
        "grimmoryJournalPullScope": {
          try grimmoryJournalPullScope(
            entries: $0.value("entries"), storedEntries: $0.value("storedEntries")
          ).fixtureJSON
        },
      ])
  }
  @Test func requests() throws {
    try runFixtures(
      "requests",
      handlers: [
        "GrimmoryLoginRequestDto.encode": {
          try $0.value("value", GrimmoryLoginRequestDto.self).grimmoryWireJSON().fixtureJSON
        },
        "GrimmoryRefreshTokenRequestDto.encode": {
          try $0.value("value", GrimmoryRefreshTokenRequestDto.self).grimmoryWireJSON().fixtureJSON
        },
        "GrimmoryPersonalRatingRequestDto.encode": {
          try $0.value("value", GrimmoryPersonalRatingRequestDto.self).grimmoryWireJSON()
            .fixtureJSON
        },
        "GrimmoryReadingSessionRequestDto.encode": {
          try $0.value("value", GrimmoryReadingSessionRequestDto.self).grimmoryWireJSON()
            .fixtureJSON
        },
        "GrimmoryCreateBookNoteV2RequestDto.encode": {
          try $0.value("value", GrimmoryCreateBookNoteV2RequestDto.self).grimmoryWireJSON()
            .fixtureJSON
        },
        "GrimmoryUpdateBookNoteV2RequestDto.encode": {
          try $0.value("value", GrimmoryUpdateBookNoteV2RequestDto.self).grimmoryWireJSON()
            .fixtureJSON
        },
        "GrimmoryReadProgressRequestDto.encode": { input in
          var dto: GrimmoryReadProgressRequestDto = try input.value("value")
          // The reflection writer maps both Kotlin null and JsonNull to JSON null.
          // Its named case is the only input discriminator; never consult expected output.
          if try input.value("_caseName", String.self) == "clear-finished" {
            dto.dateFinished = .null
          }
          return try dto.grimmoryWireJSON().fixtureJSON
        },
        "GrimmoryMagicShelfDto.encode": {
          try $0.value("value", GrimmoryMagicShelfDto.self).grimmoryWireJSON().fixtureJSON
        },
        "GrimmoryShelfRequestDto.encode": {
          try $0.value("value", GrimmoryShelfRequestDto.self).grimmoryWireJSON().fixtureJSON
        },
        "GrimmoryShelvesAssignmentRequestDto.encode": {
          try $0.value("value", GrimmoryShelvesAssignmentRequestDto.self).grimmoryWireJSON()
            .fixtureJSON
        },
        "resetBookProgress.encode": {
          try $0.value("bookIds", [Int64].self).grimmoryWireJSON().fixtureJSON
        },
        "resetPersonalRating.encode": {
          try $0.value("bookIds", [Int64].self).grimmoryWireJSON().fixtureJSON
        },
      ])
  }
}
