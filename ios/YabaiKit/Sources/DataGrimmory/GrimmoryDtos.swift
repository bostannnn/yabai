import CoreModel
import CoreNetwork
import Foundation

// Port of GrimmoryDtos.kt.

public struct GrimmoryLoginRequestDto: Hashable, Sendable, ModelCopying, Codable, GrimmoryWireValue
{
  public var `username`: String
  public var `password`: String
  public init(username: String, password: String) {
    self.`username` = `username`
    self.`password` = `password`
  }
  enum CodingKeys: String, CodingKey {
    case `username` = "username"
    case `password` = "password"
  }
  public init(from decoder: any Decoder) throws {
    let c = try decoder.container(keyedBy: CodingKeys.self)
    self.`username` = try c.decode(String.self, forKey: .`username`)
    self.`password` = try c.decode(String.self, forKey: .`password`)
  }
  public func encode(to encoder: any Encoder) throws {
    var c = encoder.container(keyedBy: CodingKeys.self)
    try c.encode(`username`, forKey: .`username`)
    try c.encode(`password`, forKey: .`password`)
  }
  func grimmoryWireJSON() throws -> String {
    try grimmoryObject([
      ("username", try `username`.grimmoryWireJSON()),
      ("password", try `password`.grimmoryWireJSON()),
    ])
  }
  public static func == (lhs: Self, rhs: Self) -> Bool {
    textKey(lhs.`username`) == textKey(rhs.`username`)
      && textKey(lhs.`password`) == textKey(rhs.`password`)
  }
  public func hash(into hasher: inout Hasher) {
    hasher.combine(textKey(`username`))
    hasher.combine(textKey(`password`))
  }
}

public struct GrimmoryRefreshTokenRequestDto: Hashable, Sendable, ModelCopying, Codable,
  GrimmoryWireValue
{
  public var `refreshToken`: String
  public init(refreshToken: String) {
    self.`refreshToken` = `refreshToken`
  }
  enum CodingKeys: String, CodingKey {
    case `refreshToken` = "refreshToken"
  }
  public init(from decoder: any Decoder) throws {
    let c = try decoder.container(keyedBy: CodingKeys.self)
    self.`refreshToken` = try c.decode(String.self, forKey: .`refreshToken`)
  }
  public func encode(to encoder: any Encoder) throws {
    var c = encoder.container(keyedBy: CodingKeys.self)
    try c.encode(`refreshToken`, forKey: .`refreshToken`)
  }
  func grimmoryWireJSON() throws -> String {
    try grimmoryObject([
      ("refreshToken", try `refreshToken`.grimmoryWireJSON())
    ])
  }
  public static func == (lhs: Self, rhs: Self) -> Bool {
    textKey(lhs.`refreshToken`) == textKey(rhs.`refreshToken`)
  }
  public func hash(into hasher: inout Hasher) {
    hasher.combine(textKey(`refreshToken`))
  }
}

public struct GrimmoryLoginResponseDto: Hashable, Sendable, ModelCopying, Codable, GrimmoryWireValue
{
  public var `accessToken`: String?
  public var `refreshToken`: String?
  public var `isDefaultPassword`: String?
  public init(
    accessToken: String? = nil, refreshToken: String? = nil, isDefaultPassword: String? = nil
  ) {
    self.`accessToken` = `accessToken`
    self.`refreshToken` = `refreshToken`
    self.`isDefaultPassword` = `isDefaultPassword`
  }
  enum CodingKeys: String, CodingKey {
    case `accessToken` = "accessToken"
    case `refreshToken` = "refreshToken"
    case `isDefaultPassword` = "isDefaultPassword"
  }
  public init(from decoder: any Decoder) throws {
    let c = try decoder.container(keyedBy: CodingKeys.self)
    self.`accessToken` = try c.decodeIfPresent(String.self, forKey: .`accessToken`)
    self.`refreshToken` = try c.decodeIfPresent(String.self, forKey: .`refreshToken`)
    self.`isDefaultPassword` = try c.decodeIfPresent(String.self, forKey: .`isDefaultPassword`)
  }
  public func encode(to encoder: any Encoder) throws {
    var c = encoder.container(keyedBy: CodingKeys.self)
    try c.encodeIfPresent(`accessToken`, forKey: .`accessToken`)
    try c.encodeIfPresent(`refreshToken`, forKey: .`refreshToken`)
    try c.encodeIfPresent(`isDefaultPassword`, forKey: .`isDefaultPassword`)
  }
  func grimmoryWireJSON() throws -> String {
    try grimmoryObject([
      ("accessToken", try `accessToken`.map { try $0.grimmoryWireJSON() }),
      ("refreshToken", try `refreshToken`.map { try $0.grimmoryWireJSON() }),
      ("isDefaultPassword", try `isDefaultPassword`.map { try $0.grimmoryWireJSON() }),
    ])
  }
  public static func == (lhs: Self, rhs: Self) -> Bool {
    lhs.`accessToken`.map(textKey) == rhs.`accessToken`.map(textKey)
      && lhs.`refreshToken`.map(textKey) == rhs.`refreshToken`.map(textKey)
      && lhs.`isDefaultPassword`.map(textKey) == rhs.`isDefaultPassword`.map(textKey)
  }
  public func hash(into hasher: inout Hasher) {
    hasher.combine(`accessToken`.map(textKey))
    hasher.combine(`refreshToken`.map(textKey))
    hasher.combine(`isDefaultPassword`.map(textKey))
  }
}

public struct GrimmoryApiErrorDto: Hashable, Sendable, ModelCopying, Codable, GrimmoryWireValue {
  public var `message`: String?
  public var `error`: String?
  public var `detail`: String?
  public var `path`: String?
  public init(
    message: String? = nil, error: String? = nil, detail: String? = nil, path: String? = nil
  ) {
    self.`message` = `message`
    self.`error` = `error`
    self.`detail` = `detail`
    self.`path` = `path`
  }
  enum CodingKeys: String, CodingKey {
    case `message` = "message"
    case `error` = "error"
    case `detail` = "detail"
    case `path` = "path"
  }
  public init(from decoder: any Decoder) throws {
    let c = try decoder.container(keyedBy: CodingKeys.self)
    self.`message` = try c.decodeIfPresent(String.self, forKey: .`message`)
    self.`error` = try c.decodeIfPresent(String.self, forKey: .`error`)
    self.`detail` = try c.decodeIfPresent(String.self, forKey: .`detail`)
    self.`path` = try c.decodeIfPresent(String.self, forKey: .`path`)
  }
  public func encode(to encoder: any Encoder) throws {
    var c = encoder.container(keyedBy: CodingKeys.self)
    try c.encodeIfPresent(`message`, forKey: .`message`)
    try c.encodeIfPresent(`error`, forKey: .`error`)
    try c.encodeIfPresent(`detail`, forKey: .`detail`)
    try c.encodeIfPresent(`path`, forKey: .`path`)
  }
  func grimmoryWireJSON() throws -> String {
    try grimmoryObject([
      ("message", try `message`.map { try $0.grimmoryWireJSON() }),
      ("error", try `error`.map { try $0.grimmoryWireJSON() }),
      ("detail", try `detail`.map { try $0.grimmoryWireJSON() }),
      ("path", try `path`.map { try $0.grimmoryWireJSON() }),
    ])
  }
  public static func == (lhs: Self, rhs: Self) -> Bool {
    lhs.`message`.map(textKey) == rhs.`message`.map(textKey)
      && lhs.`error`.map(textKey) == rhs.`error`.map(textKey)
      && lhs.`detail`.map(textKey) == rhs.`detail`.map(textKey)
      && lhs.`path`.map(textKey) == rhs.`path`.map(textKey)
  }
  public func hash(into hasher: inout Hasher) {
    hasher.combine(`message`.map(textKey))
    hasher.combine(`error`.map(textKey))
    hasher.combine(`detail`.map(textKey))
    hasher.combine(`path`.map(textKey))
  }
}

public struct GrimmoryLibraryDto: Hashable, Sendable, ModelCopying, Codable, GrimmoryWireValue {
  public var `id`: Int64?
  public var `name`: String?
  public init(id: Int64? = nil, name: String? = nil) {
    self.`id` = `id`
    self.`name` = `name`
  }
  enum CodingKeys: String, CodingKey {
    case `id` = "id"
    case `name` = "name"
  }
  public init(from decoder: any Decoder) throws {
    let c = try decoder.container(keyedBy: CodingKeys.self)
    self.`id` = try c.decodeIfPresent(Int64.self, forKey: .`id`)
    self.`name` = try c.decodeIfPresent(String.self, forKey: .`name`)
  }
  public func encode(to encoder: any Encoder) throws {
    var c = encoder.container(keyedBy: CodingKeys.self)
    try c.encodeIfPresent(`id`, forKey: .`id`)
    try c.encodeIfPresent(`name`, forKey: .`name`)
  }
  func grimmoryWireJSON() throws -> String {
    try grimmoryObject([
      ("id", try `id`.map { try $0.grimmoryWireJSON() }),
      ("name", try `name`.map { try $0.grimmoryWireJSON() }),
    ])
  }
  public static func == (lhs: Self, rhs: Self) -> Bool {
    lhs.`id` == rhs.`id` && lhs.`name`.map(textKey) == rhs.`name`.map(textKey)
  }
  public func hash(into hasher: inout Hasher) {
    hasher.combine(`id`)
    hasher.combine(`name`.map(textKey))
  }
}

