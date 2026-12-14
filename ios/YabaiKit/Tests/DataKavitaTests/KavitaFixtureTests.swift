import CoreModel
import CoreNetwork
import Foundation
import Testing

@testable import DataKavita

struct KavitaFixtureTests {
  @Test func session() throws {
    try runFixtures(
      "session",
      handlers: [
        "KavitaUserDto.toSession": { i in (try dto(KavitaUserDto.self, i).toSession()).fixtureJSON
        },
        "KavitaTokenRequestDto.toSession": { i in
          (try dto(KavitaTokenRequestDto.self, i).toSession(apiKey: i.value("apiKey"))).fixtureJSON
        },
        "kavitaAccessTokenWantsRenewal": { i in
          (try kavitaAccessTokenWantsRenewal(
            accessToken: i.value("accessToken"), nowEpochMillis: i.value("nowEpochMillis")))
            .fixtureJSON
        },
      ])
  }
  @Test func dtos() throws {
    try runFixtures(
      "dtos",
      handlers: [
        "KavitaLibraryDto.toDomain": { i in
          (try dto(KavitaLibraryDto.self, i).toDomain()).fixtureJSON
        },
        "KavitaSeriesDto.toEntry": { i in
          (try dto(KavitaSeriesDto.self, i).toEntry(
            baseUrl: i.value("baseUrl"), apiKey: i.value("apiKey"))).fixtureJSON
        },
        "KavitaGroupedSeriesDto.toUpdateEntry": { i in
          (try dto(KavitaGroupedSeriesDto.self, i).toUpdateEntry()).fixtureJSON
        },
        "KavitaChapterDto.toCatalogEntry": { i in
          (try dto(KavitaChapterDto.self, i).toCatalogEntry(
            series: i.value("series"), volumeName: i.value("volumeName"),
            baseUrl: i.value("baseUrl"), apiKey: i.value("apiKey"),
            issueTitleOverride: i.value("issueTitleOverride"),
            formatOverride: i.value("formatOverride"))).fixtureJSON
        },
        "KavitaSeriesDetailDto.resolvedChapters": { i in
          (try dto(KavitaSeriesDetailDto.self, i).resolvedChapters()).fixtureJSON
        },
        "KavitaSeriesDetailDto.toCatalogEntries": { i in (try catalog(i)).fixtureJSON },
        "KavitaSeriesMetadataDto.toMetadata": { i in
          (try dto(KavitaSeriesMetadataDto.self, i).toMetadata()).fixtureJSON
        },
        "KavitaSeriesEntry.withMetadata": { i in
          (try i.value("series", KavitaSeriesEntry.self).withMetadata(
            dto(KavitaSeriesMetadataDto.self, i).toMetadata())).fixtureJSON
        },
        "plusDistinct": { i in (try plusDistinct(i.value("receiver"), i.value("other"))).fixtureJSON
        },
        "List<KavitaPersonDto>.toPersonNames": { i in
          (try personNames(dto([KavitaPersonDto]?.self, i))).fixtureJSON
        },
        "List<KavitaPersonDto>.toPublisherNames": { i in
          (try personNames(dto([KavitaPersonDto]?.self, i))).fixtureJSON
        },
        "List<KavitaGenreTagDto>.toFacetNames": { i in
          (try facetNames(dto([KavitaGenreTagDto]?.self, i))).fixtureJSON
        },
        "List<KavitaTagDto>.toTagNames": { i in
          (try tagNames(dto([KavitaTagDto]?.self, i))).fixtureJSON
        },
        "String.toFacetNames": { i in (try languageFacetNames(i.value("receiver"))).fixtureJSON },
        "KavitaUserCollectionDto.toCollection": { i in
          (try dto(KavitaUserCollectionDto.self, i).toCollection()).fixtureJSON
        },
        "KavitaReadingListInfoDto.toReadingList": { i in
          (try dto(KavitaReadingListInfoDto.self, i).toReadingList()).fixtureJSON
        },
      ])
  }
  @Test func titles() throws {
    try runFixtures(
      "titles",
      handlers: [
        "preferredKavitaIssueTitle": { i in
          (try preferredKavitaIssueTitle(
            explicitTitle: i.value("explicitTitle"), volumeName: i.value("volumeName"))).fixtureJSON
        },
        "KavitaChapterDto.preferredIssueTitle": { i in
          (try dto(KavitaChapterDto.self, i).preferredIssueTitle(volumeName: i.value("volumeName")))
            .fixtureJSON
        },
        "KavitaChapterInfoDto.preferredKavitaIssueTitleFallback": { i in
          (try dto(KavitaChapterInfoDto.self, i).preferredKavitaIssueTitleFallback(
            volumeName: i.value("volumeName"))).fixtureJSON
        },
        "KavitaChapterInfoDto.resolvedFormat": { i in
          (try dto(KavitaChapterInfoDto.self, i).resolvedFormat(fallback: i.value("fallback")))
            .fixtureJSON
        },
        "isValidKavitaChapterToken": { i in
          (try isValidKavitaChapterToken(token: i.value("token"))).fixtureJSON
        },
      ])
  }
  @Test func requests() throws {
    try runFixtures(
      "requests",
      handlers: [
        "KavitaLoginRequestDto.encode": { i in
          (try KavitaLoginRequestDto(fixture: i.field("value")).kavitaWireJSON()).fixtureJSON
        },
        "KavitaTokenRequestDto.encode": { i in
          (try KavitaTokenRequestDto(fixture: i.field("value")).kavitaWireJSON()).fixtureJSON
        },
        "KavitaUpdateRatingDto.encode": { i in
          (try KavitaUpdateRatingDto(fixture: i.field("value")).kavitaWireJSON()).fixtureJSON
        },
        "KavitaUpdateUserReviewDto.encode": { i in
          (try KavitaUpdateUserReviewDto(fixture: i.field("value")).kavitaWireJSON()).fixtureJSON
        },
        "KavitaProgressDto.encode": { i in
          (try KavitaProgressDto(fixture: i.field("value")).kavitaWireJSON()).fixtureJSON
        },
        "KavitaCollectionUpdateDto.encode": { i in
          (try KavitaCollectionUpdateDto(fixture: i.field("value")).kavitaWireJSON()).fixtureJSON
        },
        "KavitaCollectionSeriesUpdateDto.encode": { i in
          (try KavitaCollectionSeriesUpdateDto(fixture: i.field("value")).kavitaWireJSON())
            .fixtureJSON
        },
        "KavitaWantToReadRequestDto.encode": { i in
          (try KavitaWantToReadRequestDto(fixture: i.field("value")).kavitaWireJSON()).fixtureJSON
        },
        "KavitaCreateReadingListDto.encode": { i in
          (try KavitaCreateReadingListDto(fixture: i.field("value")).kavitaWireJSON()).fixtureJSON
        },
        "KavitaUpdateReadingListDto.encode": { i in
          (try KavitaUpdateReadingListDto(fixture: i.field("value")).kavitaWireJSON()).fixtureJSON
        },
        "KavitaReadingListChapterDto.encode": { i in
          (try KavitaReadingListChapterDto(fixture: i.field("value")).kavitaWireJSON()).fixtureJSON
        },
        "KavitaReadingListPositionDto.encode": { i in
          (try KavitaReadingListPositionDto(fixture: i.field("value")).kavitaWireJSON()).fixtureJSON
        },
        "KavitaFilterV2Dto.encode": { i in
          (try KavitaFilterV2Dto(fixture: i.field("value")).kavitaWireJSON()).fixtureJSON
        },
      ])
  }
  @Test func progress() throws {
    try runFixtures(
      "progress",
      handlers: [
        "KavitaProgressDto.toReadingProgress": { i in
          (try dto(KavitaProgressDto.self, i).toReadingProgress(
            itemId: i.value("itemId"), pageCount: i.value("pageCount"))).fixtureJSON
        },
        "KavitaChapterInfoDto.toProgressUpdate": { i in
          (try dto(KavitaChapterInfoDto.self, i).toProgressUpdate(
            item: i.value("item"), page: i.value("page"), isFinished: i.value("isFinished"),
            updatedAtEpochMillis: i.value("updatedAtEpochMillis"))).fixtureJSON
        },
        "ReadableItem.toKavitaProgressUpdate": { i in
          (try i.value("item", ReadableItem.self).toKavitaProgressUpdate(
            page: i.value("page"), isFinished: i.value("isFinished"),
            updatedAtEpochMillis: i.value("updatedAtEpochMillis"))).fixtureJSON
        },
      ])
  }
}
private func dto<T: Decodable>(_ type: T.Type, _ input: FixtureJSON) throws -> T {
  let body: String = try input.value("body")
  return try LenientJson.decoder().decode(type, from: Data(body.utf8))
}
private func catalog(_ i: FixtureJSON) throws -> [KavitaChapterCatalogEntry] {
  let bodies: ModelStringMap<String> = try i.value("supplementalChapterInfoBodiesByChapterId")
  var extra = ModelStringMap<KavitaChapterInfoDto>()
  for (key, body) in bodies {
    extra[key] = try LenientJson.decoder().decode(KavitaChapterInfoDto.self, from: Data(body.utf8))
  }
  return try dto(KavitaSeriesDetailDto.self, i).toCatalogEntries(
    series: i.value("series"),
    issueTitleOverridesByChapterId: i.value("issueTitleOverridesByChapterId"),
    supplementalChapterInfoByChapterId: extra)
}
