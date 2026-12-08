import CoreModel
import Foundation

@testable import DataGrimmory

extension GrimmorySession: FixtureValue {
  init(fixture: FixtureJSON) throws {
    try fixture.requireType("GrimmorySession")
    self.init(
      accessToken: try fixture.value("accessToken", String.self),
      refreshToken: try fixture.value("refreshToken", String.self),
      isDefaultPassword: try fixture.value("isDefaultPassword", Bool.self)
    )
  }
  var fixtureJSON: FixtureJSON {
    .record(
      "GrimmorySession",
      [
        ("accessToken", self.`accessToken`.fixtureJSON),
        ("refreshToken", self.`refreshToken`.fixtureJSON),
        ("isDefaultPassword", self.`isDefaultPassword`.fixtureJSON),
      ])
  }
}
extension GrimmoryEpubProgressUpdate: FixtureValue {
  init(fixture: FixtureJSON) throws {
    try fixture.requireType("GrimmoryEpubProgressUpdate")
    self.init(
      bookId: try fixture.value("bookId", String.self),
      bookFileId: try fixture.value("bookFileId", String?.self),
      cfi: try fixture.value("cfi", String.self),
      href: try fixture.value("href", String?.self),
      percent: try fixture.value("percent", Double.self),
      ttsPositionCfi: try fixture.value("ttsPositionCfi", String?.self)
    )
  }
  var fixtureJSON: FixtureJSON {
    .record(
      "GrimmoryEpubProgressUpdate",
      [
        ("bookId", self.`bookId`.fixtureJSON),
        ("bookFileId", self.`bookFileId`.fixtureJSON),
        ("cfi", self.`cfi`.fixtureJSON),
        ("href", self.`href`.fixtureJSON),
        ("percent", self.`percent`.fixtureJSON),
        ("ttsPositionCfi", self.`ttsPositionCfi`.fixtureJSON),
      ])
  }
}
extension GrimmoryProgressUpdate: FixtureValue {
  init(fixture: FixtureJSON) throws {
    try fixture.requireType("GrimmoryProgressUpdate")
    self.init(
      bookId: try fixture.value("bookId", String.self),
      bookFileId: try fixture.value("bookFileId", String?.self),
      bookType: try fixture.value("bookType", String?.self),
      positionData: try fixture.value("positionData", String?.self),
      positionHref: try fixture.value("positionHref", String?.self),
      percent: try fixture.value("percent", Double.self),
      contentSourceProgressPercent: try fixture.value("contentSourceProgressPercent", Double?.self),
      ttsPositionCfi: try fixture.value("ttsPositionCfi", String?.self),
      isFinished: try fixture.value("isFinished", Bool.self),
      clearsFinishedState: try fixture.value("clearsFinishedState", Bool.self),
      updatedAtEpochMillis: try fixture.value("updatedAtEpochMillis", Int64?.self)
    )
  }
  var fixtureJSON: FixtureJSON {
    .record(
      "GrimmoryProgressUpdate",
      [
        ("bookId", self.`bookId`.fixtureJSON),
        ("bookFileId", self.`bookFileId`.fixtureJSON),
        ("bookType", self.`bookType`.fixtureJSON),
        ("positionData", self.`positionData`.fixtureJSON),
        ("positionHref", self.`positionHref`.fixtureJSON),
        ("percent", self.`percent`.fixtureJSON),
        ("contentSourceProgressPercent", self.`contentSourceProgressPercent`.fixtureJSON),
        ("ttsPositionCfi", self.`ttsPositionCfi`.fixtureJSON),
        ("isFinished", self.`isFinished`.fixtureJSON),
        ("clearsFinishedState", self.`clearsFinishedState`.fixtureJSON),
        ("updatedAtEpochMillis", self.`updatedAtEpochMillis`.fixtureJSON),
      ])
  }
}
extension GrimmoryReadingSessionRequest: FixtureValue {
  init(fixture: FixtureJSON) throws {
    try fixture.requireType("GrimmoryReadingSessionRequest")
    self.init(
      bookId: try fixture.value("bookId", Int64.self),
      bookType: try fixture.value("bookType", String?.self),
      startTime: try fixture.value("startTime", String.self),
      endTime: try fixture.value("endTime", String.self),
      durationSeconds: try fixture.value("durationSeconds", Int.self),
      durationFormatted: try fixture.value("durationFormatted", String?.self),
      startProgress: try fixture.value("startProgress", Float?.self),
      endProgress: try fixture.value("endProgress", Float?.self),
      progressDelta: try fixture.value("progressDelta", Float?.self),
      startLocation: try fixture.value("startLocation", String?.self),
      endLocation: try fixture.value("endLocation", String?.self)
    )
  }
  var fixtureJSON: FixtureJSON {
    .record(
      "GrimmoryReadingSessionRequest",
      [
        ("bookId", self.`bookId`.fixtureJSON),
        ("bookType", self.`bookType`.fixtureJSON),
        ("startTime", self.`startTime`.fixtureJSON),
        ("endTime", self.`endTime`.fixtureJSON),
        ("durationSeconds", self.`durationSeconds`.fixtureJSON),
        ("durationFormatted", self.`durationFormatted`.fixtureJSON),
        ("startProgress", self.`startProgress`.fixtureJSON),
        ("endProgress", self.`endProgress`.fixtureJSON),
        ("progressDelta", self.`progressDelta`.fixtureJSON),
        ("startLocation", self.`startLocation`.fixtureJSON),
        ("endLocation", self.`endLocation`.fixtureJSON),
      ])
  }
}
extension GrimmoryBookCatalogEntry: FixtureValue {
  init(fixture: FixtureJSON) throws {
    try fixture.requireType("GrimmoryBookCatalogEntry")
    self.init(
      item: try fixture.value("item", ReadableItem.self),
      progress: try fixture.value("progress", ReadingProgress?.self),
      isExplicitUnreadReset: try fixture.value("isExplicitUnreadReset", Bool.self),
      personalRating: try fixture.value("personalRating", Int?.self),
      readStatus: try fixture.value("readStatus", String?.self),
      dateFinished: try fixture.value("dateFinished", String?.self),
      lastReadTime: try fixture.value("lastReadTime", String?.self)
    )
  }
  var fixtureJSON: FixtureJSON {
    .record(
      "GrimmoryBookCatalogEntry",
      [
        ("item", self.`item`.fixtureJSON),
        ("progress", self.`progress`.fixtureJSON),
        ("isExplicitUnreadReset", self.`isExplicitUnreadReset`.fixtureJSON),
        ("personalRating", self.`personalRating`.fixtureJSON),
        ("readStatus", self.`readStatus`.fixtureJSON),
        ("dateFinished", self.`dateFinished`.fixtureJSON),
        ("lastReadTime", self.`lastReadTime`.fixtureJSON),
      ])
  }
}
extension GrimmoryShelf: FixtureValue {
  init(fixture: FixtureJSON) throws {
    try fixture.requireType("GrimmoryShelf")
    self.init(
      id: try fixture.value("id", String.self),
      name: try fixture.value("name", String.self),
      icon: try fixture.value("icon", String?.self),
      iconType: try fixture.value("iconType", String?.self),
      sortField: try fixture.value("sortField", String?.self),
      ownerUserId: try fixture.value("ownerUserId", String?.self),
      isPublic: try fixture.value("isPublic", Bool.self),
      bookCount: try fixture.value("bookCount", Int.self)
    )
  }
  var fixtureJSON: FixtureJSON {
    .record(
      "GrimmoryShelf",
      [
        ("id", self.`id`.fixtureJSON),
        ("name", self.`name`.fixtureJSON),
        ("icon", self.`icon`.fixtureJSON),
        ("iconType", self.`iconType`.fixtureJSON),
        ("sortField", self.`sortField`.fixtureJSON),
        ("ownerUserId", self.`ownerUserId`.fixtureJSON),
        ("isPublic", self.`isPublic`.fixtureJSON),
        ("bookCount", self.`bookCount`.fixtureJSON),
      ])
  }
}
extension GrimmoryShelfDto: FixtureValue {
  init(fixture: FixtureJSON) throws {
    try fixture.requireType("GrimmoryShelfDto")
    self.init(
      id: try fixture.value("id", Int64?.self),
      name: try fixture.value("name", String?.self),
      icon: try fixture.value("icon", String?.self),
      iconType: try fixture.value("iconType", String?.self),
      sort: try fixture.value("sort", GrimmoryShelfSortDto?.self),
      userId: try fixture.value("userId", Int64?.self),
      publicShelf: try fixture.value("publicShelf", Bool?.self),
      bookCount: try fixture.value("bookCount", Int?.self)
    )
  }
  var fixtureJSON: FixtureJSON {
    .record(
      "GrimmoryShelfDto",
      [
        ("id", self.`id`.fixtureJSON),
        ("name", self.`name`.fixtureJSON),
        ("icon", self.`icon`.fixtureJSON),
        ("iconType", self.`iconType`.fixtureJSON),
        ("sort", self.`sort`.fixtureJSON),
        ("userId", self.`userId`.fixtureJSON),
        ("publicShelf", self.`publicShelf`.fixtureJSON),
        ("bookCount", self.`bookCount`.fixtureJSON),
      ])
  }
}
extension GrimmoryShelfSortDto: FixtureValue {
  init(fixture: FixtureJSON) throws {
    try fixture.requireType("GrimmoryShelfSortDto")
    self.init(
      field: try fixture.value("field", String?.self),
      direction: try fixture.value("direction", String?.self)
    )
  }
  var fixtureJSON: FixtureJSON {
    .record(
      "GrimmoryShelfSortDto",
      [
        ("field", self.`field`.fixtureJSON),
        ("direction", self.`direction`.fixtureJSON),
      ])
  }
}
extension GrimmoryShelfRequestDto: FixtureValue {
  init(fixture: FixtureJSON) throws {
    try fixture.requireType("GrimmoryShelfRequestDto")
    self.init(
      name: try fixture.value("name", String.self),
      icon: try fixture.value("icon", String?.self),
      iconType: try fixture.value("iconType", String?.self),
      publicShelf: try fixture.value("publicShelf", Bool.self)
    )
  }
  var fixtureJSON: FixtureJSON {
    .record(
      "GrimmoryShelfRequestDto",
      [
        ("name", self.`name`.fixtureJSON),
        ("icon", self.`icon`.fixtureJSON),
        ("iconType", self.`iconType`.fixtureJSON),
        ("publicShelf", self.`publicShelf`.fixtureJSON),
      ])
  }
}
extension GrimmoryShelvesAssignmentRequestDto: FixtureValue {
  init(fixture: FixtureJSON) throws {
    try fixture.requireType("GrimmoryShelvesAssignmentRequestDto")
    self.init(
      bookIds: try fixture.value("bookIds", [Int64].self),
      shelvesToAssign: try fixture.value("shelvesToAssign", [Int64].self),
      shelvesToUnassign: try fixture.value("shelvesToUnassign", [Int64].self)
    )
  }
  var fixtureJSON: FixtureJSON {
    .record(
      "GrimmoryShelvesAssignmentRequestDto",
      [
        ("bookIds", self.`bookIds`.fixtureJSON),
        ("shelvesToAssign", self.`shelvesToAssign`.fixtureJSON),
        ("shelvesToUnassign", self.`shelvesToUnassign`.fixtureJSON),
      ])
  }
}
extension GrimmoryIdDto: FixtureValue {
  init(fixture: FixtureJSON) throws {
    try fixture.requireType("GrimmoryIdDto")
    self.init(
      id: try fixture.value("id", Int64?.self)
    )
  }
  var fixtureJSON: FixtureJSON {
    .record(
      "GrimmoryIdDto",
      [
        ("id", self.`id`.fixtureJSON)
      ])
  }
}
extension GrimmoryMagicShelfDto: FixtureValue {
  init(fixture: FixtureJSON) throws {
    try fixture.requireType("GrimmoryMagicShelfDto")
    self.init(
      id: try fixture.value("id", Int64?.self),
      name: try fixture.value("name", String.self),
      icon: try fixture.value("icon", String?.self),
      iconType: try fixture.value("iconType", String?.self),
      filterJson: try fixture.value("filterJson", String.self),
      isPublic: try fixture.value("isPublic", Bool.self)
    )
  }
  var fixtureJSON: FixtureJSON {
    .record(
      "GrimmoryMagicShelfDto",
      [
        ("id", self.`id`.fixtureJSON),
        ("name", self.`name`.fixtureJSON),
        ("icon", self.`icon`.fixtureJSON),
        ("iconType", self.`iconType`.fixtureJSON),
        ("filterJson", self.`filterJson`.fixtureJSON),
        ("isPublic", self.`isPublic`.fixtureJSON),
      ])
  }
}
extension GrimmoryMagicShelfResponseDto: FixtureValue {
  init(fixture: FixtureJSON) throws {
    try fixture.requireType("GrimmoryMagicShelfResponseDto")
    self.init(
      id: try fixture.value("id", Int64?.self),
      name: try fixture.value("name", String?.self),
      icon: try fixture.value("icon", String?.self),
      iconType: try fixture.value("iconType", String?.self),
      filterJson: try fixture.value("filterJson", GrimmoryJSON?.self),
      isPublic: try fixture.value("isPublic", Bool?.self)
    )
  }
  var fixtureJSON: FixtureJSON {
    .record(
      "GrimmoryMagicShelfResponseDto",
      [
        ("id", self.`id`.fixtureJSON),
        ("name", self.`name`.fixtureJSON),
        ("icon", self.`icon`.fixtureJSON),
        ("iconType", self.`iconType`.fixtureJSON),
        ("filterJson", self.`filterJson`.fixtureJSON),
        ("isPublic", self.`isPublic`.fixtureJSON),
      ])
  }
}
extension GrimmoryLoginRequestDto: FixtureValue {
  init(fixture: FixtureJSON) throws {
    try fixture.requireType("GrimmoryLoginRequestDto")
    self.init(
      username: try fixture.value("username", String.self),
      password: try fixture.value("password", String.self)
    )
  }
  var fixtureJSON: FixtureJSON {
    .record(
      "GrimmoryLoginRequestDto",
      [
        ("username", self.`username`.fixtureJSON),
        ("password", self.`password`.fixtureJSON),
      ])
  }
}
extension GrimmoryRefreshTokenRequestDto: FixtureValue {
  init(fixture: FixtureJSON) throws {
    try fixture.requireType("GrimmoryRefreshTokenRequestDto")
    self.init(
      refreshToken: try fixture.value("refreshToken", String.self)
    )
  }
  var fixtureJSON: FixtureJSON {
    .record(
      "GrimmoryRefreshTokenRequestDto",
      [
        ("refreshToken", self.`refreshToken`.fixtureJSON)
      ])
  }
}
extension GrimmoryLoginResponseDto: FixtureValue {
  init(fixture: FixtureJSON) throws {
    try fixture.requireType("GrimmoryLoginResponseDto")
    self.init(
      accessToken: try fixture.value("accessToken", String?.self),
      refreshToken: try fixture.value("refreshToken", String?.self),
      isDefaultPassword: try fixture.value("isDefaultPassword", String?.self)
    )
  }
  var fixtureJSON: FixtureJSON {
    .record(
      "GrimmoryLoginResponseDto",
      [
        ("accessToken", self.`accessToken`.fixtureJSON),
        ("refreshToken", self.`refreshToken`.fixtureJSON),
        ("isDefaultPassword", self.`isDefaultPassword`.fixtureJSON),
      ])
  }
}
extension GrimmoryApiErrorDto: FixtureValue {
  init(fixture: FixtureJSON) throws {
    try fixture.requireType("GrimmoryApiErrorDto")
    self.init(
      message: try fixture.value("message", String?.self),
      error: try fixture.value("error", String?.self),
      detail: try fixture.value("detail", String?.self),
      path: try fixture.value("path", String?.self)
    )
  }
  var fixtureJSON: FixtureJSON {
    .record(
      "GrimmoryApiErrorDto",
      [
        ("message", self.`message`.fixtureJSON),
        ("error", self.`error`.fixtureJSON),
        ("detail", self.`detail`.fixtureJSON),
        ("path", self.`path`.fixtureJSON),
      ])
  }
}
extension GrimmoryLibraryDto: FixtureValue {
  init(fixture: FixtureJSON) throws {
    try fixture.requireType("GrimmoryLibraryDto")
    self.init(
      id: try fixture.value("id", Int64?.self),
      name: try fixture.value("name", String?.self)
    )
  }
  var fixtureJSON: FixtureJSON {
    .record(
      "GrimmoryLibraryDto",
      [
        ("id", self.`id`.fixtureJSON),
        ("name", self.`name`.fixtureJSON),
      ])
  }
}
extension GrimmoryBookDto: FixtureValue {
  init(fixture: FixtureJSON) throws {
    try fixture.requireType("GrimmoryBookDto")
    self.init(
      id: try fixture.value("id", Int64?.self),
      libraryId: try fixture.value("libraryId", Int64?.self),
      libraryName: try fixture.value("libraryName", String?.self),
      primaryFile: try fixture.value("primaryFile", GrimmoryBookFileDto?.self),
      title: try fixture.value("title", String?.self),
      lastReadTime: try fixture.value("lastReadTime", String?.self),
      dateFinished: try fixture.value("dateFinished", String?.self),
      dateFinishedSnake: try fixture.value("dateFinishedSnake", String?.self),
      readStatus: try fixture.value("readStatus", String?.self),
      personalRating: try fixture.value("personalRating", Int?.self),
      addedOn: try fixture.value("addedOn", String?.self),
      metadata: try fixture.value("metadata", GrimmoryBookMetadataDto?.self),
      pdfProgress: try fixture.value("pdfProgress", GrimmoryPdfProgressDto?.self),
      epubProgress: try fixture.value("epubProgress", GrimmoryEpubProgressDto?.self),
      cbxProgress: try fixture.value("cbxProgress", GrimmoryCbxProgressDto?.self)
    )
  }
  var fixtureJSON: FixtureJSON {
    .record(
      "GrimmoryBookDto",
      [
        ("id", self.`id`.fixtureJSON),
        ("libraryId", self.`libraryId`.fixtureJSON),
        ("libraryName", self.`libraryName`.fixtureJSON),
        ("primaryFile", self.`primaryFile`.fixtureJSON),
        ("title", self.`title`.fixtureJSON),
        ("lastReadTime", self.`lastReadTime`.fixtureJSON),
        ("dateFinished", self.`dateFinished`.fixtureJSON),
        ("dateFinishedSnake", self.`dateFinishedSnake`.fixtureJSON),
        ("readStatus", self.`readStatus`.fixtureJSON),
        ("personalRating", self.`personalRating`.fixtureJSON),
        ("addedOn", self.`addedOn`.fixtureJSON),
        ("metadata", self.`metadata`.fixtureJSON),
        ("pdfProgress", self.`pdfProgress`.fixtureJSON),
        ("epubProgress", self.`epubProgress`.fixtureJSON),
        ("cbxProgress", self.`cbxProgress`.fixtureJSON),
      ])
  }
}
extension GrimmoryPersonalRatingRequestDto: FixtureValue {
  init(fixture: FixtureJSON) throws {
    try fixture.requireType("GrimmoryPersonalRatingRequestDto")
    self.init(
      ids: try fixture.value("ids", [Int64].self),
      rating: try fixture.value("rating", Int.self)
    )
  }
  var fixtureJSON: FixtureJSON {
    .record(
      "GrimmoryPersonalRatingRequestDto",
      [
        ("ids", self.`ids`.fixtureJSON),
        ("rating", self.`rating`.fixtureJSON),
      ])
  }
}
extension GrimmoryPersonalRatingResponseDto: FixtureValue {
  init(fixture: FixtureJSON) throws {
    try fixture.requireType("GrimmoryPersonalRatingResponseDto")
    self.init(
      bookId: try fixture.value("bookId", Int64?.self),
      personalRating: try fixture.value("personalRating", Int?.self)
    )
  }
  var fixtureJSON: FixtureJSON {
    .record(
      "GrimmoryPersonalRatingResponseDto",
      [
        ("bookId", self.`bookId`.fixtureJSON),
        ("personalRating", self.`personalRating`.fixtureJSON),
      ])
  }
}
extension GrimmoryReadingSessionPageDto: FixtureValue {
  init(fixture: FixtureJSON) throws {
    try fixture.requireType("GrimmoryReadingSessionPageDto")
    self.init(
      content: try fixture.value("content", [GrimmoryReadingSessionDto]?.self),
      totalPages: try fixture.value("totalPages", Int?.self),
      last: try fixture.value("last", Bool?.self),
      number: try fixture.value("number", Int?.self)
    )
  }
  var fixtureJSON: FixtureJSON {
    .record(
      "GrimmoryReadingSessionPageDto",
      [
        ("content", self.`content`.fixtureJSON),
        ("totalPages", self.`totalPages`.fixtureJSON),
        ("last", self.`last`.fixtureJSON),
        ("number", self.`number`.fixtureJSON),
      ])
  }
}
extension GrimmoryReadingSessionDto: FixtureValue {
  init(fixture: FixtureJSON) throws {
    try fixture.requireType("GrimmoryReadingSessionDto")
    self.init(
      id: try fixture.value("id", Int64?.self),
      bookId: try fixture.value("bookId", Int64?.self),
      bookTitle: try fixture.value("bookTitle", String?.self),
      bookType: try fixture.value("bookType", String?.self),
      startTime: try fixture.value("startTime", String?.self),
      startTimeSnake: try fixture.value("startTimeSnake", String?.self),
      endTime: try fixture.value("endTime", String?.self),
      endTimeSnake: try fixture.value("endTimeSnake", String?.self),
      durationSeconds: try fixture.value("durationSeconds", Int?.self),
      durationSecondsSnake: try fixture.value("durationSecondsSnake", Int?.self),
      durationMillis: try fixture.value("durationMillis", Int64?.self),
      startProgress: try fixture.value("startProgress", Float?.self),
      startProgressSnake: try fixture.value("startProgressSnake", Float?.self),
      endProgress: try fixture.value("endProgress", Float?.self),
      endProgressSnake: try fixture.value("endProgressSnake", Float?.self),
      progressDelta: try fixture.value("progressDelta", Float?.self),
      startLocation: try fixture.value("startLocation", String?.self),
      endLocation: try fixture.value("endLocation", String?.self),
      createdAt: try fixture.value("createdAt", String?.self),
      createdAtSnake: try fixture.value("createdAtSnake", String?.self)
    )
  }
  var fixtureJSON: FixtureJSON {
    .record(
      "GrimmoryReadingSessionDto",
      [
        ("id", self.`id`.fixtureJSON),
        ("bookId", self.`bookId`.fixtureJSON),
        ("bookTitle", self.`bookTitle`.fixtureJSON),
        ("bookType", self.`bookType`.fixtureJSON),
        ("startTime", self.`startTime`.fixtureJSON),
        ("startTimeSnake", self.`startTimeSnake`.fixtureJSON),
        ("endTime", self.`endTime`.fixtureJSON),
        ("endTimeSnake", self.`endTimeSnake`.fixtureJSON),
        ("durationSeconds", self.`durationSeconds`.fixtureJSON),
        ("durationSecondsSnake", self.`durationSecondsSnake`.fixtureJSON),
        ("durationMillis", self.`durationMillis`.fixtureJSON),
        ("startProgress", self.`startProgress`.fixtureJSON),
        ("startProgressSnake", self.`startProgressSnake`.fixtureJSON),
        ("endProgress", self.`endProgress`.fixtureJSON),
        ("endProgressSnake", self.`endProgressSnake`.fixtureJSON),
        ("progressDelta", self.`progressDelta`.fixtureJSON),
        ("startLocation", self.`startLocation`.fixtureJSON),
        ("endLocation", self.`endLocation`.fixtureJSON),
        ("createdAt", self.`createdAt`.fixtureJSON),
        ("createdAtSnake", self.`createdAtSnake`.fixtureJSON),
      ])
  }
}
extension GrimmoryReadingSessionRequestDto: FixtureValue {
  init(fixture: FixtureJSON) throws {
    try fixture.requireType("GrimmoryReadingSessionRequestDto")
    self.init(
      bookId: try fixture.value("bookId", Int64.self),
      bookType: try fixture.value("bookType", String?.self),
      startTime: try fixture.value("startTime", String.self),
      endTime: try fixture.value("endTime", String.self),
      durationSeconds: try fixture.value("durationSeconds", Int.self),
      durationFormatted: try fixture.value("durationFormatted", String?.self),
      startProgress: try fixture.value("startProgress", Float?.self),
      endProgress: try fixture.value("endProgress", Float?.self),
      progressDelta: try fixture.value("progressDelta", Float?.self),
      startLocation: try fixture.value("startLocation", String?.self),
      endLocation: try fixture.value("endLocation", String?.self)
    )
  }
  var fixtureJSON: FixtureJSON {
    .record(
      "GrimmoryReadingSessionRequestDto",
      [
        ("bookId", self.`bookId`.fixtureJSON),
        ("bookType", self.`bookType`.fixtureJSON),
        ("startTime", self.`startTime`.fixtureJSON),
        ("endTime", self.`endTime`.fixtureJSON),
        ("durationSeconds", self.`durationSeconds`.fixtureJSON),
        ("durationFormatted", self.`durationFormatted`.fixtureJSON),
        ("startProgress", self.`startProgress`.fixtureJSON),
        ("endProgress", self.`endProgress`.fixtureJSON),
        ("progressDelta", self.`progressDelta`.fixtureJSON),
        ("startLocation", self.`startLocation`.fixtureJSON),
        ("endLocation", self.`endLocation`.fixtureJSON),
      ])
  }
}
extension GrimmoryBookNoteV2Dto: FixtureValue {
  init(fixture: FixtureJSON) throws {
    try fixture.requireType("GrimmoryBookNoteV2Dto")
    self.init(
      id: try fixture.value("id", Int64?.self),
      userId: try fixture.value("userId", Int64?.self),
      bookId: try fixture.value("bookId", Int64?.self),
      cfi: try fixture.value("cfi", String?.self),
      selectedText: try fixture.value("selectedText", String?.self),
      noteContent: try fixture.value("noteContent", String?.self),
      color: try fixture.value("color", String?.self),
      chapterTitle: try fixture.value("chapterTitle", String?.self),
      createdAt: try fixture.value("createdAt", String?.self),
      updatedAt: try fixture.value("updatedAt", String?.self)
    )
  }
  var fixtureJSON: FixtureJSON {
    .record(
      "GrimmoryBookNoteV2Dto",
      [
        ("id", self.`id`.fixtureJSON),
        ("userId", self.`userId`.fixtureJSON),
        ("bookId", self.`bookId`.fixtureJSON),
        ("cfi", self.`cfi`.fixtureJSON),
        ("selectedText", self.`selectedText`.fixtureJSON),
        ("noteContent", self.`noteContent`.fixtureJSON),
        ("color", self.`color`.fixtureJSON),
        ("chapterTitle", self.`chapterTitle`.fixtureJSON),
        ("createdAt", self.`createdAt`.fixtureJSON),
        ("updatedAt", self.`updatedAt`.fixtureJSON),
      ])
  }
}
extension GrimmoryNotebookEntryDto: FixtureValue {
  init(fixture: FixtureJSON) throws {
    try fixture.requireType("GrimmoryNotebookEntryDto")
    self.init(
      id: try fixture.value("id", Int64?.self),
      type: try fixture.value("type", String?.self),
      bookId: try fixture.value("bookId", Int64?.self),
      text: try fixture.value("text", String?.self),
      note: try fixture.value("note", String?.self),
      color: try fixture.value("color", String?.self),
      style: try fixture.value("style", String?.self),
      chapterTitle: try fixture.value("chapterTitle", String?.self),
      createdAt: try fixture.value("createdAt", String?.self),
      updatedAt: try fixture.value("updatedAt", String?.self)
    )
  }
  var fixtureJSON: FixtureJSON {
    .record(
      "GrimmoryNotebookEntryDto",
      [
        ("id", self.`id`.fixtureJSON),
        ("type", self.`type`.fixtureJSON),
        ("bookId", self.`bookId`.fixtureJSON),
        ("text", self.`text`.fixtureJSON),
        ("note", self.`note`.fixtureJSON),
        ("color", self.`color`.fixtureJSON),
        ("style", self.`style`.fixtureJSON),
        ("chapterTitle", self.`chapterTitle`.fixtureJSON),
        ("createdAt", self.`createdAt`.fixtureJSON),
        ("updatedAt", self.`updatedAt`.fixtureJSON),
      ])
  }
}
extension GrimmoryCreateBookNoteV2RequestDto: FixtureValue {
  init(fixture: FixtureJSON) throws {
    try fixture.requireType("GrimmoryCreateBookNoteV2RequestDto")
    self.init(
      bookId: try fixture.value("bookId", Int64.self),
      cfi: try fixture.value("cfi", String.self),
      selectedText: try fixture.value("selectedText", String?.self),
      noteContent: try fixture.value("noteContent", String.self),
      color: try fixture.value("color", String?.self),
      chapterTitle: try fixture.value("chapterTitle", String?.self)
    )
  }
  var fixtureJSON: FixtureJSON {
    .record(
      "GrimmoryCreateBookNoteV2RequestDto",
      [
        ("bookId", self.`bookId`.fixtureJSON),
        ("cfi", self.`cfi`.fixtureJSON),
        ("selectedText", self.`selectedText`.fixtureJSON),
        ("noteContent", self.`noteContent`.fixtureJSON),
        ("color", self.`color`.fixtureJSON),
        ("chapterTitle", self.`chapterTitle`.fixtureJSON),
      ])
  }
}
extension GrimmoryUpdateBookNoteV2RequestDto: FixtureValue {
  init(fixture: FixtureJSON) throws {
    try fixture.requireType("GrimmoryUpdateBookNoteV2RequestDto")
    self.init(
      noteContent: try fixture.value("noteContent", String?.self),
      color: try fixture.value("color", String?.self),
      chapterTitle: try fixture.value("chapterTitle", String?.self)
    )
  }
  var fixtureJSON: FixtureJSON {
    .record(
      "GrimmoryUpdateBookNoteV2RequestDto",
      [
        ("noteContent", self.`noteContent`.fixtureJSON),
        ("color", self.`color`.fixtureJSON),
        ("chapterTitle", self.`chapterTitle`.fixtureJSON),
      ])
  }
}
extension GrimmoryBookFileDto: FixtureValue {
  init(fixture: FixtureJSON) throws {
    try fixture.requireType("GrimmoryBookFileDto")
    self.init(
      id: try fixture.value("id", Int64?.self),
      bookId: try fixture.value("bookId", Int64?.self),
      fileName: try fixture.value("fileName", String?.self),
      bookType: try fixture.value("bookType", String?.self),
      extension: try fixture.value("extension", String?.self)
    )
  }
  var fixtureJSON: FixtureJSON {
    .record(
      "GrimmoryBookFileDto",
      [
        ("id", self.`id`.fixtureJSON),
        ("bookId", self.`bookId`.fixtureJSON),
        ("fileName", self.`fileName`.fixtureJSON),
        ("bookType", self.`bookType`.fixtureJSON),
        ("extension", self.`extension`.fixtureJSON),
      ])
  }
}
extension GrimmoryBookMetadataDto: FixtureValue {
  init(fixture: FixtureJSON) throws {
    try fixture.requireType("GrimmoryBookMetadataDto")
    self.init(
      title: try fixture.value("title", String?.self),
      subtitle: try fixture.value("subtitle", String?.self),
      description: try fixture.value("description", String?.self),
      seriesName: try fixture.value("seriesName", String?.self),
      seriesNumber: try fixture.value("seriesNumber", Float?.self),
      pageCount: try fixture.value("pageCount", Int?.self),
      authors: try fixture.value("authors", [String]?.self),
      publisher: try fixture.value("publisher", String?.self),
      categories: try fixture.value("categories", [String]?.self),
      genres: try fixture.value("genres", [String]?.self),
      tags: try fixture.value("tags", [String]?.self),
      moods: try fixture.value("moods", [String]?.self),
      language: try fixture.value("language", String?.self),
      coverUpdatedOn: try fixture.value("coverUpdatedOn", String?.self),
      publishedDate: try fixture.value("publishedDate", String?.self)
    )
  }
  var fixtureJSON: FixtureJSON {
    .record(
      "GrimmoryBookMetadataDto",
      [
        ("title", self.`title`.fixtureJSON),
        ("subtitle", self.`subtitle`.fixtureJSON),
        ("description", self.`description`.fixtureJSON),
        ("seriesName", self.`seriesName`.fixtureJSON),
        ("seriesNumber", self.`seriesNumber`.fixtureJSON),
        ("pageCount", self.`pageCount`.fixtureJSON),
        ("authors", self.`authors`.fixtureJSON),
        ("publisher", self.`publisher`.fixtureJSON),
        ("categories", self.`categories`.fixtureJSON),
        ("genres", self.`genres`.fixtureJSON),
        ("tags", self.`tags`.fixtureJSON),
        ("moods", self.`moods`.fixtureJSON),
        ("language", self.`language`.fixtureJSON),
        ("coverUpdatedOn", self.`coverUpdatedOn`.fixtureJSON),
        ("publishedDate", self.`publishedDate`.fixtureJSON),
      ])
  }
}
extension GrimmoryPdfProgressDto: FixtureValue {
  init(fixture: FixtureJSON) throws {
    try fixture.requireType("GrimmoryPdfProgressDto")
    self.init(
      page: try fixture.value("page", Int?.self),
      percentage: try fixture.value("percentage", Float?.self)
    )
  }
  var fixtureJSON: FixtureJSON {
    .record(
      "GrimmoryPdfProgressDto",
      [
        ("page", self.`page`.fixtureJSON),
        ("percentage", self.`percentage`.fixtureJSON),
      ])
  }
}
extension GrimmoryCbxProgressDto: FixtureValue {
  init(fixture: FixtureJSON) throws {
    try fixture.requireType("GrimmoryCbxProgressDto")
    self.init(
      page: try fixture.value("page", Int?.self),
      percentage: try fixture.value("percentage", Float?.self)
    )
  }
  var fixtureJSON: FixtureJSON {
    .record(
      "GrimmoryCbxProgressDto",
      [
        ("page", self.`page`.fixtureJSON),
        ("percentage", self.`percentage`.fixtureJSON),
      ])
  }
}
extension GrimmoryEpubProgressDto: FixtureValue {
  init(fixture: FixtureJSON) throws {
    try fixture.requireType("GrimmoryEpubProgressDto")
    self.init(
      cfi: try fixture.value("cfi", String?.self),
      href: try fixture.value("href", String?.self),
      percentage: try fixture.value("percentage", Float?.self),
      ttsPositionCfi: try fixture.value("ttsPositionCfi", String?.self),
      contentSourceProgressPercent: try fixture.value("contentSourceProgressPercent", Float?.self)
    )
  }
  var fixtureJSON: FixtureJSON {
    .record(
      "GrimmoryEpubProgressDto",
      [
        ("cfi", self.`cfi`.fixtureJSON),
        ("href", self.`href`.fixtureJSON),
        ("percentage", self.`percentage`.fixtureJSON),
        ("ttsPositionCfi", self.`ttsPositionCfi`.fixtureJSON),
        ("contentSourceProgressPercent", self.`contentSourceProgressPercent`.fixtureJSON),
      ])
  }
}
extension GrimmoryReadProgressRequestDto: FixtureValue {
  init(fixture: FixtureJSON) throws {
    try fixture.requireType("GrimmoryReadProgressRequestDto")
    self.init(
      bookId: try fixture.value("bookId", Int64.self),
      fileProgress: try fixture.value("fileProgress", GrimmoryBookFileProgressDto?.self),
      deprecatedEpubProgress: try fixture.value(
        "deprecatedEpubProgress", GrimmoryEpubProgressDto?.self),
      deprecatedPdfProgress: try fixture.value(
        "deprecatedPdfProgress", GrimmoryPdfProgressDto?.self),
      deprecatedCbxProgress: try fixture.value(
        "deprecatedCbxProgress", GrimmoryCbxProgressDto?.self),
      dateFinished: try fixture.value("dateFinished", GrimmoryJSON?.self)
    )
  }
  var fixtureJSON: FixtureJSON {
    .record(
      "GrimmoryReadProgressRequestDto",
      [
        ("bookId", self.`bookId`.fixtureJSON),
        ("fileProgress", self.`fileProgress`.fixtureJSON),
        ("deprecatedEpubProgress", self.`deprecatedEpubProgress`.fixtureJSON),
        ("deprecatedPdfProgress", self.`deprecatedPdfProgress`.fixtureJSON),
        ("deprecatedCbxProgress", self.`deprecatedCbxProgress`.fixtureJSON),
        ("dateFinished", self.`dateFinished`.fixtureJSON),
      ])
  }
}
extension GrimmoryBookFileProgressDto: FixtureValue {
  init(fixture: FixtureJSON) throws {
    try fixture.requireType("GrimmoryBookFileProgressDto")
    self.init(
      bookFileId: try fixture.value("bookFileId", Int64.self),
      positionData: try fixture.value("positionData", String?.self),
      positionHref: try fixture.value("positionHref", String?.self),
      progressPercent: try fixture.value("progressPercent", Float.self),
      ttsPositionCfi: try fixture.value("ttsPositionCfi", String?.self),
      contentSourceProgressPercent: try fixture.value("contentSourceProgressPercent", Float?.self)
    )
  }
  var fixtureJSON: FixtureJSON {
    .record(
      "GrimmoryBookFileProgressDto",
      [
        ("bookFileId", self.`bookFileId`.fixtureJSON),
        ("positionData", self.`positionData`.fixtureJSON),
        ("positionHref", self.`positionHref`.fixtureJSON),
        ("progressPercent", self.`progressPercent`.fixtureJSON),
        ("ttsPositionCfi", self.`ttsPositionCfi`.fixtureJSON),
        ("contentSourceProgressPercent", self.`contentSourceProgressPercent`.fixtureJSON),
      ])
  }
}
extension ListRule: FixtureValue {
  init(fixture: FixtureJSON) throws {
    try fixture.requireType("ListRule")
    self.init(
      field: try fixture.value("field", ListRuleField.self),
      operator: try fixture.value("operator", ListRuleOperator.self),
      values: try fixture.value("values", [String].self),
      low: try fixture.value("low", Int?.self),
      high: try fixture.value("high", Int?.self),
      unit: try fixture.value("unit", ListRuleTimeUnit?.self)
    )
  }
  var fixtureJSON: FixtureJSON {
    .record(
      "ListRule",
      [
        ("field", self.`field`.fixtureJSON),
        ("operator", self.`operator`.fixtureJSON),
        ("values", self.`values`.fixtureJSON),
        ("low", self.`low`.fixtureJSON),
        ("high", self.`high`.fixtureJSON),
        ("unit", self.`unit`.fixtureJSON),
      ])
  }
}
extension ListRules: FixtureValue {
  init(fixture: FixtureJSON) throws {
    try fixture.requireType("ListRules")
    self.init(
      matchAll: try fixture.value("matchAll", Bool.self),
      rules: try fixture.value("rules", [ListRule].self),
      groups: try fixture.value("groups", [ListRuleGroup].self)
    )
  }
  var fixtureJSON: FixtureJSON {
    .record(
      "ListRules",
      [
        ("matchAll", self.`matchAll`.fixtureJSON),
        ("rules", self.`rules`.fixtureJSON),
        ("groups", self.`groups`.fixtureJSON),
      ])
  }
}
extension ListRuleGroup: FixtureValue {
  init(fixture: FixtureJSON) throws {
    try fixture.requireType("ListRuleGroup")
    self.init(
      matchAll: try fixture.value("matchAll", Bool.self),
      rules: try fixture.value("rules", [ListRule].self)
    )
  }
  var fixtureJSON: FixtureJSON {
    .record(
      "ListRuleGroup",
      [
        ("matchAll", self.`matchAll`.fixtureJSON),
        ("rules", self.`rules`.fixtureJSON),
      ])
  }
}
extension ItemJournalEntry: FixtureValue {
  init(fixture: FixtureJSON) throws {
    try fixture.requireType("ItemJournalEntry")
    self.init(
      itemId: try fixture.value("itemId", String.self),
      sourceType: try fixture.value("sourceType", SourceType.self),
      libraryId: try fixture.value("libraryId", String.self),
      itemTitle: try fixture.value("itemTitle", String.self),
      coverUrl: try fixture.value("coverUrl", String?.self),
      itemKind: try fixture.value("itemKind", ReadableItemKind.self),
      format: try fixture.value("format", FormatType.self),
      rating: try fixture.value("rating", Int?.self),
      reviewText: try fixture.value("reviewText", String.self),
      reviewedAtEpochMillis: try fixture.value("reviewedAtEpochMillis", Int64?.self),
      updatedAtEpochMillis: try fixture.value("updatedAtEpochMillis", Int64.self),
      remoteEntryId: try fixture.value("remoteEntryId", String?.self),
      remoteReviewNoteId: try fixture.value("remoteReviewNoteId", String?.self),
      remoteUpdatedAtEpochMillis: try fixture.value("remoteUpdatedAtEpochMillis", Int64?.self),
      syncState: try fixture.value("syncState", SyncState.self)
    )
  }
  var fixtureJSON: FixtureJSON {
    .record(
      "ItemJournalEntry",
      [
        ("itemId", self.`itemId`.fixtureJSON),
        ("sourceType", self.`sourceType`.fixtureJSON),
        ("libraryId", self.`libraryId`.fixtureJSON),
        ("itemTitle", self.`itemTitle`.fixtureJSON),
        ("coverUrl", self.`coverUrl`.fixtureJSON),
        ("itemKind", self.`itemKind`.fixtureJSON),
        ("format", self.`format`.fixtureJSON),
        ("rating", self.`rating`.fixtureJSON),
        ("reviewText", self.`reviewText`.fixtureJSON),
        ("reviewedAtEpochMillis", self.`reviewedAtEpochMillis`.fixtureJSON),
        ("updatedAtEpochMillis", self.`updatedAtEpochMillis`.fixtureJSON),
        ("remoteEntryId", self.`remoteEntryId`.fixtureJSON),
        ("remoteReviewNoteId", self.`remoteReviewNoteId`.fixtureJSON),
        ("remoteUpdatedAtEpochMillis", self.`remoteUpdatedAtEpochMillis`.fixtureJSON),
        ("syncState", self.`syncState`.fixtureJSON),
      ])
  }
}
extension ListRuleField: FixtureEnum {}
extension ListRuleOperator: FixtureEnum {}
extension ListRuleTimeUnit: FixtureEnum {}
extension GrimmoryJSON: FixtureValue {
  init(fixture: FixtureJSON) throws { self = try Self.parse(Data(fixture.description.utf8)) }
  var fixtureJSON: FixtureJSON { (try? FixtureJSON.parse(Data(grimmoryWireJSON().utf8))) ?? .null }
}