public struct GrimmoryBookDto: Hashable, Sendable, ModelCopying, Codable, GrimmoryWireValue {
  public var `id`: Int64?
  public var `libraryId`: Int64?
  public var `libraryName`: String?
  public var `primaryFile`: GrimmoryBookFileDto?
  public var `title`: String?
  public var `lastReadTime`: String?
  public var `dateFinished`: String?
  public var `dateFinishedSnake`: String?
  public var `readStatus`: String?
  public var `personalRating`: Int?
  public var `addedOn`: String?
  public var `metadata`: GrimmoryBookMetadataDto?
  public var `pdfProgress`: GrimmoryPdfProgressDto?
  public var `epubProgress`: GrimmoryEpubProgressDto?
  public var `cbxProgress`: GrimmoryCbxProgressDto?
  public init(
    id: Int64? = nil, libraryId: Int64? = nil, libraryName: String? = nil,
    primaryFile: GrimmoryBookFileDto? = nil, title: String? = nil, lastReadTime: String? = nil,
    dateFinished: String? = nil, dateFinishedSnake: String? = nil, readStatus: String? = nil,
    personalRating: Int? = nil, addedOn: String? = nil, metadata: GrimmoryBookMetadataDto? = nil,
    pdfProgress: GrimmoryPdfProgressDto? = nil, epubProgress: GrimmoryEpubProgressDto? = nil,
    cbxProgress: GrimmoryCbxProgressDto? = nil
  ) {
    self.`id` = `id`
    self.`libraryId` = `libraryId`
    self.`libraryName` = `libraryName`
    self.`primaryFile` = `primaryFile`
    self.`title` = `title`
    self.`lastReadTime` = `lastReadTime`
    self.`dateFinished` = `dateFinished`
    self.`dateFinishedSnake` = `dateFinishedSnake`
    self.`readStatus` = `readStatus`
    self.`personalRating` = `personalRating`
    self.`addedOn` = `addedOn`
    self.`metadata` = `metadata`
    self.`pdfProgress` = `pdfProgress`
    self.`epubProgress` = `epubProgress`
    self.`cbxProgress` = `cbxProgress`
  }
  enum CodingKeys: String, CodingKey {
    case `id` = "id"
    case `libraryId` = "libraryId"
    case `libraryName` = "libraryName"
    case `primaryFile` = "primaryFile"
    case `title` = "title"
    case `lastReadTime` = "lastReadTime"
    case `dateFinished` = "dateFinished"
    case `dateFinishedSnake` = "date_finished"
    case `readStatus` = "readStatus"
    case `personalRating` = "personalRating"
    case `addedOn` = "addedOn"
    case `metadata` = "metadata"
    case `pdfProgress` = "pdfProgress"
    case `epubProgress` = "epubProgress"
    case `cbxProgress` = "cbxProgress"
  }
  public init(from decoder: any Decoder) throws {
    let c = try decoder.container(keyedBy: CodingKeys.self)
    self.`id` = try c.decodeIfPresent(Int64.self, forKey: .`id`)
    self.`libraryId` = try c.decodeIfPresent(Int64.self, forKey: .`libraryId`)
    self.`libraryName` = try c.decodeIfPresent(String.self, forKey: .`libraryName`)
    self.`primaryFile` = try c.decodeIfPresent(GrimmoryBookFileDto.self, forKey: .`primaryFile`)
    self.`title` = try c.decodeIfPresent(String.self, forKey: .`title`)
    self.`lastReadTime` = try c.decodeIfPresent(String.self, forKey: .`lastReadTime`)
    self.`dateFinished` = try c.decodeIfPresent(String.self, forKey: .`dateFinished`)
    self.`dateFinishedSnake` = try c.decodeIfPresent(String.self, forKey: .`dateFinishedSnake`)
    self.`readStatus` = try c.decodeIfPresent(String.self, forKey: .`readStatus`)
    self.`personalRating` = try c.decodeIfPresent(Int.self, forKey: .`personalRating`)
    self.`addedOn` = try c.decodeIfPresent(String.self, forKey: .`addedOn`)
    self.`metadata` = try c.decodeIfPresent(GrimmoryBookMetadataDto.self, forKey: .`metadata`)
    self.`pdfProgress` = try c.decodeIfPresent(GrimmoryPdfProgressDto.self, forKey: .`pdfProgress`)
    self.`epubProgress` = try c.decodeIfPresent(
      GrimmoryEpubProgressDto.self, forKey: .`epubProgress`)
    self.`cbxProgress` = try c.decodeIfPresent(GrimmoryCbxProgressDto.self, forKey: .`cbxProgress`)
  }
  public func encode(to encoder: any Encoder) throws {
    var c = encoder.container(keyedBy: CodingKeys.self)
    try c.encodeIfPresent(`id`, forKey: .`id`)
    try c.encodeIfPresent(`libraryId`, forKey: .`libraryId`)
    try c.encodeIfPresent(`libraryName`, forKey: .`libraryName`)
    try c.encodeIfPresent(`primaryFile`, forKey: .`primaryFile`)
    try c.encodeIfPresent(`title`, forKey: .`title`)
    try c.encodeIfPresent(`lastReadTime`, forKey: .`lastReadTime`)
    try c.encodeIfPresent(`dateFinished`, forKey: .`dateFinished`)
    try c.encodeIfPresent(`dateFinishedSnake`, forKey: .`dateFinishedSnake`)
    try c.encodeIfPresent(`readStatus`, forKey: .`readStatus`)
    try c.encodeIfPresent(`personalRating`, forKey: .`personalRating`)
    try c.encodeIfPresent(`addedOn`, forKey: .`addedOn`)
    try c.encodeIfPresent(`metadata`, forKey: .`metadata`)
    try c.encodeIfPresent(`pdfProgress`, forKey: .`pdfProgress`)
    try c.encodeIfPresent(`epubProgress`, forKey: .`epubProgress`)
    try c.encodeIfPresent(`cbxProgress`, forKey: .`cbxProgress`)
  }
  func grimmoryWireJSON() throws -> String {
    try grimmoryObject([
      ("id", try `id`.map { try $0.grimmoryWireJSON() }),
      ("libraryId", try `libraryId`.map { try $0.grimmoryWireJSON() }),
      ("libraryName", try `libraryName`.map { try $0.grimmoryWireJSON() }),
      ("primaryFile", try `primaryFile`.map { try $0.grimmoryWireJSON() }),
      ("title", try `title`.map { try $0.grimmoryWireJSON() }),
      ("lastReadTime", try `lastReadTime`.map { try $0.grimmoryWireJSON() }),
      ("dateFinished", try `dateFinished`.map { try $0.grimmoryWireJSON() }),
      ("date_finished", try `dateFinishedSnake`.map { try $0.grimmoryWireJSON() }),
      ("readStatus", try `readStatus`.map { try $0.grimmoryWireJSON() }),
      ("personalRating", try `personalRating`.map { try $0.grimmoryWireJSON() }),
      ("addedOn", try `addedOn`.map { try $0.grimmoryWireJSON() }),
      ("metadata", try `metadata`.map { try $0.grimmoryWireJSON() }),
      ("pdfProgress", try `pdfProgress`.map { try $0.grimmoryWireJSON() }),
      ("epubProgress", try `epubProgress`.map { try $0.grimmoryWireJSON() }),
      ("cbxProgress", try `cbxProgress`.map { try $0.grimmoryWireJSON() }),
    ])
  }
  public static func == (lhs: Self, rhs: Self) -> Bool {
    lhs.`id` == rhs.`id` && lhs.`libraryId` == rhs.`libraryId`
      && lhs.`libraryName`.map(textKey) == rhs.`libraryName`.map(textKey)
      && lhs.`primaryFile` == rhs.`primaryFile`
      && lhs.`title`.map(textKey) == rhs.`title`.map(textKey)
      && lhs.`lastReadTime`.map(textKey) == rhs.`lastReadTime`.map(textKey)
      && lhs.`dateFinished`.map(textKey) == rhs.`dateFinished`.map(textKey)
      && lhs.`dateFinishedSnake`.map(textKey) == rhs.`dateFinishedSnake`.map(textKey)
      && lhs.`readStatus`.map(textKey) == rhs.`readStatus`.map(textKey)
      && lhs.`personalRating` == rhs.`personalRating`
      && lhs.`addedOn`.map(textKey) == rhs.`addedOn`.map(textKey)
      && lhs.`metadata` == rhs.`metadata` && lhs.`pdfProgress` == rhs.`pdfProgress`
      && lhs.`epubProgress` == rhs.`epubProgress` && lhs.`cbxProgress` == rhs.`cbxProgress`
  }
  public func hash(into hasher: inout Hasher) {
    hasher.combine(`id`)
    hasher.combine(`libraryId`)
    hasher.combine(`libraryName`.map(textKey))
    hasher.combine(`primaryFile`)
    hasher.combine(`title`.map(textKey))
    hasher.combine(`lastReadTime`.map(textKey))
    hasher.combine(`dateFinished`.map(textKey))
    hasher.combine(`dateFinishedSnake`.map(textKey))
    hasher.combine(`readStatus`.map(textKey))
    hasher.combine(`personalRating`)
    hasher.combine(`addedOn`.map(textKey))
    hasher.combine(`metadata`)
    hasher.combine(`pdfProgress`)
    hasher.combine(`epubProgress`)
    hasher.combine(`cbxProgress`)
  }
}

public struct GrimmoryPersonalRatingRequestDto: Hashable, Sendable, ModelCopying, Codable,
  GrimmoryWireValue
{
  public var `ids`: [Int64]
  public var `rating`: Int
  public init(ids: [Int64], rating: Int) {
    self.`ids` = `ids`
    self.`rating` = `rating`
  }
  enum CodingKeys: String, CodingKey {
    case `ids` = "ids"
    case `rating` = "rating"
  }
  public init(from decoder: any Decoder) throws {
    let c = try decoder.container(keyedBy: CodingKeys.self)
    self.`ids` = try c.decode([Int64].self, forKey: .`ids`)
    self.`rating` = try c.decode(Int.self, forKey: .`rating`)
  }
  public func encode(to encoder: any Encoder) throws {
    var c = encoder.container(keyedBy: CodingKeys.self)
    try c.encode(`ids`, forKey: .`ids`)
    try c.encode(`rating`, forKey: .`rating`)
  }
  func grimmoryWireJSON() throws -> String {
    try grimmoryObject([
      ("ids", try `ids`.grimmoryWireJSON()),
      ("rating", try `rating`.grimmoryWireJSON()),
    ])
  }
  public static func == (lhs: Self, rhs: Self) -> Bool {
    lhs.`ids` == rhs.`ids` && lhs.`rating` == rhs.`rating`
  }
  public func hash(into hasher: inout Hasher) {
    hasher.combine(`ids`)
    hasher.combine(`rating`)
  }
}

public struct GrimmoryPersonalRatingResponseDto: Hashable, Sendable, ModelCopying, Codable,
  GrimmoryWireValue
{
  public var `bookId`: Int64?
  public var `personalRating`: Int?
  public init(bookId: Int64? = nil, personalRating: Int? = nil) {
    self.`bookId` = `bookId`
    self.`personalRating` = `personalRating`
  }
  enum CodingKeys: String, CodingKey {
    case `bookId` = "bookId"
    case `personalRating` = "personalRating"
  }
  public init(from decoder: any Decoder) throws {
    let c = try decoder.container(keyedBy: CodingKeys.self)
    self.`bookId` = try c.decodeIfPresent(Int64.self, forKey: .`bookId`)
    self.`personalRating` = try c.decodeIfPresent(Int.self, forKey: .`personalRating`)
  }
  public func encode(to encoder: any Encoder) throws {
    var c = encoder.container(keyedBy: CodingKeys.self)
    try c.encodeIfPresent(`bookId`, forKey: .`bookId`)
    try c.encodeIfPresent(`personalRating`, forKey: .`personalRating`)
  }
  func grimmoryWireJSON() throws -> String {
    try grimmoryObject([
      ("bookId", try `bookId`.map { try $0.grimmoryWireJSON() }),
      ("personalRating", try `personalRating`.map { try $0.grimmoryWireJSON() }),
    ])
  }
  public static func == (lhs: Self, rhs: Self) -> Bool {
    lhs.`bookId` == rhs.`bookId` && lhs.`personalRating` == rhs.`personalRating`
  }
  public func hash(into hasher: inout Hasher) {
    hasher.combine(`bookId`)
    hasher.combine(`personalRating`)
  }
}

public struct GrimmoryReadingSessionPageDto: Hashable, Sendable, ModelCopying, Codable,
  GrimmoryWireValue
{
  public var `content`: [GrimmoryReadingSessionDto]?
  public var `totalPages`: Int?
  public var `last`: Bool?
  public var `number`: Int?
  public init(
    content: [GrimmoryReadingSessionDto]? = nil, totalPages: Int? = nil, last: Bool? = nil,
    number: Int? = nil
  ) {
    self.`content` = `content`
    self.`totalPages` = `totalPages`
    self.`last` = `last`
    self.`number` = `number`
  }
  enum CodingKeys: String, CodingKey {
    case `content` = "content"
    case `totalPages` = "totalPages"
    case `last` = "last"
    case `number` = "number"
  }
  public init(from decoder: any Decoder) throws {
    let c = try decoder.container(keyedBy: CodingKeys.self)
    self.`content` = try c.decodeIfPresent([GrimmoryReadingSessionDto].self, forKey: .`content`)
    self.`totalPages` = try c.decodeIfPresent(Int.self, forKey: .`totalPages`)
    self.`last` = try c.decodeIfPresent(Bool.self, forKey: .`last`)
    self.`number` = try c.decodeIfPresent(Int.self, forKey: .`number`)
  }
  public func encode(to encoder: any Encoder) throws {
    var c = encoder.container(keyedBy: CodingKeys.self)
    try c.encodeIfPresent(`content`, forKey: .`content`)
    try c.encodeIfPresent(`totalPages`, forKey: .`totalPages`)
    try c.encodeIfPresent(`last`, forKey: .`last`)
    try c.encodeIfPresent(`number`, forKey: .`number`)
  }
  func grimmoryWireJSON() throws -> String {
    try grimmoryObject([
      ("content", try `content`.map { try $0.grimmoryWireJSON() }),
      ("totalPages", try `totalPages`.map { try $0.grimmoryWireJSON() }),
      ("last", try `last`.map { try $0.grimmoryWireJSON() }),
      ("number", try `number`.map { try $0.grimmoryWireJSON() }),
    ])
  }
  public static func == (lhs: Self, rhs: Self) -> Bool {
    lhs.`content` == rhs.`content` && lhs.`totalPages` == rhs.`totalPages`
      && lhs.`last` == rhs.`last` && lhs.`number` == rhs.`number`
  }
  public func hash(into hasher: inout Hasher) {
    hasher.combine(`content`)
    hasher.combine(`totalPages`)
    hasher.combine(`last`)
    hasher.combine(`number`)
  }
}

public struct GrimmoryReadingSessionDto: Hashable, Sendable, ModelCopying, Codable,
  GrimmoryWireValue
{
  public var `id`: Int64?
  public var `bookId`: Int64?
  public var `bookTitle`: String?
  public var `bookType`: String?
  public var `startTime`: String?
  public var `startTimeSnake`: String?
  public var `endTime`: String?
  public var `endTimeSnake`: String?
  public var `durationSeconds`: Int?
  public var `durationSecondsSnake`: Int?
  public var `durationMillis`: Int64?
  public var `startProgress`: Float?
  public var `startProgressSnake`: Float?
  public var `endProgress`: Float?
  public var `endProgressSnake`: Float?
  public var `progressDelta`: Float?
  public var `startLocation`: String?
  public var `endLocation`: String?
  public var `createdAt`: String?
  public var `createdAtSnake`: String?
  public init(
    id: Int64? = nil, bookId: Int64? = nil, bookTitle: String? = nil, bookType: String? = nil,
    startTime: String? = nil, startTimeSnake: String? = nil, endTime: String? = nil,
    endTimeSnake: String? = nil, durationSeconds: Int? = nil, durationSecondsSnake: Int? = nil,
    durationMillis: Int64? = nil, startProgress: Float? = nil, startProgressSnake: Float? = nil,
    endProgress: Float? = nil, endProgressSnake: Float? = nil, progressDelta: Float? = nil,
    startLocation: String? = nil, endLocation: String? = nil, createdAt: String? = nil,
    createdAtSnake: String? = nil
  ) {
    self.`id` = `id`
    self.`bookId` = `bookId`
    self.`bookTitle` = `bookTitle`
    self.`bookType` = `bookType`
    self.`startTime` = `startTime`
    self.`startTimeSnake` = `startTimeSnake`
    self.`endTime` = `endTime`
    self.`endTimeSnake` = `endTimeSnake`
    self.`durationSeconds` = `durationSeconds`
    self.`durationSecondsSnake` = `durationSecondsSnake`
    self.`durationMillis` = `durationMillis`
    self.`startProgress` = `startProgress`
    self.`startProgressSnake` = `startProgressSnake`
    self.`endProgress` = `endProgress`
    self.`endProgressSnake` = `endProgressSnake`
    self.`progressDelta` = `progressDelta`
    self.`startLocation` = `startLocation`
    self.`endLocation` = `endLocation`
    self.`createdAt` = `createdAt`
    self.`createdAtSnake` = `createdAtSnake`
  }
  enum CodingKeys: String, CodingKey {
    case `id` = "id"
    case `bookId` = "bookId"
    case `bookTitle` = "bookTitle"
    case `bookType` = "bookType"
    case `startTime` = "startTime"
    case `startTimeSnake` = "start_time"
    case `endTime` = "endTime"
    case `endTimeSnake` = "end_time"
    case `durationSeconds` = "durationSeconds"
    case `durationSecondsSnake` = "duration_seconds"
    case `durationMillis` = "durationMillis"
    case `startProgress` = "startProgress"
    case `startProgressSnake` = "start_progress"
    case `endProgress` = "endProgress"
    case `endProgressSnake` = "end_progress"
    case `progressDelta` = "progressDelta"
    case `startLocation` = "startLocation"
    case `endLocation` = "endLocation"
    case `createdAt` = "createdAt"
    case `createdAtSnake` = "created_at"
  }
  public init(from decoder: any Decoder) throws {
    let c = try decoder.container(keyedBy: CodingKeys.self)
    self.`id` = try c.decodeIfPresent(Int64.self, forKey: .`id`)
    self.`bookId` = try c.decodeIfPresent(Int64.self, forKey: .`bookId`)
    self.`bookTitle` = try c.decodeIfPresent(String.self, forKey: .`bookTitle`)
    self.`bookType` = try c.decodeIfPresent(String.self, forKey: .`bookType`)
    self.`startTime` = try c.decodeIfPresent(String.self, forKey: .`startTime`)
    self.`startTimeSnake` = try c.decodeIfPresent(String.self, forKey: .`startTimeSnake`)
    self.`endTime` = try c.decodeIfPresent(String.self, forKey: .`endTime`)
    self.`endTimeSnake` = try c.decodeIfPresent(String.self, forKey: .`endTimeSnake`)
    self.`durationSeconds` = try c.decodeIfPresent(Int.self, forKey: .`durationSeconds`)
    self.`durationSecondsSnake` = try c.decodeIfPresent(Int.self, forKey: .`durationSecondsSnake`)
    self.`durationMillis` = try c.decodeIfPresent(Int64.self, forKey: .`durationMillis`)
    self.`startProgress` = try c.decodeIfPresent(Float.self, forKey: .`startProgress`)
    self.`startProgressSnake` = try c.decodeIfPresent(Float.self, forKey: .`startProgressSnake`)
    self.`endProgress` = try c.decodeIfPresent(Float.self, forKey: .`endProgress`)
    self.`endProgressSnake` = try c.decodeIfPresent(Float.self, forKey: .`endProgressSnake`)
    self.`progressDelta` = try c.decodeIfPresent(Float.self, forKey: .`progressDelta`)
    self.`startLocation` = try c.decodeIfPresent(String.self, forKey: .`startLocation`)
    self.`endLocation` = try c.decodeIfPresent(String.self, forKey: .`endLocation`)
    self.`createdAt` = try c.decodeIfPresent(String.self, forKey: .`createdAt`)
    self.`createdAtSnake` = try c.decodeIfPresent(String.self, forKey: .`createdAtSnake`)
  }
  public func encode(to encoder: any Encoder) throws {
    var c = encoder.container(keyedBy: CodingKeys.self)
    try c.encodeIfPresent(`id`, forKey: .`id`)
    try c.encodeIfPresent(`bookId`, forKey: .`bookId`)
    try c.encodeIfPresent(`bookTitle`, forKey: .`bookTitle`)
    try c.encodeIfPresent(`bookType`, forKey: .`bookType`)
    try c.encodeIfPresent(`startTime`, forKey: .`startTime`)
    try c.encodeIfPresent(`startTimeSnake`, forKey: .`startTimeSnake`)
    try c.encodeIfPresent(`endTime`, forKey: .`endTime`)
    try c.encodeIfPresent(`endTimeSnake`, forKey: .`endTimeSnake`)
    try c.encodeIfPresent(`durationSeconds`, forKey: .`durationSeconds`)
    try c.encodeIfPresent(`durationSecondsSnake`, forKey: .`durationSecondsSnake`)
    try c.encodeIfPresent(`durationMillis`, forKey: .`durationMillis`)
    try c.encodeIfPresent(`startProgress`, forKey: .`startProgress`)
    try c.encodeIfPresent(`startProgressSnake`, forKey: .`startProgressSnake`)
    try c.encodeIfPresent(`endProgress`, forKey: .`endProgress`)
    try c.encodeIfPresent(`endProgressSnake`, forKey: .`endProgressSnake`)
    try c.encodeIfPresent(`progressDelta`, forKey: .`progressDelta`)
    try c.encodeIfPresent(`startLocation`, forKey: .`startLocation`)
    try c.encodeIfPresent(`endLocation`, forKey: .`endLocation`)
    try c.encodeIfPresent(`createdAt`, forKey: .`createdAt`)
    try c.encodeIfPresent(`createdAtSnake`, forKey: .`createdAtSnake`)
  }
  func grimmoryWireJSON() throws -> String {
    try grimmoryObject([
      ("id", try `id`.map { try $0.grimmoryWireJSON() }),
      ("bookId", try `bookId`.map { try $0.grimmoryWireJSON() }),
      ("bookTitle", try `bookTitle`.map { try $0.grimmoryWireJSON() }),
      ("bookType", try `bookType`.map { try $0.grimmoryWireJSON() }),
      ("startTime", try `startTime`.map { try $0.grimmoryWireJSON() }),
      ("start_time", try `startTimeSnake`.map { try $0.grimmoryWireJSON() }),
      ("endTime", try `endTime`.map { try $0.grimmoryWireJSON() }),
      ("end_time", try `endTimeSnake`.map { try $0.grimmoryWireJSON() }),
      ("durationSeconds", try `durationSeconds`.map { try $0.grimmoryWireJSON() }),
      ("duration_seconds", try `durationSecondsSnake`.map { try $0.grimmoryWireJSON() }),
      ("durationMillis", try `durationMillis`.map { try $0.grimmoryWireJSON() }),
      ("startProgress", try `startProgress`.map { try $0.grimmoryWireJSON() }),
      ("start_progress", try `startProgressSnake`.map { try $0.grimmoryWireJSON() }),
      ("endProgress", try `endProgress`.map { try $0.grimmoryWireJSON() }),
      ("end_progress", try `endProgressSnake`.map { try $0.grimmoryWireJSON() }),
      ("progressDelta", try `progressDelta`.map { try $0.grimmoryWireJSON() }),
      ("startLocation", try `startLocation`.map { try $0.grimmoryWireJSON() }),
      ("endLocation", try `endLocation`.map { try $0.grimmoryWireJSON() }),
      ("createdAt", try `createdAt`.map { try $0.grimmoryWireJSON() }),
      ("created_at", try `createdAtSnake`.map { try $0.grimmoryWireJSON() }),
    ])
  }
  public static func == (lhs: Self, rhs: Self) -> Bool {
    lhs.`id` == rhs.`id` && lhs.`bookId` == rhs.`bookId`
      && lhs.`bookTitle`.map(textKey) == rhs.`bookTitle`.map(textKey)
      && lhs.`bookType`.map(textKey) == rhs.`bookType`.map(textKey)
      && lhs.`startTime`.map(textKey) == rhs.`startTime`.map(textKey)
      && lhs.`startTimeSnake`.map(textKey) == rhs.`startTimeSnake`.map(textKey)
      && lhs.`endTime`.map(textKey) == rhs.`endTime`.map(textKey)
      && lhs.`endTimeSnake`.map(textKey) == rhs.`endTimeSnake`.map(textKey)
      && lhs.`durationSeconds` == rhs.`durationSeconds`
      && lhs.`durationSecondsSnake` == rhs.`durationSecondsSnake`
      && lhs.`durationMillis` == rhs.`durationMillis` && lhs.`startProgress` == rhs.`startProgress`
      && lhs.`startProgressSnake` == rhs.`startProgressSnake`
      && lhs.`endProgress` == rhs.`endProgress` && lhs.`endProgressSnake` == rhs.`endProgressSnake`
      && lhs.`progressDelta` == rhs.`progressDelta`
      && lhs.`startLocation`.map(textKey) == rhs.`startLocation`.map(textKey)
      && lhs.`endLocation`.map(textKey) == rhs.`endLocation`.map(textKey)
      && lhs.`createdAt`.map(textKey) == rhs.`createdAt`.map(textKey)
      && lhs.`createdAtSnake`.map(textKey) == rhs.`createdAtSnake`.map(textKey)
  }
  public func hash(into hasher: inout Hasher) {
    hasher.combine(`id`)
    hasher.combine(`bookId`)
    hasher.combine(`bookTitle`.map(textKey))
    hasher.combine(`bookType`.map(textKey))
    hasher.combine(`startTime`.map(textKey))
    hasher.combine(`startTimeSnake`.map(textKey))
    hasher.combine(`endTime`.map(textKey))
    hasher.combine(`endTimeSnake`.map(textKey))
    hasher.combine(`durationSeconds`)
    hasher.combine(`durationSecondsSnake`)
    hasher.combine(`durationMillis`)
    hasher.combine(`startProgress`)
    hasher.combine(`startProgressSnake`)
    hasher.combine(`endProgress`)
    hasher.combine(`endProgressSnake`)
    hasher.combine(`progressDelta`)
    hasher.combine(`startLocation`.map(textKey))
    hasher.combine(`endLocation`.map(textKey))
    hasher.combine(`createdAt`.map(textKey))
    hasher.combine(`createdAtSnake`.map(textKey))
  }
}

public struct GrimmoryReadingSessionRequestDto: Hashable, Sendable, ModelCopying, Codable,
  GrimmoryWireValue
{
  public var `bookId`: Int64
  public var `bookType`: String?
  public var `startTime`: String
  public var `endTime`: String
  public var `durationSeconds`: Int
  public var `durationFormatted`: String?
  public var `startProgress`: Float?
  public var `endProgress`: Float?
  public var `progressDelta`: Float?
  public var `startLocation`: String?
  public var `endLocation`: String?
  public init(
    bookId: Int64, bookType: String? = nil, startTime: String, endTime: String,
    durationSeconds: Int, durationFormatted: String? = nil, startProgress: Float? = nil,
    endProgress: Float? = nil, progressDelta: Float? = nil, startLocation: String? = nil,
    endLocation: String? = nil
  ) {
    self.`bookId` = `bookId`
    self.`bookType` = `bookType`
    self.`startTime` = `startTime`
    self.`endTime` = `endTime`
    self.`durationSeconds` = `durationSeconds`
    self.`durationFormatted` = `durationFormatted`
    self.`startProgress` = `startProgress`
    self.`endProgress` = `endProgress`
    self.`progressDelta` = `progressDelta`
    self.`startLocation` = `startLocation`
    self.`endLocation` = `endLocation`
  }
  enum CodingKeys: String, CodingKey {
    case `bookId` = "bookId"
    case `bookType` = "bookType"
    case `startTime` = "startTime"
    case `endTime` = "endTime"
    case `durationSeconds` = "durationSeconds"
    case `durationFormatted` = "durationFormatted"
    case `startProgress` = "startProgress"
    case `endProgress` = "endProgress"
    case `progressDelta` = "progressDelta"
    case `startLocation` = "startLocation"
    case `endLocation` = "endLocation"
  }
  public init(from decoder: any Decoder) throws {
    let c = try decoder.container(keyedBy: CodingKeys.self)
    self.`bookId` = try c.decode(Int64.self, forKey: .`bookId`)
    self.`bookType` = try c.decodeIfPresent(String.self, forKey: .`bookType`)
    self.`startTime` = try c.decode(String.self, forKey: .`startTime`)
    self.`endTime` = try c.decode(String.self, forKey: .`endTime`)
    self.`durationSeconds` = try c.decode(Int.self, forKey: .`durationSeconds`)
    self.`durationFormatted` = try c.decodeIfPresent(String.self, forKey: .`durationFormatted`)
    self.`startProgress` = try c.decodeIfPresent(Float.self, forKey: .`startProgress`)
    self.`endProgress` = try c.decodeIfPresent(Float.self, forKey: .`endProgress`)
    self.`progressDelta` = try c.decodeIfPresent(Float.self, forKey: .`progressDelta`)
    self.`startLocation` = try c.decodeIfPresent(String.self, forKey: .`startLocation`)
    self.`endLocation` = try c.decodeIfPresent(String.self, forKey: .`endLocation`)
  }
  public func encode(to encoder: any Encoder) throws {
    var c = encoder.container(keyedBy: CodingKeys.self)
    try c.encode(`bookId`, forKey: .`bookId`)
    try c.encodeIfPresent(`bookType`, forKey: .`bookType`)
    try c.encode(`startTime`, forKey: .`startTime`)
    try c.encode(`endTime`, forKey: .`endTime`)
    try c.encode(`durationSeconds`, forKey: .`durationSeconds`)
    try c.encodeIfPresent(`durationFormatted`, forKey: .`durationFormatted`)
    try c.encodeIfPresent(`startProgress`, forKey: .`startProgress`)
    try c.encodeIfPresent(`endProgress`, forKey: .`endProgress`)
    try c.encodeIfPresent(`progressDelta`, forKey: .`progressDelta`)
    try c.encodeIfPresent(`startLocation`, forKey: .`startLocation`)
    try c.encodeIfPresent(`endLocation`, forKey: .`endLocation`)
  }
  func grimmoryWireJSON() throws -> String {
    try grimmoryObject([
      ("bookId", try `bookId`.grimmoryWireJSON()),
      ("bookType", try `bookType`.map { try $0.grimmoryWireJSON() }),
      ("startTime", try `startTime`.grimmoryWireJSON()),
      ("endTime", try `endTime`.grimmoryWireJSON()),
      ("durationSeconds", try `durationSeconds`.grimmoryWireJSON()),
      ("durationFormatted", try `durationFormatted`.map { try $0.grimmoryWireJSON() }),
      ("startProgress", try `startProgress`.map { try $0.grimmoryWireJSON() }),
      ("endProgress", try `endProgress`.map { try $0.grimmoryWireJSON() }),
      ("progressDelta", try `progressDelta`.map { try $0.grimmoryWireJSON() }),
      ("startLocation", try `startLocation`.map { try $0.grimmoryWireJSON() }),
      ("endLocation", try `endLocation`.map { try $0.grimmoryWireJSON() }),
    ])
  }
  public static func == (lhs: Self, rhs: Self) -> Bool {
    lhs.`bookId` == rhs.`bookId` && lhs.`bookType`.map(textKey) == rhs.`bookType`.map(textKey)
      && textKey(lhs.`startTime`) == textKey(rhs.`startTime`)
      && textKey(lhs.`endTime`) == textKey(rhs.`endTime`)
      && lhs.`durationSeconds` == rhs.`durationSeconds`
      && lhs.`durationFormatted`.map(textKey) == rhs.`durationFormatted`.map(textKey)
      && lhs.`startProgress` == rhs.`startProgress` && lhs.`endProgress` == rhs.`endProgress`
      && lhs.`progressDelta` == rhs.`progressDelta`
      && lhs.`startLocation`.map(textKey) == rhs.`startLocation`.map(textKey)
      && lhs.`endLocation`.map(textKey) == rhs.`endLocation`.map(textKey)
  }
  public func hash(into hasher: inout Hasher) {
    hasher.combine(`bookId`)
    hasher.combine(`bookType`.map(textKey))
    hasher.combine(textKey(`startTime`))
    hasher.combine(textKey(`endTime`))
    hasher.combine(`durationSeconds`)
    hasher.combine(`durationFormatted`.map(textKey))
    hasher.combine(`startProgress`)
    hasher.combine(`endProgress`)
    hasher.combine(`progressDelta`)
    hasher.combine(`startLocation`.map(textKey))
    hasher.combine(`endLocation`.map(textKey))
  }
}

public struct GrimmoryBookNoteV2Dto: Hashable, Sendable, ModelCopying, Codable, GrimmoryWireValue {
  public var `id`: Int64?
  public var `userId`: Int64?
  public var `bookId`: Int64?
  public var `cfi`: String?
  public var `selectedText`: String?
  public var `noteContent`: String?
  public var `color`: String?
  public var `chapterTitle`: String?
  public var `createdAt`: String?
  public var `updatedAt`: String?
  public init(
    id: Int64? = nil, userId: Int64? = nil, bookId: Int64? = nil, cfi: String? = nil,
    selectedText: String? = nil, noteContent: String? = nil, color: String? = nil,
    chapterTitle: String? = nil, createdAt: String? = nil, updatedAt: String? = nil
  ) {
    self.`id` = `id`
    self.`userId` = `userId`
    self.`bookId` = `bookId`
    self.`cfi` = `cfi`
    self.`selectedText` = `selectedText`
    self.`noteContent` = `noteContent`
    self.`color` = `color`
    self.`chapterTitle` = `chapterTitle`
    self.`createdAt` = `createdAt`
    self.`updatedAt` = `updatedAt`
  }
  enum CodingKeys: String, CodingKey {
    case `id` = "id"
    case `userId` = "userId"
    case `bookId` = "bookId"
    case `cfi` = "cfi"
    case `selectedText` = "selectedText"
    case `noteContent` = "noteContent"
    case `color` = "color"
    case `chapterTitle` = "chapterTitle"
    case `createdAt` = "createdAt"
    case `updatedAt` = "updatedAt"
  }
  public init(from decoder: any Decoder) throws {
    let c = try decoder.container(keyedBy: CodingKeys.self)
    self.`id` = try c.decodeIfPresent(Int64.self, forKey: .`id`)
    self.`userId` = try c.decodeIfPresent(Int64.self, forKey: .`userId`)
    self.`bookId` = try c.decodeIfPresent(Int64.self, forKey: .`bookId`)
    self.`cfi` = try c.decodeIfPresent(String.self, forKey: .`cfi`)
    self.`selectedText` = try c.decodeIfPresent(String.self, forKey: .`selectedText`)
    self.`noteContent` = try c.decodeIfPresent(String.self, forKey: .`noteContent`)
    self.`color` = try c.decodeIfPresent(String.self, forKey: .`color`)
    self.`chapterTitle` = try c.decodeIfPresent(String.self, forKey: .`chapterTitle`)
    self.`createdAt` = try c.decodeIfPresent(String.self, forKey: .`createdAt`)
    self.`updatedAt` = try c.decodeIfPresent(String.self, forKey: .`updatedAt`)
  }
  public func encode(to encoder: any Encoder) throws {
    var c = encoder.container(keyedBy: CodingKeys.self)
    try c.encodeIfPresent(`id`, forKey: .`id`)
    try c.encodeIfPresent(`userId`, forKey: .`userId`)
    try c.encodeIfPresent(`bookId`, forKey: .`bookId`)
    try c.encodeIfPresent(`cfi`, forKey: .`cfi`)
    try c.encodeIfPresent(`selectedText`, forKey: .`selectedText`)
    try c.encodeIfPresent(`noteContent`, forKey: .`noteContent`)
    try c.encodeIfPresent(`color`, forKey: .`color`)
    try c.encodeIfPresent(`chapterTitle`, forKey: .`chapterTitle`)
    try c.encodeIfPresent(`createdAt`, forKey: .`createdAt`)
    try c.encodeIfPresent(`updatedAt`, forKey: .`updatedAt`)
  }
  func grimmoryWireJSON() throws -> String {
    try grimmoryObject([
      ("id", try `id`.map { try $0.grimmoryWireJSON() }),
      ("userId", try `userId`.map { try $0.grimmoryWireJSON() }),
      ("bookId", try `bookId`.map { try $0.grimmoryWireJSON() }),
      ("cfi", try `cfi`.map { try $0.grimmoryWireJSON() }),
      ("selectedText", try `selectedText`.map { try $0.grimmoryWireJSON() }),
      ("noteContent", try `noteContent`.map { try $0.grimmoryWireJSON() }),
      ("color", try `color`.map { try $0.grimmoryWireJSON() }),
      ("chapterTitle", try `chapterTitle`.map { try $0.grimmoryWireJSON() }),
      ("createdAt", try `createdAt`.map { try $0.grimmoryWireJSON() }),
      ("updatedAt", try `updatedAt`.map { try $0.grimmoryWireJSON() }),
    ])
  }
  public static func == (lhs: Self, rhs: Self) -> Bool {
    lhs.`id` == rhs.`id` && lhs.`userId` == rhs.`userId` && lhs.`bookId` == rhs.`bookId`
      && lhs.`cfi`.map(textKey) == rhs.`cfi`.map(textKey)
      && lhs.`selectedText`.map(textKey) == rhs.`selectedText`.map(textKey)
      && lhs.`noteContent`.map(textKey) == rhs.`noteContent`.map(textKey)
      && lhs.`color`.map(textKey) == rhs.`color`.map(textKey)
      && lhs.`chapterTitle`.map(textKey) == rhs.`chapterTitle`.map(textKey)
      && lhs.`createdAt`.map(textKey) == rhs.`createdAt`.map(textKey)
      && lhs.`updatedAt`.map(textKey) == rhs.`updatedAt`.map(textKey)
  }
  public func hash(into hasher: inout Hasher) {
    hasher.combine(`id`)
    hasher.combine(`userId`)
    hasher.combine(`bookId`)
    hasher.combine(`cfi`.map(textKey))
    hasher.combine(`selectedText`.map(textKey))
    hasher.combine(`noteContent`.map(textKey))
    hasher.combine(`color`.map(textKey))
    hasher.combine(`chapterTitle`.map(textKey))
    hasher.combine(`createdAt`.map(textKey))
    hasher.combine(`updatedAt`.map(textKey))
  }
}

public struct GrimmoryNotebookEntryDto: Hashable, Sendable, ModelCopying, Codable, GrimmoryWireValue
{
  public var `id`: Int64?
  public var `type`: String?
  public var `bookId`: Int64?
  public var `text`: String?
  public var `note`: String?
  public var `color`: String?
  public var `style`: String?
  public var `chapterTitle`: String?
  public var `createdAt`: String?
  public var `updatedAt`: String?
  public init(
    id: Int64? = nil, type: String? = nil, bookId: Int64? = nil, text: String? = nil,
    note: String? = nil, color: String? = nil, style: String? = nil, chapterTitle: String? = nil,
    createdAt: String? = nil, updatedAt: String? = nil
  ) {
    self.`id` = `id`
    self.`type` = `type`
    self.`bookId` = `bookId`
    self.`text` = `text`
    self.`note` = `note`
    self.`color` = `color`
    self.`style` = `style`
    self.`chapterTitle` = `chapterTitle`
    self.`createdAt` = `createdAt`
    self.`updatedAt` = `updatedAt`
  }
  enum CodingKeys: String, CodingKey {
    case `id` = "id"
    case `type` = "type"
    case `bookId` = "bookId"
    case `text` = "text"
    case `note` = "note"
    case `color` = "color"
    case `style` = "style"
    case `chapterTitle` = "chapterTitle"
    case `createdAt` = "createdAt"
    case `updatedAt` = "updatedAt"
  }
  public init(from decoder: any Decoder) throws {
    let c = try decoder.container(keyedBy: CodingKeys.self)
    self.`id` = try c.decodeIfPresent(Int64.self, forKey: .`id`)
    self.`type` = try c.decodeIfPresent(String.self, forKey: .`type`)
    self.`bookId` = try c.decodeIfPresent(Int64.self, forKey: .`bookId`)
    self.`text` = try c.decodeIfPresent(String.self, forKey: .`text`)
    self.`note` = try c.decodeIfPresent(String.self, forKey: .`note`)
    self.`color` = try c.decodeIfPresent(String.self, forKey: .`color`)
    self.`style` = try c.decodeIfPresent(String.self, forKey: .`style`)
    self.`chapterTitle` = try c.decodeIfPresent(String.self, forKey: .`chapterTitle`)
    self.`createdAt` = try c.decodeIfPresent(String.self, forKey: .`createdAt`)
    self.`updatedAt` = try c.decodeIfPresent(String.self, forKey: .`updatedAt`)
  }
  public func encode(to encoder: any Encoder) throws {
    var c = encoder.container(keyedBy: CodingKeys.self)
    try c.encodeIfPresent(`id`, forKey: .`id`)
    try c.encodeIfPresent(`type`, forKey: .`type`)
    try c.encodeIfPresent(`bookId`, forKey: .`bookId`)
    try c.encodeIfPresent(`text`, forKey: .`text`)
    try c.encodeIfPresent(`note`, forKey: .`note`)
    try c.encodeIfPresent(`color`, forKey: .`color`)
    try c.encodeIfPresent(`style`, forKey: .`style`)
    try c.encodeIfPresent(`chapterTitle`, forKey: .`chapterTitle`)
    try c.encodeIfPresent(`createdAt`, forKey: .`createdAt`)
    try c.encodeIfPresent(`updatedAt`, forKey: .`updatedAt`)
  }
  func grimmoryWireJSON() throws -> String {
    try grimmoryObject([
      ("id", try `id`.map { try $0.grimmoryWireJSON() }),
      ("type", try `type`.map { try $0.grimmoryWireJSON() }),
      ("bookId", try `bookId`.map { try $0.grimmoryWireJSON() }),
      ("text", try `text`.map { try $0.grimmoryWireJSON() }),
      ("note", try `note`.map { try $0.grimmoryWireJSON() }),
      ("color", try `color`.map { try $0.grimmoryWireJSON() }),
      ("style", try `style`.map { try $0.grimmoryWireJSON() }),
      ("chapterTitle", try `chapterTitle`.map { try $0.grimmoryWireJSON() }),
      ("createdAt", try `createdAt`.map { try $0.grimmoryWireJSON() }),
      ("updatedAt", try `updatedAt`.map { try $0.grimmoryWireJSON() }),
    ])
  }
  public static func == (lhs: Self, rhs: Self) -> Bool {
    lhs.`id` == rhs.`id` && lhs.`type`.map(textKey) == rhs.`type`.map(textKey)
      && lhs.`bookId` == rhs.`bookId` && lhs.`text`.map(textKey) == rhs.`text`.map(textKey)
      && lhs.`note`.map(textKey) == rhs.`note`.map(textKey)
      && lhs.`color`.map(textKey) == rhs.`color`.map(textKey)
      && lhs.`style`.map(textKey) == rhs.`style`.map(textKey)
      && lhs.`chapterTitle`.map(textKey) == rhs.`chapterTitle`.map(textKey)
      && lhs.`createdAt`.map(textKey) == rhs.`createdAt`.map(textKey)
      && lhs.`updatedAt`.map(textKey) == rhs.`updatedAt`.map(textKey)
  }
  public func hash(into hasher: inout Hasher) {
    hasher.combine(`id`)
    hasher.combine(`type`.map(textKey))
    hasher.combine(`bookId`)
    hasher.combine(`text`.map(textKey))
    hasher.combine(`note`.map(textKey))
    hasher.combine(`color`.map(textKey))
    hasher.combine(`style`.map(textKey))
    hasher.combine(`chapterTitle`.map(textKey))
    hasher.combine(`createdAt`.map(textKey))
    hasher.combine(`updatedAt`.map(textKey))
  }
}

public struct GrimmoryCreateBookNoteV2RequestDto: Hashable, Sendable, ModelCopying, Codable,
  GrimmoryWireValue
{
  public var `bookId`: Int64
  public var `cfi`: String
  public var `selectedText`: String?
  public var `noteContent`: String
  public var `color`: String?
  public var `chapterTitle`: String?
  public init(
    bookId: Int64, cfi: String, selectedText: String? = nil, noteContent: String,
    color: String? = nil, chapterTitle: String? = nil
  ) {
    self.`bookId` = `bookId`
    self.`cfi` = `cfi`
    self.`selectedText` = `selectedText`
    self.`noteContent` = `noteContent`
    self.`color` = `color`
    self.`chapterTitle` = `chapterTitle`
  }
  enum CodingKeys: String, CodingKey {
    case `bookId` = "bookId"
    case `cfi` = "cfi"
    case `selectedText` = "selectedText"
    case `noteContent` = "noteContent"
    case `color` = "color"
    case `chapterTitle` = "chapterTitle"
  }
  public init(from decoder: any Decoder) throws {
    let c = try decoder.container(keyedBy: CodingKeys.self)
    self.`bookId` = try c.decode(Int64.self, forKey: .`bookId`)
    self.`cfi` = try c.decode(String.self, forKey: .`cfi`)
    self.`selectedText` = try c.decodeIfPresent(String.self, forKey: .`selectedText`)
    self.`noteContent` = try c.decode(String.self, forKey: .`noteContent`)
    self.`color` = try c.decodeIfPresent(String.self, forKey: .`color`)
    self.`chapterTitle` = try c.decodeIfPresent(String.self, forKey: .`chapterTitle`)
  }
  public func encode(to encoder: any Encoder) throws {
    var c = encoder.container(keyedBy: CodingKeys.self)
    try c.encode(`bookId`, forKey: .`bookId`)
    try c.encode(`cfi`, forKey: .`cfi`)
    try c.encodeIfPresent(`selectedText`, forKey: .`selectedText`)
    try c.encode(`noteContent`, forKey: .`noteContent`)
    try c.encodeIfPresent(`color`, forKey: .`color`)
    try c.encodeIfPresent(`chapterTitle`, forKey: .`chapterTitle`)
  }
  func grimmoryWireJSON() throws -> String {
    try grimmoryObject([
      ("bookId", try `bookId`.grimmoryWireJSON()),
      ("cfi", try `cfi`.grimmoryWireJSON()),
      ("selectedText", try `selectedText`.map { try $0.grimmoryWireJSON() }),
      ("noteContent", try `noteContent`.grimmoryWireJSON()),
      ("color", try `color`.map { try $0.grimmoryWireJSON() }),
      ("chapterTitle", try `chapterTitle`.map { try $0.grimmoryWireJSON() }),
    ])
  }
  public static func == (lhs: Self, rhs: Self) -> Bool {
    lhs.`bookId` == rhs.`bookId` && textKey(lhs.`cfi`) == textKey(rhs.`cfi`)
      && lhs.`selectedText`.map(textKey) == rhs.`selectedText`.map(textKey)
      && textKey(lhs.`noteContent`) == textKey(rhs.`noteContent`)
      && lhs.`color`.map(textKey) == rhs.`color`.map(textKey)
      && lhs.`chapterTitle`.map(textKey) == rhs.`chapterTitle`.map(textKey)
  }
  public func hash(into hasher: inout Hasher) {
    hasher.combine(`bookId`)
    hasher.combine(textKey(`cfi`))
    hasher.combine(`selectedText`.map(textKey))
    hasher.combine(textKey(`noteContent`))
    hasher.combine(`color`.map(textKey))
    hasher.combine(`chapterTitle`.map(textKey))
  }
}

public struct GrimmoryUpdateBookNoteV2RequestDto: Hashable, Sendable, ModelCopying, Codable,
  GrimmoryWireValue
{
  public var `noteContent`: String?
  public var `color`: String?
  public var `chapterTitle`: String?
  public init(noteContent: String? = nil, color: String? = nil, chapterTitle: String? = nil) {
    self.`noteContent` = `noteContent`
    self.`color` = `color`
    self.`chapterTitle` = `chapterTitle`
  }
  enum CodingKeys: String, CodingKey {
    case `noteContent` = "noteContent"
    case `color` = "color"
    case `chapterTitle` = "chapterTitle"
  }
  public init(from decoder: any Decoder) throws {
    let c = try decoder.container(keyedBy: CodingKeys.self)
    self.`noteContent` = try c.decodeIfPresent(String.self, forKey: .`noteContent`)
    self.`color` = try c.decodeIfPresent(String.self, forKey: .`color`)
    self.`chapterTitle` = try c.decodeIfPresent(String.self, forKey: .`chapterTitle`)
  }
  public func encode(to encoder: any Encoder) throws {
    var c = encoder.container(keyedBy: CodingKeys.self)
    try c.encodeIfPresent(`noteContent`, forKey: .`noteContent`)
    try c.encodeIfPresent(`color`, forKey: .`color`)
    try c.encodeIfPresent(`chapterTitle`, forKey: .`chapterTitle`)
  }
  func grimmoryWireJSON() throws -> String {
    try grimmoryObject([
      ("noteContent", try `noteContent`.map { try $0.grimmoryWireJSON() }),
      ("color", try `color`.map { try $0.grimmoryWireJSON() }),
      ("chapterTitle", try `chapterTitle`.map { try $0.grimmoryWireJSON() }),
    ])
  }
  public static func == (lhs: Self, rhs: Self) -> Bool {
    lhs.`noteContent`.map(textKey) == rhs.`noteContent`.map(textKey)
      && lhs.`color`.map(textKey) == rhs.`color`.map(textKey)
      && lhs.`chapterTitle`.map(textKey) == rhs.`chapterTitle`.map(textKey)
  }
  public func hash(into hasher: inout Hasher) {
    hasher.combine(`noteContent`.map(textKey))
    hasher.combine(`color`.map(textKey))
    hasher.combine(`chapterTitle`.map(textKey))
  }
}

public struct GrimmoryBookFileDto: Hashable, Sendable, ModelCopying, Codable, GrimmoryWireValue {
  public var `id`: Int64?
  public var `bookId`: Int64?
  public var `fileName`: String?
  public var `bookType`: String?
  public var `extension`: String?
  public init(
    id: Int64? = nil, bookId: Int64? = nil, fileName: String? = nil, bookType: String? = nil,
    extension: String? = nil
  ) {
    self.`id` = `id`
    self.`bookId` = `bookId`
    self.`fileName` = `fileName`
    self.`bookType` = `bookType`
    self.`extension` = `extension`
  }
  enum CodingKeys: String, CodingKey {
    case `id` = "id"
    case `bookId` = "bookId"
    case `fileName` = "fileName"
    case `bookType` = "bookType"
    case `extension` = "extension"
  }
  public init(from decoder: any Decoder) throws {
    let c = try decoder.container(keyedBy: CodingKeys.self)
    self.`id` = try c.decodeIfPresent(Int64.self, forKey: .`id`)
    self.`bookId` = try c.decodeIfPresent(Int64.self, forKey: .`bookId`)
    self.`fileName` = try c.decodeIfPresent(String.self, forKey: .`fileName`)
    self.`bookType` = try c.decodeIfPresent(String.self, forKey: .`bookType`)
    self.`extension` = try c.decodeIfPresent(String.self, forKey: .`extension`)
  }
  public func encode(to encoder: any Encoder) throws {
    var c = encoder.container(keyedBy: CodingKeys.self)
    try c.encodeIfPresent(`id`, forKey: .`id`)
    try c.encodeIfPresent(`bookId`, forKey: .`bookId`)
    try c.encodeIfPresent(`fileName`, forKey: .`fileName`)
    try c.encodeIfPresent(`bookType`, forKey: .`bookType`)
    try c.encodeIfPresent(`extension`, forKey: .`extension`)
  }
  func grimmoryWireJSON() throws -> String {
    try grimmoryObject([
      ("id", try `id`.map { try $0.grimmoryWireJSON() }),
      ("bookId", try `bookId`.map { try $0.grimmoryWireJSON() }),
      ("fileName", try `fileName`.map { try $0.grimmoryWireJSON() }),
      ("bookType", try `bookType`.map { try $0.grimmoryWireJSON() }),
      ("extension", try `extension`.map { try $0.grimmoryWireJSON() }),
    ])
  }
  public static func == (lhs: Self, rhs: Self) -> Bool {
    lhs.`id` == rhs.`id` && lhs.`bookId` == rhs.`bookId`
      && lhs.`fileName`.map(textKey) == rhs.`fileName`.map(textKey)
      && lhs.`bookType`.map(textKey) == rhs.`bookType`.map(textKey)
      && lhs.`extension`.map(textKey) == rhs.`extension`.map(textKey)
  }
  public func hash(into hasher: inout Hasher) {
    hasher.combine(`id`)
    hasher.combine(`bookId`)
    hasher.combine(`fileName`.map(textKey))
    hasher.combine(`bookType`.map(textKey))
    hasher.combine(`extension`.map(textKey))
  }
}

public struct GrimmoryBookMetadataDto: Hashable, Sendable, ModelCopying, Codable, GrimmoryWireValue
{
  public var `title`: String?
  public var `subtitle`: String?
  public var `description`: String?
  public var `seriesName`: String?
  public var `seriesNumber`: Float?
  public var `pageCount`: Int?
  public var `authors`: [String]?
  public var `publisher`: String?
  public var `categories`: [String]?
  public var `genres`: [String]?
  public var `tags`: [String]?
  public var `moods`: [String]?
  public var `language`: String?
  public var `coverUpdatedOn`: String?
  public var `publishedDate`: String?
  public init(
    title: String? = nil, subtitle: String? = nil, description: String? = nil,
    seriesName: String? = nil, seriesNumber: Float? = nil, pageCount: Int? = nil,
    authors: [String]? = nil, publisher: String? = nil, categories: [String]? = nil,
    genres: [String]? = nil, tags: [String]? = nil, moods: [String]? = nil, language: String? = nil,
    coverUpdatedOn: String? = nil, publishedDate: String? = nil
  ) {
    self.`title` = `title`
    self.`subtitle` = `subtitle`
    self.`description` = `description`
    self.`seriesName` = `seriesName`
    self.`seriesNumber` = `seriesNumber`
    self.`pageCount` = `pageCount`
    self.`authors` = `authors`
    self.`publisher` = `publisher`
    self.`categories` = `categories`
    self.`genres` = `genres`
    self.`tags` = `tags`
    self.`moods` = `moods`
    self.`language` = `language`
    self.`coverUpdatedOn` = `coverUpdatedOn`
    self.`publishedDate` = `publishedDate`
  }
  enum CodingKeys: String, CodingKey {
    case `title` = "title"
    case `subtitle` = "subtitle"
    case `description` = "description"
    case `seriesName` = "seriesName"
    case `seriesNumber` = "seriesNumber"
    case `pageCount` = "pageCount"
    case `authors` = "authors"
    case `publisher` = "publisher"
    case `categories` = "categories"
    case `genres` = "genres"
    case `tags` = "tags"
    case `moods` = "moods"
    case `language` = "language"
    case `coverUpdatedOn` = "coverUpdatedOn"
    case `publishedDate` = "publishedDate"
  }
  public init(from decoder: any Decoder) throws {
    let c = try decoder.container(keyedBy: CodingKeys.self)
    self.`title` = try c.decodeIfPresent(String.self, forKey: .`title`)
    self.`subtitle` = try c.decodeIfPresent(String.self, forKey: .`subtitle`)
    self.`description` = try c.decodeIfPresent(String.self, forKey: .`description`)
    self.`seriesName` = try c.decodeIfPresent(String.self, forKey: .`seriesName`)
    self.`seriesNumber` = try c.decodeIfPresent(Float.self, forKey: .`seriesNumber`)
    self.`pageCount` = try c.decodeIfPresent(Int.self, forKey: .`pageCount`)
    self.`authors` = try c.decodeIfPresent([String].self, forKey: .`authors`)
    self.`publisher` = try c.decodeIfPresent(String.self, forKey: .`publisher`)
    self.`categories` = try c.decodeIfPresent([String].self, forKey: .`categories`)
    self.`genres` = try c.decodeIfPresent([String].self, forKey: .`genres`)
    self.`tags` = try c.decodeIfPresent([String].self, forKey: .`tags`)
    self.`moods` = try c.decodeIfPresent([String].self, forKey: .`moods`)
    self.`language` = try c.decodeIfPresent(String.self, forKey: .`language`)
    self.`coverUpdatedOn` = try c.decodeIfPresent(String.self, forKey: .`coverUpdatedOn`)
    self.`publishedDate` = try c.decodeIfPresent(String.self, forKey: .`publishedDate`)
  }
  public func encode(to encoder: any Encoder) throws {
    var c = encoder.container(keyedBy: CodingKeys.self)
    try c.encodeIfPresent(`title`, forKey: .`title`)
    try c.encodeIfPresent(`subtitle`, forKey: .`subtitle`)
    try c.encodeIfPresent(`description`, forKey: .`description`)
    try c.encodeIfPresent(`seriesName`, forKey: .`seriesName`)
    try c.encodeIfPresent(`seriesNumber`, forKey: .`seriesNumber`)
    try c.encodeIfPresent(`pageCount`, forKey: .`pageCount`)
    try c.encodeIfPresent(`authors`, forKey: .`authors`)
    try c.encodeIfPresent(`publisher`, forKey: .`publisher`)
    try c.encodeIfPresent(`categories`, forKey: .`categories`)
    try c.encodeIfPresent(`genres`, forKey: .`genres`)
    try c.encodeIfPresent(`tags`, forKey: .`tags`)
    try c.encodeIfPresent(`moods`, forKey: .`moods`)
    try c.encodeIfPresent(`language`, forKey: .`language`)
    try c.encodeIfPresent(`coverUpdatedOn`, forKey: .`coverUpdatedOn`)
    try c.encodeIfPresent(`publishedDate`, forKey: .`publishedDate`)
  }
  func grimmoryWireJSON() throws -> String {
    try grimmoryObject([
      ("title", try `title`.map { try $0.grimmoryWireJSON() }),
      ("subtitle", try `subtitle`.map { try $0.grimmoryWireJSON() }),
      ("description", try `description`.map { try $0.grimmoryWireJSON() }),
      ("seriesName", try `seriesName`.map { try $0.grimmoryWireJSON() }),
      ("seriesNumber", try `seriesNumber`.map { try $0.grimmoryWireJSON() }),
      ("pageCount", try `pageCount`.map { try $0.grimmoryWireJSON() }),
      ("authors", try `authors`.map { try $0.grimmoryWireJSON() }),
      ("publisher", try `publisher`.map { try $0.grimmoryWireJSON() }),
      ("categories", try `categories`.map { try $0.grimmoryWireJSON() }),
      ("genres", try `genres`.map { try $0.grimmoryWireJSON() }),
      ("tags", try `tags`.map { try $0.grimmoryWireJSON() }),
      ("moods", try `moods`.map { try $0.grimmoryWireJSON() }),
      ("language", try `language`.map { try $0.grimmoryWireJSON() }),
      ("coverUpdatedOn", try `coverUpdatedOn`.map { try $0.grimmoryWireJSON() }),
      ("publishedDate", try `publishedDate`.map { try $0.grimmoryWireJSON() }),
    ])
  }
  public static func == (lhs: Self, rhs: Self) -> Bool {
    lhs.`title`.map(textKey) == rhs.`title`.map(textKey)
      && lhs.`subtitle`.map(textKey) == rhs.`subtitle`.map(textKey)
      && lhs.`description`.map(textKey) == rhs.`description`.map(textKey)
      && lhs.`seriesName`.map(textKey) == rhs.`seriesName`.map(textKey)
      && lhs.`seriesNumber` == rhs.`seriesNumber` && lhs.`pageCount` == rhs.`pageCount`
      && lhs.`authors`.map { $0.map(textKey) } == rhs.`authors`.map { $0.map(textKey) }
      && lhs.`publisher`.map(textKey) == rhs.`publisher`.map(textKey)
      && lhs.`categories`.map { $0.map(textKey) } == rhs.`categories`.map { $0.map(textKey) }
      && lhs.`genres`.map { $0.map(textKey) } == rhs.`genres`.map { $0.map(textKey) }
      && lhs.`tags`.map { $0.map(textKey) } == rhs.`tags`.map { $0.map(textKey) }
      && lhs.`moods`.map { $0.map(textKey) } == rhs.`moods`.map { $0.map(textKey) }
      && lhs.`language`.map(textKey) == rhs.`language`.map(textKey)
      && lhs.`coverUpdatedOn`.map(textKey) == rhs.`coverUpdatedOn`.map(textKey)
      && lhs.`publishedDate`.map(textKey) == rhs.`publishedDate`.map(textKey)
  }
  public func hash(into hasher: inout Hasher) {
    hasher.combine(`title`.map(textKey))
    hasher.combine(`subtitle`.map(textKey))
    hasher.combine(`description`.map(textKey))
    hasher.combine(`seriesName`.map(textKey))
    hasher.combine(`seriesNumber`)
    hasher.combine(`pageCount`)
    hasher.combine(`authors`.map { $0.map(textKey) })
    hasher.combine(`publisher`.map(textKey))
    hasher.combine(`categories`.map { $0.map(textKey) })
    hasher.combine(`genres`.map { $0.map(textKey) })
    hasher.combine(`tags`.map { $0.map(textKey) })
    hasher.combine(`moods`.map { $0.map(textKey) })
    hasher.combine(`language`.map(textKey))
    hasher.combine(`coverUpdatedOn`.map(textKey))
    hasher.combine(`publishedDate`.map(textKey))
  }
}

public struct GrimmoryPdfProgressDto: Hashable, Sendable, ModelCopying, Codable, GrimmoryWireValue {
  public var `page`: Int?
  public var `percentage`: Float?
  public init(page: Int? = nil, percentage: Float? = nil) {
    self.`page` = `page`
    self.`percentage` = `percentage`
  }
  enum CodingKeys: String, CodingKey {
    case `page` = "page"
    case `percentage` = "percentage"
  }
  public init(from decoder: any Decoder) throws {
    let c = try decoder.container(keyedBy: CodingKeys.self)
    self.`page` = try c.decodeIfPresent(Int.self, forKey: .`page`)
    self.`percentage` = try c.decodeIfPresent(Float.self, forKey: .`percentage`)
  }
  public func encode(to encoder: any Encoder) throws {
    var c = encoder.container(keyedBy: CodingKeys.self)
    try c.encodeIfPresent(`page`, forKey: .`page`)
    try c.encodeIfPresent(`percentage`, forKey: .`percentage`)
  }
  func grimmoryWireJSON() throws -> String {
    try grimmoryObject([
      ("page", try `page`.map { try $0.grimmoryWireJSON() }),
      ("percentage", try `percentage`.map { try $0.grimmoryWireJSON() }),
    ])
  }
  public static func == (lhs: Self, rhs: Self) -> Bool {
    lhs.`page` == rhs.`page` && lhs.`percentage` == rhs.`percentage`
  }
  public func hash(into hasher: inout Hasher) {
    hasher.combine(`page`)
    hasher.combine(`percentage`)
  }
}

public struct GrimmoryCbxProgressDto: Hashable, Sendable, ModelCopying, Codable, GrimmoryWireValue {
  public var `page`: Int?
  public var `percentage`: Float?
  public init(page: Int? = nil, percentage: Float? = nil) {
    self.`page` = `page`
    self.`percentage` = `percentage`
  }
  enum CodingKeys: String, CodingKey {
    case `page` = "page"
    case `percentage` = "percentage"
  }
  public init(from decoder: any Decoder) throws {
    let c = try decoder.container(keyedBy: CodingKeys.self)
    self.`page` = try c.decodeIfPresent(Int.self, forKey: .`page`)
    self.`percentage` = try c.decodeIfPresent(Float.self, forKey: .`percentage`)
  }
  public func encode(to encoder: any Encoder) throws {
    var c = encoder.container(keyedBy: CodingKeys.self)
    try c.encodeIfPresent(`page`, forKey: .`page`)
    try c.encodeIfPresent(`percentage`, forKey: .`percentage`)
  }
  func grimmoryWireJSON() throws -> String {
    try grimmoryObject([
      ("page", try `page`.map { try $0.grimmoryWireJSON() }),
      ("percentage", try `percentage`.map { try $0.grimmoryWireJSON() }),
    ])
  }
  public static func == (lhs: Self, rhs: Self) -> Bool {
    lhs.`page` == rhs.`page` && lhs.`percentage` == rhs.`percentage`
  }
  public func hash(into hasher: inout Hasher) {
    hasher.combine(`page`)
    hasher.combine(`percentage`)
  }
}

public struct GrimmoryEpubProgressDto: Hashable, Sendable, ModelCopying, Codable, GrimmoryWireValue
{
  public var `cfi`: String?
  public var `href`: String?
  public var `percentage`: Float?
  public var `ttsPositionCfi`: String?
  public var `contentSourceProgressPercent`: Float?
  public init(
    cfi: String? = nil, href: String? = nil, percentage: Float? = nil,
    ttsPositionCfi: String? = nil, contentSourceProgressPercent: Float? = nil
  ) {
    self.`cfi` = `cfi`
    self.`href` = `href`
    self.`percentage` = `percentage`
    self.`ttsPositionCfi` = `ttsPositionCfi`
    self.`contentSourceProgressPercent` = `contentSourceProgressPercent`
  }
  enum CodingKeys: String, CodingKey {
    case `cfi` = "cfi"
    case `href` = "href"
    case `percentage` = "percentage"
    case `ttsPositionCfi` = "ttsPositionCfi"
    case `contentSourceProgressPercent` = "contentSourceProgressPercent"
  }
  public init(from decoder: any Decoder) throws {
    let c = try decoder.container(keyedBy: CodingKeys.self)
    self.`cfi` = try c.decodeIfPresent(String.self, forKey: .`cfi`)
    self.`href` = try c.decodeIfPresent(String.self, forKey: .`href`)
    self.`percentage` = try c.decodeIfPresent(Float.self, forKey: .`percentage`)
    self.`ttsPositionCfi` = try c.decodeIfPresent(String.self, forKey: .`ttsPositionCfi`)
    self.`contentSourceProgressPercent` = try c.decodeIfPresent(
      Float.self, forKey: .`contentSourceProgressPercent`)
  }
  public func encode(to encoder: any Encoder) throws {
    var c = encoder.container(keyedBy: CodingKeys.self)
    try c.encodeIfPresent(`cfi`, forKey: .`cfi`)
    try c.encodeIfPresent(`href`, forKey: .`href`)
    try c.encodeIfPresent(`percentage`, forKey: .`percentage`)
    try c.encodeIfPresent(`ttsPositionCfi`, forKey: .`ttsPositionCfi`)
    try c.encodeIfPresent(`contentSourceProgressPercent`, forKey: .`contentSourceProgressPercent`)
  }
  func grimmoryWireJSON() throws -> String {
    try grimmoryObject([
      ("cfi", try `cfi`.map { try $0.grimmoryWireJSON() }),
      ("href", try `href`.map { try $0.grimmoryWireJSON() }),
      ("percentage", try `percentage`.map { try $0.grimmoryWireJSON() }),
      ("ttsPositionCfi", try `ttsPositionCfi`.map { try $0.grimmoryWireJSON() }),
      (
        "contentSourceProgressPercent",
        try `contentSourceProgressPercent`.map { try $0.grimmoryWireJSON() }
      ),
    ])
  }
  public static func == (lhs: Self, rhs: Self) -> Bool {
    lhs.`cfi`.map(textKey) == rhs.`cfi`.map(textKey)
      && lhs.`href`.map(textKey) == rhs.`href`.map(textKey) && lhs.`percentage` == rhs.`percentage`
      && lhs.`ttsPositionCfi`.map(textKey) == rhs.`ttsPositionCfi`.map(textKey)
      && lhs.`contentSourceProgressPercent` == rhs.`contentSourceProgressPercent`
  }
  public func hash(into hasher: inout Hasher) {
    hasher.combine(`cfi`.map(textKey))
    hasher.combine(`href`.map(textKey))
    hasher.combine(`percentage`)
    hasher.combine(`ttsPositionCfi`.map(textKey))
    hasher.combine(`contentSourceProgressPercent`)
  }
}

public struct GrimmoryReadProgressRequestDto: Hashable, Sendable, ModelCopying, Codable,
  GrimmoryWireValue
{
  public var `bookId`: Int64
  public var `fileProgress`: GrimmoryBookFileProgressDto?
  public var `deprecatedEpubProgress`: GrimmoryEpubProgressDto?
  public var `deprecatedPdfProgress`: GrimmoryPdfProgressDto?
  public var `deprecatedCbxProgress`: GrimmoryCbxProgressDto?
  public var `dateFinished`: GrimmoryJSON?
  public init(
    bookId: Int64, fileProgress: GrimmoryBookFileProgressDto? = nil,
    deprecatedEpubProgress: GrimmoryEpubProgressDto? = nil,
    deprecatedPdfProgress: GrimmoryPdfProgressDto? = nil,
    deprecatedCbxProgress: GrimmoryCbxProgressDto? = nil, dateFinished: GrimmoryJSON? = nil
  ) {
    self.`bookId` = `bookId`
    self.`fileProgress` = `fileProgress`
    self.`deprecatedEpubProgress` = `deprecatedEpubProgress`
    self.`deprecatedPdfProgress` = `deprecatedPdfProgress`
    self.`deprecatedCbxProgress` = `deprecatedCbxProgress`
    self.`dateFinished` = `dateFinished`
  }
  enum CodingKeys: String, CodingKey {
    case `bookId` = "bookId"
    case `fileProgress` = "fileProgress"
    case `deprecatedEpubProgress` = "epubProgress"
    case `deprecatedPdfProgress` = "pdfProgress"
    case `deprecatedCbxProgress` = "cbxProgress"
    case `dateFinished` = "dateFinished"
  }
  public init(from decoder: any Decoder) throws {
    let c = try decoder.container(keyedBy: CodingKeys.self)
    self.`bookId` = try c.decode(Int64.self, forKey: .`bookId`)
    self.`fileProgress` = try c.decodeIfPresent(
      GrimmoryBookFileProgressDto.self, forKey: .`fileProgress`)
    self.`deprecatedEpubProgress` = try c.decodeIfPresent(
      GrimmoryEpubProgressDto.self, forKey: .`deprecatedEpubProgress`)
    self.`deprecatedPdfProgress` = try c.decodeIfPresent(
      GrimmoryPdfProgressDto.self, forKey: .`deprecatedPdfProgress`)
    self.`deprecatedCbxProgress` = try c.decodeIfPresent(
      GrimmoryCbxProgressDto.self, forKey: .`deprecatedCbxProgress`)
    self.`dateFinished` =
      try c.contains(.`dateFinished`) ? c.decode(GrimmoryJSON.self, forKey: .`dateFinished`) : nil
  }
  public func encode(to encoder: any Encoder) throws {
    var c = encoder.container(keyedBy: CodingKeys.self)
    try c.encode(`bookId`, forKey: .`bookId`)
    try c.encodeIfPresent(`fileProgress`, forKey: .`fileProgress`)
    try c.encodeIfPresent(`deprecatedEpubProgress`, forKey: .`deprecatedEpubProgress`)
    try c.encodeIfPresent(`deprecatedPdfProgress`, forKey: .`deprecatedPdfProgress`)
    try c.encodeIfPresent(`deprecatedCbxProgress`, forKey: .`deprecatedCbxProgress`)
    try c.encodeIfPresent(`dateFinished`, forKey: .`dateFinished`)
  }
  func grimmoryWireJSON() throws -> String {
    try grimmoryObject([
      ("bookId", try `bookId`.grimmoryWireJSON()),
      ("fileProgress", try `fileProgress`.map { try $0.grimmoryWireJSON() }),
      ("epubProgress", try `deprecatedEpubProgress`.map { try $0.grimmoryWireJSON() }),
      ("pdfProgress", try `deprecatedPdfProgress`.map { try $0.grimmoryWireJSON() }),
      ("cbxProgress", try `deprecatedCbxProgress`.map { try $0.grimmoryWireJSON() }),
      ("dateFinished", try `dateFinished`.map { try $0.grimmoryWireJSON() }),
    ])
  }
  public static func == (lhs: Self, rhs: Self) -> Bool {
    lhs.`bookId` == rhs.`bookId` && lhs.`fileProgress` == rhs.`fileProgress`
      && lhs.`deprecatedEpubProgress` == rhs.`deprecatedEpubProgress`
      && lhs.`deprecatedPdfProgress` == rhs.`deprecatedPdfProgress`
      && lhs.`deprecatedCbxProgress` == rhs.`deprecatedCbxProgress`
      && lhs.`dateFinished` == rhs.`dateFinished`
  }
  public func hash(into hasher: inout Hasher) {
    hasher.combine(`bookId`)
    hasher.combine(`fileProgress`)
    hasher.combine(`deprecatedEpubProgress`)
    hasher.combine(`deprecatedPdfProgress`)
    hasher.combine(`deprecatedCbxProgress`)
    hasher.combine(`dateFinished`)
  }
}

public struct GrimmoryBookFileProgressDto: Hashable, Sendable, ModelCopying, Codable,
  GrimmoryWireValue
{
  public var `bookFileId`: Int64
  public var `positionData`: String?
  public var `positionHref`: String?
  public var `progressPercent`: Float
  public var `ttsPositionCfi`: String?
  public var `contentSourceProgressPercent`: Float?
  public init(
    bookFileId: Int64, positionData: String? = nil, positionHref: String? = nil,
    progressPercent: Float, ttsPositionCfi: String? = nil,
    contentSourceProgressPercent: Float? = nil
  ) {
    self.`bookFileId` = `bookFileId`
    self.`positionData` = `positionData`
    self.`positionHref` = `positionHref`
    self.`progressPercent` = `progressPercent`
    self.`ttsPositionCfi` = `ttsPositionCfi`
    self.`contentSourceProgressPercent` = `contentSourceProgressPercent`
  }
  enum CodingKeys: String, CodingKey {
    case `bookFileId` = "bookFileId"
    case `positionData` = "positionData"
    case `positionHref` = "positionHref"
    case `progressPercent` = "progressPercent"
    case `ttsPositionCfi` = "ttsPositionCfi"
    case `contentSourceProgressPercent` = "contentSourceProgressPercent"
  }
  public init(from decoder: any Decoder) throws {
    let c = try decoder.container(keyedBy: CodingKeys.self)
    self.`bookFileId` = try c.decode(Int64.self, forKey: .`bookFileId`)
    self.`positionData` = try c.decodeIfPresent(String.self, forKey: .`positionData`)
    self.`positionHref` = try c.decodeIfPresent(String.self, forKey: .`positionHref`)
    self.`progressPercent` = try c.decode(Float.self, forKey: .`progressPercent`)
    self.`ttsPositionCfi` = try c.decodeIfPresent(String.self, forKey: .`ttsPositionCfi`)
    self.`contentSourceProgressPercent` = try c.decodeIfPresent(
      Float.self, forKey: .`contentSourceProgressPercent`)
  }
  public func encode(to encoder: any Encoder) throws {
    var c = encoder.container(keyedBy: CodingKeys.self)
    try c.encode(`bookFileId`, forKey: .`bookFileId`)
    try c.encodeIfPresent(`positionData`, forKey: .`positionData`)
    try c.encodeIfPresent(`positionHref`, forKey: .`positionHref`)
    try c.encode(`progressPercent`, forKey: .`progressPercent`)
    try c.encodeIfPresent(`ttsPositionCfi`, forKey: .`ttsPositionCfi`)
    try c.encodeIfPresent(`contentSourceProgressPercent`, forKey: .`contentSourceProgressPercent`)
  }
  func grimmoryWireJSON() throws -> String {
    try grimmoryObject([
      ("bookFileId", try `bookFileId`.grimmoryWireJSON()),
      ("positionData", try `positionData`.map { try $0.grimmoryWireJSON() }),
      ("positionHref", try `positionHref`.map { try $0.grimmoryWireJSON() }),
      ("progressPercent", try `progressPercent`.grimmoryWireJSON()),
      ("ttsPositionCfi", try `ttsPositionCfi`.map { try $0.grimmoryWireJSON() }),
      (
        "contentSourceProgressPercent",
        try `contentSourceProgressPercent`.map { try $0.grimmoryWireJSON() }
      ),
    ])
  }
  public static func == (lhs: Self, rhs: Self) -> Bool {
    lhs.`bookFileId` == rhs.`bookFileId`
      && lhs.`positionData`.map(textKey) == rhs.`positionData`.map(textKey)
      && lhs.`positionHref`.map(textKey) == rhs.`positionHref`.map(textKey)
      && lhs.`progressPercent` == rhs.`progressPercent`
      && lhs.`ttsPositionCfi`.map(textKey) == rhs.`ttsPositionCfi`.map(textKey)
      && lhs.`contentSourceProgressPercent` == rhs.`contentSourceProgressPercent`
  }
  public func hash(into hasher: inout Hasher) {
    hasher.combine(`bookFileId`)
    hasher.combine(`positionData`.map(textKey))
    hasher.combine(`positionHref`.map(textKey))
    hasher.combine(`progressPercent`)
    hasher.combine(`ttsPositionCfi`.map(textKey))
    hasher.combine(`contentSourceProgressPercent`)
  }
}

// JSONEncoder discards object order. Keep the tree's order and numeric lexemes, and
// encode DTO fields in Kotlin declaration order; scalars use CoreNetwork's coders.
protocol GrimmoryWireValue: Sendable { func grimmoryWireJSON() throws -> String }
func grimmoryObject(_ fields: [(String, String?)]) throws -> String {
  "{"
    + (try fields.compactMap { key, value in
      try value.map { try key.grimmoryWireJSON() + ":" + $0 }
    }).joined(separator: ",") + "}"
}
func grimmoryScalar<T: Encodable>(_ value: T) throws -> String {
  let encoder = LenientJson.encoder()
  encoder.outputFormatting = [.withoutEscapingSlashes]
  return String(decoding: try encoder.encode(value), as: UTF8.self)
}
extension String: GrimmoryWireValue {
  func grimmoryWireJSON() throws -> String { try grimmoryScalar(self) }
}
extension Int: GrimmoryWireValue { func grimmoryWireJSON() throws -> String { String(self) } }
extension Int64: GrimmoryWireValue { func grimmoryWireJSON() throws -> String { String(self) } }
extension Bool: GrimmoryWireValue { func grimmoryWireJSON() throws -> String { String(self) } }
extension Float: GrimmoryWireValue {
  func grimmoryWireJSON() throws -> String {
    guard isFinite else { throw GrimmoryError("Non-finite JSON float") }
    return grimmoryFloatingJSON(String(self))
  }
}
extension Array: GrimmoryWireValue where Element: GrimmoryWireValue {
  func grimmoryWireJSON() throws -> String {
    "[" + (try map { try $0.grimmoryWireJSON() }).joined(separator: ",") + "]"
  }
}
struct GrimmoryJSONError: Error {
  let message: String
  init(_ message: String) { self.message = message }
}
public indirect enum GrimmoryJSON: Hashable, Sendable, Codable, GrimmoryWireValue {
  case null
  case bool(Bool)
  case number(String)
  case string(String)
  case array([GrimmoryJSON])
  case object([(String, GrimmoryJSON)])
  public static func == (a: Self, b: Self) -> Bool {
    switch (a, b) {
    case (.null, .null): true
    case (.bool(let x), .bool(let y)): x == y
    case (.string(let x), .string(let y)), (.number(let x), .number(let y)): textEquals(x, y)
    case (.array(let x), .array(let y)): x == y
    case (.object(let x), .object(let y)):
      x.count == y.count && x.allSatisfy { k, v in y.first { textEquals($0.0, k) }?.1 == v }
    default: false
    }
  }
  public func hash(into hasher: inout Hasher) {
    switch self {
    case .null: hasher.combine(0)
    case .bool(let v):
      hasher.combine(1)
      hasher.combine(v)
    case .number(let v):
      hasher.combine(2)
      hasher.combine(textKey(v))
    case .string(let v):
      hasher.combine(3)
      hasher.combine(textKey(v))
    case .array(let v):
      hasher.combine(4)
      hasher.combine(v)
    case .object(let fields):
      hasher.combine(5)
      for (k, v) in fields.sorted(by: { $0.0.utf16.lexicographicallyPrecedes($1.0.utf16) }) {
        hasher.combine(textKey(k))
        hasher.combine(v)
      }
    }
  }
  var text: String? { if case .string(let s) = self { s } else { nil } }
  var content: String? {
    switch self {
    case .null: "null"
    case .string(let s), .number(let s): s
    case .bool(let b): String(b)
    default: nil
    }
  }
  var elements: [Self]? { if case .array(let a) = self { a } else { nil } }
  var fields: [(String, Self)]? { if case .object(let o) = self { o } else { nil } }
  subscript(_ key: String) -> Self? { fields?.first { textEquals($0.0, key) }?.1 }
  func grimmoryWireJSON() throws -> String {
    switch self {
    case .null: return "null"
    case .bool(let b): return String(b)
    case .number(let s): return s
    case .string(let s): return try s.grimmoryWireJSON()
    case .array(let a): return try a.grimmoryWireJSON()
    case .object(let o): return try grimmoryObject(o.map { ($0.0, try $0.1.grimmoryWireJSON()) })
    }
  }
  static func parse(_ data: Data) throws -> Self {
    var parser = OrderedJSONParser(bytes: Array(data))
    let result = try parser.value()
    parser.whitespace()
    guard parser.index == parser.bytes.count else { throw GrimmoryJSONError("Trailing JSON data") }
    return result
  }
  public init(from decoder: any Decoder) throws {
    // JSONDecoder has no ordered-key API. grimmoryDecode supplies the original tree,
    // addressed using codingPath, including indexes inside server response arrays.
    if let key = CodingUserInfoKey(rawValue: "grimmory.tree"),
      var tree = decoder.userInfo[key] as? GrimmoryJSON
    {
      for part in decoder.codingPath {
        if let a = tree.elements, let i = part.intValue, a.indices.contains(i) {
          tree = a[i]
        } else if let next = tree[part.stringValue] {
          tree = next
        } else {
          throw GrimmoryJSONError("Missing JSON tree path")
        }
      }
      self = tree
      return
    }
    let c = try decoder.singleValueContainer()
    if c.decodeNil() {
      self = .null
    } else if let s = try? c.decode(String.self) {
      self = .string(s)
    } else if let b = try? c.decode(Bool.self) {
      self = .bool(b)
    } else if let i = try? c.decode(Int64.self) {
      self = .number(String(i))
    } else if let d = try? c.decode(Double.self) {
      self = .number(String(d))
    } else if let a = try? c.decode([Self].self) {
      self = .array(a)
    } else {
      throw GrimmoryJSONError("Ordered objects must be decoded with grimmoryDecode")
    }
  }
  public func encode(to encoder: any Encoder) throws {
    var c = encoder.singleValueContainer()
    switch self {
    case .null: try c.encodeNil()
    case .string(let s): try c.encode(s)
    case .bool(let b): try c.encode(b)
    case .number(let n):
      if let i = Int64(n) {
        try c.encode(i)
      } else if let d = Double(n), d.isFinite {
        try c.encode(d)
      } else {
        throw GrimmoryJSONError("Invalid JSON number")
      }
    case .array(let a): try c.encode(a)
    case .object(let fields):
      var container = encoder.container(keyedBy: GrimmoryCodingKey.self)
      for (key, value) in fields { try container.encode(value, forKey: GrimmoryCodingKey(key)) }
    }
  }
}
private struct GrimmoryCodingKey: CodingKey {
  let stringValue: String
  var intValue: Int? { nil }
  init(_ value: String) { stringValue = value }
  init?(stringValue: String) { self.init(stringValue) }
  init?(intValue: Int) { return nil }
}
func grimmoryDecode<T: Decodable>(_ type: T.Type, from data: Data) throws -> T {
  let decoder = LenientJson.decoder()
  if let key = CodingUserInfoKey(rawValue: "grimmory.tree") {
    decoder.userInfo[key] = try GrimmoryJSON.parse(data)
  }
  return try decoder.decode(type, from: data)
}
private struct OrderedJSONParser {
  let bytes: [UInt8]
  var index = 0
  mutating func whitespace() {
    while index < bytes.count && [9, 10, 13, 32].contains(bytes[index]) { index += 1 }
  }
  mutating func consume(_ byte: UInt8) -> Bool {
    whitespace()
    guard index < bytes.count, bytes[index] == byte else { return false }
    index += 1
    return true
  }
  mutating func value() throws -> GrimmoryJSON {
    whitespace()
    guard index < bytes.count else { throw GrimmoryJSONError("Unexpected end of JSON") }
    if consume(123) {
      var fields: [(String, GrimmoryJSON)] = []
      if consume(125) { return .object(fields) }
      repeat {
        guard case .string(let key) = try value(), consume(58) else {
          throw GrimmoryJSONError("Expected object key and colon")
        }
        let next = try value()
        if let position = fields.firstIndex(where: { textEquals($0.0, key) }) {
          fields[position].1 = next
        } else {
          fields.append((key, next))
        }
      } while consume(44)
      guard consume(125) else { throw GrimmoryJSONError("Expected closing brace") }
      return .object(fields)
    }
    if consume(91) {
      var values: [GrimmoryJSON] = []
      if consume(93) { return .array(values) }
      repeat { values.append(try value()) } while consume(44)
      guard consume(93) else { throw GrimmoryJSONError("Expected closing bracket") }
      return .array(values)
    }
    let start = index
    if bytes[index] == 34 {
      index += 1
      while index < bytes.count {
        let byte = bytes[index]
        index += 1
        if byte == 34 {
          return .string(
            try LenientJson.decoder().decode(String.self, from: Data(bytes[start..<index])))
        }
        if byte == 92 { index += 1 }
      }
      throw GrimmoryJSONError("Unterminated JSON string")
    }
    while index < bytes.count && ![9, 10, 13, 32, 44, 93, 125].contains(bytes[index]) { index += 1 }
    let token = Data(bytes[start..<index])
    let text = String(decoding: token, as: UTF8.self)
    if text == "null" { return .null }
    if text == "true" { return .bool(true) }
    if text == "false" { return .bool(false) }
    _ = try LenientJson.decoder().decode(Decimal.self, from: token)
    return .number(text)
  }
}

extension GrimmoryLoginResponseDto {
  public func toSession() throws -> GrimmorySession {
    guard let accessToken = nonblank(accessToken) else {
      throw GrimmoryError("Grimmory login response did not include an access token.")
    }
    guard let refreshToken = nonblank(refreshToken) else {
      throw GrimmoryError("Grimmory login response did not include a refresh token.")
    }
    return GrimmorySession(
      accessToken: accessToken, refreshToken: refreshToken,
      isDefaultPassword: isDefaultPassword.map { caseInsensitiveCompare($0, "true") == 0 } ?? false)
  }
}
extension GrimmoryJSON {
  func toLoginSession() throws -> GrimmorySession {
    guard fields != nil else { throw GrimmoryJSONError("Expected JsonObject") }
    func optional(_ key: String) throws -> String? {
      guard let value = self[key] else { return nil }
      guard let content = value.content else {
        throw GrimmoryArgumentError("Element is not a JsonPrimitive")
      }
      return nonblank(content)
    }
    func required(_ keys: [String]) throws -> String? {
      for key in keys { if let value = try optional(key) { return value } }
      return nil
    }
    guard let access = try required(["accessToken", "access_token", "token"]) else {
      throw GrimmoryError("Grimmory login response did not include an access token.")
    }
    guard let refresh = try required(["refreshToken", "refresh_token"]) else {
      throw GrimmoryError("Grimmory login response did not include a refresh token.")
    }
    return GrimmorySession(
      accessToken: access, refreshToken: refresh,
      isDefaultPassword: try optional("isDefaultPassword").map {
        caseInsensitiveCompare($0, "true") == 0
      } ?? false)
  }
}
extension GrimmoryApiErrorDto {
  public func toUserMessage(statusDescription: String) -> String {
    nonblank(message) ?? nonblank(detail) ?? nonblank(error) ?? statusDescription
  }
}
extension GrimmoryLibraryDto {
  public func toDomain() -> Library? {
    guard let id else { return nil }
    let remote = String(id)
    return Library(
      id: SourceType.GRIMMORY.remoteLibraryId(remote), sourceType: .GRIMMORY,
      title: nonblank(name) ?? "Library \(remote)", remoteId: remote, contentType: .BOOKS)
  }
}
extension GrimmoryBookDto {
  public func toDomain(baseUrl: String) -> ReadableItem? { toCatalogEntry(baseUrl: baseUrl)?.item }
  public func toCatalogEntry(baseUrl: String, progressStateIncluded: Bool = true)
    -> GrimmoryBookCatalogEntry?
  {
    guard let id, let libraryId, let file = primaryFile,
      let format = readableFormatFromTypeOrExtension(
        type: file.bookType, extension: file.extension, fileName: file.fileName)
    else { return nil }
    let bookId = String(id)
    let genres = grimmoryFacetNames(metadata?.genres)
    let item = ReadableItem(
      id: SourceType.GRIMMORY.remoteItemId(bookId), sourceType: .GRIMMORY,
      libraryId: SourceType.GRIMMORY.remoteLibraryId(String(libraryId)), remoteId: bookId,
      remoteFileId: file.id.map(String.init),
      remoteFileType: nonblank(file.bookType) ?? format.rawValue,
      title: nonblank(metadata?.title) ?? nonblank(title) ?? nonblank(file.fileName)
        ?? "Book \(bookId)",
      format: format, kind: format == .CBZ || format == .CBR ? .COMIC : .BOOK,
      pageCount: metadata?.pageCount,
      coverUrl: grimmoryBookCoverUrl(
        baseUrl: baseUrl, bookId: bookId, coverUpdatedOn: metadata?.coverUpdatedOn),
      description: metadata?.description, addedAtEpochMillis: toServerEpochMillisOrNull(addedOn),
      publishedYear: publishedYearOf(metadata?.publishedDate),
      bookMetadata: BookMetadata(
        author: metadata?.authors?.first { nonblank($0) != nil },
        authors: grimmoryFacetNames(metadata?.authors),
        seriesName: metadata?.seriesName.flatMap { nonblank(trimmed($0)) },
        publishers: grimmoryFacetNames(metadata?.publisher),
        genres: genres.isEmpty ? grimmoryFacetNames(metadata?.categories) : genres,
        tags: grimmoryFacetNames(metadata?.tags), languages: grimmoryFacetNames(metadata?.language),
        moods: grimmoryFacetNames(metadata?.moods)))
    let progress = toReadingProgress(item: item)
    return GrimmoryBookCatalogEntry(
      item: item, progress: progress,
      isExplicitUnreadReset: progressStateIncluded && progress == nil,
      personalRating: personalRating, readStatus: readStatus,
      dateFinished: dateFinished ?? dateFinishedSnake, lastReadTime: lastReadTime)
  }
}
private func grimmoryFacetNames(_ values: [String]?) -> [String] {
  distinctBy((values ?? []).compactMap { nonblank(trimmed($0)) }) { textKey(rootLower($0)) }
}
private func grimmoryFacetNames(_ value: String?) -> [String] {
  value.flatMap { nonblank(trimmed($0)) }.map { [$0] } ?? []
}
func grimmoryTrimSlashes(_ value: String) -> String {
  String(value.reversed().drop(while: { $0 == "/" }).reversed())
}
public func grimmoryBookCoverUrl(baseUrl: String, bookId: String, coverUpdatedOn: String? = nil)
  -> String
{
  grimmoryTrimSlashes(baseUrl) + "/api/v1/media/book/" + bookId + "/cover"
    + (toServerEpochMillisOrNull(coverUpdatedOn).map { "?v=\($0)" } ?? "")
}
// toLongOrNull has the same digit syntax as CoreModel's toIntOrNull, but a 64-bit bound.
public func grimmoryLongOrNull(_ value: String) -> Int64? {
  var ascii = ""
  for (i, u) in value.utf16.enumerated() {
    if i == 0 && (u == 43 || u == 45) {
      ascii += u == 43 ? "+" : "-"
      continue
    }
    guard let scalar = UnicodeScalar(u), let digit = kotlinIntOrNull(String(scalar)) else {
      return nil
    }
    ascii += String(digit)
  }
  return Int64(ascii)
}

// Java/Kotlin writes a decimal point for integral floats and uses uppercase scientific
// notation below 1e-3 and from 1e7. Swift's shortest-round-trip digits use different
// presentation thresholds; keep the digits and change only that presentation.
func grimmoryFloatingJSON(_ shortest: String) -> String {
  let negative = shortest.first == "-"
  let unsigned = negative ? String(shortest.dropFirst()) : shortest
  let parts = unsigned.lowercased().split(separator: "e", omittingEmptySubsequences: false)
  guard let mantissa = parts.first else { return shortest }
  let power = parts.count == 2 ? Int(parts.last ?? "") ?? 0 : 0
  let halves = mantissa.split(separator: ".", omittingEmptySubsequences: false)
  let before = halves.first?.count ?? 0
  let allDigits = Array(mantissa.filter { $0 != "." })
  guard let first = allDigits.firstIndex(where: { $0 != "0" }) else {
    return negative ? "-0.0" : "0.0"
  }
  let digits = Array(allDigits[first...].reversed().drop(while: { $0 == "0" }).reversed())
  let exponent = power + before - first - 1
  let sign = negative ? "-" : ""
  if exponent < -3 || exponent >= 7 {
    return sign + String(digits.prefix(1)) + "."
      + (digits.count == 1 ? "0" : String(digits.dropFirst())) + "E" + String(exponent)
  }
  let point = exponent + 1
  if point <= 0 { return sign + "0." + String(repeating: "0", count: -point) + String(digits) }
  if point >= digits.count {
    return sign + String(digits) + String(repeating: "0", count: point - digits.count) + ".0"
  }
  return sign + String(digits.prefix(point)) + "." + String(digits.dropFirst(point))
}
