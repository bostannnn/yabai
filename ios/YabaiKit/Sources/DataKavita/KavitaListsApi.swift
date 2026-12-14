import CoreModel
import CoreNetwork
// Port of KavitaListsApi.kt.
import Foundation

public struct KavitaReadingList: Hashable, Sendable, ModelCopying {
  public var `id`: String
  public var `title`: String
  public var `itemCount`: Int
  public var `promoted`: Bool
  public var `ownerUserName`: String?
  public var `startingYear`: Int?
  public var `endingYear`: Int?
  public init(
    id: String, title: String, itemCount: Int, promoted: Bool, ownerUserName: String?,
    startingYear: Int? = nil, endingYear: Int? = nil
  ) {
    self.`id` = `id`
    self.`title` = `title`
    self.`itemCount` = `itemCount`
    self.`promoted` = `promoted`
    self.`ownerUserName` = `ownerUserName`
    self.`startingYear` = `startingYear`
    self.`endingYear` = `endingYear`
  }
  public static func == (lhs: Self, rhs: Self) -> Bool {
    textKey(lhs.`id`) == textKey(rhs.`id`)
      && textKey(lhs.`title`) == textKey(rhs.`title`)
      && lhs.`itemCount` == rhs.`itemCount`
      && lhs.`promoted` == rhs.`promoted`
      && lhs.`ownerUserName`.map(textKey) == rhs.`ownerUserName`.map(textKey)
      && lhs.`startingYear` == rhs.`startingYear`
      && lhs.`endingYear` == rhs.`endingYear`
  }
  public func hash(into hasher: inout Hasher) {
    hasher.combine(textKey(self.`id`))
    hasher.combine(textKey(self.`title`))
    hasher.combine(self.`itemCount`)
    hasher.combine(self.`promoted`)
    hasher.combine(self.`ownerUserName`.map(textKey))
    hasher.combine(self.`startingYear`)
    hasher.combine(self.`endingYear`)
  }
}

public struct KavitaReadingListEntry: Hashable, Sendable, ModelCopying {
  public var `id`: String
  public var `order`: Int
  public var `chapterId`: String
  public init(id: String, order: Int, chapterId: String) {
    self.`id` = `id`
    self.`order` = `order`
    self.`chapterId` = `chapterId`
  }
  public static func == (lhs: Self, rhs: Self) -> Bool {
    textKey(lhs.`id`) == textKey(rhs.`id`)
      && lhs.`order` == rhs.`order`
      && textKey(lhs.`chapterId`) == textKey(rhs.`chapterId`)
  }
  public func hash(into hasher: inout Hasher) {
    hasher.combine(textKey(self.`id`))
    hasher.combine(self.`order`)
    hasher.combine(textKey(self.`chapterId`))
  }
}

public struct KavitaReadingListInfoDto: Hashable, Sendable, ModelCopying, Codable, KavitaWireValue {
  public var `id`: Int?
  public var `title`: String?
  public var `summary`: String?
  public var `promoted`: Bool?
  public var `coverImageLocked`: Bool?
  public var `itemCount`: Int?
  public var `startingMonth`: Int?
  public var `startingYear`: Int?
  public var `endingMonth`: Int?
  public var `endingYear`: Int?
  public var `ownerUserName`: String?
  public var `tags`: [KavitaReadingListTagDto]?
  public init(
    id: Int? = nil, title: String? = nil, summary: String? = nil, promoted: Bool? = nil,
    coverImageLocked: Bool? = nil, itemCount: Int? = nil, startingMonth: Int? = nil,
    startingYear: Int? = nil, endingMonth: Int? = nil, endingYear: Int? = nil,
    ownerUserName: String? = nil, tags: [KavitaReadingListTagDto]? = nil
  ) {
    self.`id` = `id`
    self.`title` = `title`
    self.`summary` = `summary`
    self.`promoted` = `promoted`
    self.`coverImageLocked` = `coverImageLocked`
    self.`itemCount` = `itemCount`
    self.`startingMonth` = `startingMonth`
    self.`startingYear` = `startingYear`
    self.`endingMonth` = `endingMonth`
    self.`endingYear` = `endingYear`
    self.`ownerUserName` = `ownerUserName`
    self.`tags` = `tags`
  }
  func kavitaWireJSON() throws -> String {
    try kavitaObject([
      ("id", try `id`.map { try $0.kavitaWireJSON() }),
      ("title", try `title`.map { try $0.kavitaWireJSON() }),
      ("summary", try `summary`.map { try $0.kavitaWireJSON() }),
      ("promoted", try `promoted`.map { try $0.kavitaWireJSON() }),
      ("coverImageLocked", try `coverImageLocked`.map { try $0.kavitaWireJSON() }),
      ("itemCount", try `itemCount`.map { try $0.kavitaWireJSON() }),
      ("startingMonth", try `startingMonth`.map { try $0.kavitaWireJSON() }),
      ("startingYear", try `startingYear`.map { try $0.kavitaWireJSON() }),
      ("endingMonth", try `endingMonth`.map { try $0.kavitaWireJSON() }),
      ("endingYear", try `endingYear`.map { try $0.kavitaWireJSON() }),
      ("ownerUserName", try `ownerUserName`.map { try $0.kavitaWireJSON() }),
      ("tags", try `tags`.map { try $0.kavitaWireJSON() }),
    ])
  }
  public static func == (lhs: Self, rhs: Self) -> Bool {
    lhs.`id` == rhs.`id`
      && lhs.`title`.map(textKey) == rhs.`title`.map(textKey)
      && lhs.`summary`.map(textKey) == rhs.`summary`.map(textKey)
      && lhs.`promoted` == rhs.`promoted`
      && lhs.`coverImageLocked` == rhs.`coverImageLocked`
      && lhs.`itemCount` == rhs.`itemCount`
      && lhs.`startingMonth` == rhs.`startingMonth`
      && lhs.`startingYear` == rhs.`startingYear`
      && lhs.`endingMonth` == rhs.`endingMonth`
      && lhs.`endingYear` == rhs.`endingYear`
      && lhs.`ownerUserName`.map(textKey) == rhs.`ownerUserName`.map(textKey)
      && lhs.`tags` == rhs.`tags`
  }
  public func hash(into hasher: inout Hasher) {
    hasher.combine(self.`id`)
    hasher.combine(self.`title`.map(textKey))
    hasher.combine(self.`summary`.map(textKey))
    hasher.combine(self.`promoted`)
    hasher.combine(self.`coverImageLocked`)
    hasher.combine(self.`itemCount`)
    hasher.combine(self.`startingMonth`)
    hasher.combine(self.`startingYear`)
    hasher.combine(self.`endingMonth`)
    hasher.combine(self.`endingYear`)
    hasher.combine(self.`ownerUserName`.map(textKey))
    hasher.combine(self.`tags`)
  }
}

public struct KavitaReadingListTagDto: Hashable, Sendable, ModelCopying, Codable, KavitaWireValue {
  public var `title`: String?
  public init(title: String? = nil) {
    self.`title` = `title`
  }
  func kavitaWireJSON() throws -> String {
    try kavitaObject([
      ("title", try `title`.map { try $0.kavitaWireJSON() })
    ])
  }
  public static func == (lhs: Self, rhs: Self) -> Bool {
    lhs.`title`.map(textKey) == rhs.`title`.map(textKey)
  }
  public func hash(into hasher: inout Hasher) {
    hasher.combine(self.`title`.map(textKey))
  }
}

public struct KavitaReadingListEntryDto: Hashable, Sendable, ModelCopying, Codable, KavitaWireValue
{
  public var `id`: Int?
  public var `order`: Int?
  public var `chapterId`: Int?
  public init(id: Int? = nil, order: Int? = nil, chapterId: Int? = nil) {
    self.`id` = `id`
    self.`order` = `order`
    self.`chapterId` = `chapterId`
  }
  func kavitaWireJSON() throws -> String {
    try kavitaObject([
      ("id", try `id`.map { try $0.kavitaWireJSON() }),
      ("order", try `order`.map { try $0.kavitaWireJSON() }),
      ("chapterId", try `chapterId`.map { try $0.kavitaWireJSON() }),
    ])
  }
  public static func == (lhs: Self, rhs: Self) -> Bool {
    lhs.`id` == rhs.`id`
      && lhs.`order` == rhs.`order`
      && lhs.`chapterId` == rhs.`chapterId`
  }
  public func hash(into hasher: inout Hasher) {
    hasher.combine(self.`id`)
    hasher.combine(self.`order`)
    hasher.combine(self.`chapterId`)
  }
}

public struct KavitaCreateReadingListDto: Hashable, Sendable, ModelCopying, Codable, KavitaWireValue
{
  public var `title`: String
  public init(title: String) {
    self.`title` = `title`
  }
  func kavitaWireJSON() throws -> String {
    try kavitaObject([
      ("title", try `title`.kavitaWireJSON())
    ])
  }
  public static func == (lhs: Self, rhs: Self) -> Bool {
    textKey(lhs.`title`) == textKey(rhs.`title`)
  }
  public func hash(into hasher: inout Hasher) {
    hasher.combine(textKey(self.`title`))
  }
}

public struct KavitaUpdateReadingListDto: Hashable, Sendable, ModelCopying, Codable, KavitaWireValue
{
  public var `readingListId`: Int
  public var `title`: String
  public var `summary`: String
  public var `promoted`: Bool
  public var `coverImageLocked`: Bool
  public var `startingMonth`: Int
  public var `startingYear`: Int
  public var `endingMonth`: Int
  public var `endingYear`: Int
  public var `tags`: [String]
  public init(
    readingListId: Int, title: String, summary: String, promoted: Bool, coverImageLocked: Bool,
    startingMonth: Int, startingYear: Int, endingMonth: Int, endingYear: Int, tags: [String]
  ) {
    self.`readingListId` = `readingListId`
    self.`title` = `title`
    self.`summary` = `summary`
    self.`promoted` = `promoted`
    self.`coverImageLocked` = `coverImageLocked`
    self.`startingMonth` = `startingMonth`
    self.`startingYear` = `startingYear`
    self.`endingMonth` = `endingMonth`
    self.`endingYear` = `endingYear`
    self.`tags` = `tags`
  }
  func kavitaWireJSON() throws -> String {
    try kavitaObject([
      ("readingListId", try `readingListId`.kavitaWireJSON()),
      ("title", try `title`.kavitaWireJSON()),
      ("summary", try `summary`.kavitaWireJSON()),
      ("promoted", try `promoted`.kavitaWireJSON()),
      ("coverImageLocked", try `coverImageLocked`.kavitaWireJSON()),
      ("startingMonth", try `startingMonth`.kavitaWireJSON()),
      ("startingYear", try `startingYear`.kavitaWireJSON()),
      ("endingMonth", try `endingMonth`.kavitaWireJSON()),
      ("endingYear", try `endingYear`.kavitaWireJSON()),
      ("tags", try `tags`.kavitaWireJSON()),
    ])
  }
  public static func == (lhs: Self, rhs: Self) -> Bool {
    lhs.`readingListId` == rhs.`readingListId`
      && textKey(lhs.`title`) == textKey(rhs.`title`)
      && textKey(lhs.`summary`) == textKey(rhs.`summary`)
      && lhs.`promoted` == rhs.`promoted`
      && lhs.`coverImageLocked` == rhs.`coverImageLocked`
      && lhs.`startingMonth` == rhs.`startingMonth`
      && lhs.`startingYear` == rhs.`startingYear`
      && lhs.`endingMonth` == rhs.`endingMonth`
      && lhs.`endingYear` == rhs.`endingYear`
      && lhs.`tags`.map(textKey) == rhs.`tags`.map(textKey)
  }
  public func hash(into hasher: inout Hasher) {
    hasher.combine(self.`readingListId`)
    hasher.combine(textKey(self.`title`))
    hasher.combine(textKey(self.`summary`))
    hasher.combine(self.`promoted`)
    hasher.combine(self.`coverImageLocked`)
    hasher.combine(self.`startingMonth`)
    hasher.combine(self.`startingYear`)
    hasher.combine(self.`endingMonth`)
    hasher.combine(self.`endingYear`)
    hasher.combine(self.`tags`.map(textKey))
  }
}

public struct KavitaReadingListChapterDto: Hashable, Sendable, ModelCopying, Codable,
  KavitaWireValue
{
  public var `readingListId`: Int
  public var `chapterId`: Int
  public var `seriesId`: Int
  public init(readingListId: Int, chapterId: Int, seriesId: Int) {
    self.`readingListId` = `readingListId`
    self.`chapterId` = `chapterId`
    self.`seriesId` = `seriesId`
  }
  func kavitaWireJSON() throws -> String {
    try kavitaObject([
      ("readingListId", try `readingListId`.kavitaWireJSON()),
      ("chapterId", try `chapterId`.kavitaWireJSON()),
      ("seriesId", try `seriesId`.kavitaWireJSON()),
    ])
  }
  public static func == (lhs: Self, rhs: Self) -> Bool {
    lhs.`readingListId` == rhs.`readingListId`
      && lhs.`chapterId` == rhs.`chapterId`
      && lhs.`seriesId` == rhs.`seriesId`
  }
  public func hash(into hasher: inout Hasher) {
    hasher.combine(self.`readingListId`)
    hasher.combine(self.`chapterId`)
    hasher.combine(self.`seriesId`)
  }
}

public struct KavitaReadingListPositionDto: Hashable, Sendable, ModelCopying, Codable,
  KavitaWireValue
{
  public var `readingListId`: Int
  public var `readingListItemId`: Int
  public var `fromPosition`: Int
  public var `toPosition`: Int
  public init(readingListId: Int, readingListItemId: Int, fromPosition: Int, toPosition: Int) {
    self.`readingListId` = `readingListId`
    self.`readingListItemId` = `readingListItemId`
    self.`fromPosition` = `fromPosition`
    self.`toPosition` = `toPosition`
  }
  func kavitaWireJSON() throws -> String {
    try kavitaObject([
      ("readingListId", try `readingListId`.kavitaWireJSON()),
      ("readingListItemId", try `readingListItemId`.kavitaWireJSON()),
      ("fromPosition", try `fromPosition`.kavitaWireJSON()),
      ("toPosition", try `toPosition`.kavitaWireJSON()),
    ])
  }
  public static func == (lhs: Self, rhs: Self) -> Bool {
    lhs.`readingListId` == rhs.`readingListId`
      && lhs.`readingListItemId` == rhs.`readingListItemId`
      && lhs.`fromPosition` == rhs.`fromPosition`
      && lhs.`toPosition` == rhs.`toPosition`
  }
  public func hash(into hasher: inout Hasher) {
    hasher.combine(self.`readingListId`)
    hasher.combine(self.`readingListItemId`)
    hasher.combine(self.`fromPosition`)
    hasher.combine(self.`toPosition`)
  }
}

public struct KavitaWantToReadRequestDto: Hashable, Sendable, ModelCopying, Codable, KavitaWireValue
{
  public var `seriesIds`: [Int]
  public init(seriesIds: [Int]) {
    self.`seriesIds` = `seriesIds`
  }
  func kavitaWireJSON() throws -> String {
    try kavitaObject([
      ("seriesIds", try `seriesIds`.kavitaWireJSON())
    ])
  }
  public static func == (lhs: Self, rhs: Self) -> Bool {
    lhs.`seriesIds` == rhs.`seriesIds`
  }
  public func hash(into hasher: inout Hasher) {
    hasher.combine(self.`seriesIds`)
  }
}

public protocol KavitaListsApi: KavitaCollectionsApi {
  func getReadingLists(accessToken: String) async throws -> [KavitaReadingList]
  func getReadingListEntries(accessToken: String, readingListId: String) async throws
    -> [KavitaReadingListEntry]
  func createReadingList(accessToken: String, title: String) async throws -> KavitaReadingList
  func renameReadingList(accessToken: String, readingListId: String, title: String) async throws
  func deleteReadingList(accessToken: String, readingListId: String) async throws
  func addChapterToReadingList(accessToken: String, readingListId: String, chapterId: String)
    async throws
  func removeReadingListEntry(accessToken: String, readingListId: String, entryId: String)
    async throws
  func moveReadingListEntry(
    accessToken: String, readingListId: String, entryId: String, fromPosition: Int, toPosition: Int)
    async throws
  func addToWantToRead(accessToken: String, seriesIds: [String]) async throws
  func removeFromWantToRead(accessToken: String, seriesIds: [String]) async throws
}
public struct KtorKavitaListsApi: KavitaListsApi {
  private let transport: KavitaTransport
  private let collections: KtorKavitaCollectionsApi
  public init(httpClient: URLSession, baseUrl: String) {
    transport = KavitaTransport(session: httpClient, baseUrl: kavitaBaseURL(baseUrl))
    collections = KtorKavitaCollectionsApi(httpClient: httpClient, baseUrl: baseUrl)
  }
  public func getCollections(accessToken: String) async throws -> [KavitaCollection] {
    try await collections.getCollections(accessToken: accessToken)
  }
  public func getCollectionSeries(accessToken: String, collectionId: String) async throws
    -> [KavitaCollectionSeries]
  {
    try await collections.getCollectionSeries(accessToken: accessToken, collectionId: collectionId)
  }
  public func renameCollection(accessToken: String, collection: KavitaCollection, title: String)
    async throws
  {
    try await collections.renameCollection(
      accessToken: accessToken, collection: collection, title: title)
  }
  public func removeSeriesFromCollection(
    accessToken: String, collection: KavitaCollection, seriesIds: [String]
  ) async throws {
    try await collections.removeSeriesFromCollection(
      accessToken: accessToken, collection: collection, seriesIds: seriesIds)
  }
  public func deleteCollection(accessToken: String, collectionId: String) async throws {
    try await collections.deleteCollection(accessToken: accessToken, collectionId: collectionId)
  }
  public func getReadingLists(accessToken: String) async throws -> [KavitaReadingList] {
    let dtos: [KavitaReadingListInfoDto] = try await transport.json(
      "/api/ReadingList/lists", method: "POST", token: accessToken,
      query: [
        ("PageNumber", "0"), ("PageSize", "10000"), ("includePromoted", "true"),
        ("sortByLastModified", "false"),
      ])
    return dtos.compactMap { $0.toReadingList() }
  }
  public func getReadingListEntries(accessToken: String, readingListId: String) async throws
    -> [KavitaReadingListEntry]
  {
    let dtos: [KavitaReadingListEntryDto] = try await transport.json(
      "/api/ReadingList/items", token: accessToken, query: [("readingListId", readingListId)])
    return dtos.compactMap { dto -> KavitaReadingListEntry? in
      guard let id = dto.id, let chapter = dto.chapterId else { return nil }
      return KavitaReadingListEntry(
        id: String(id), order: dto.order ?? 0, chapterId: String(chapter))
    }.sorted { $0.order < $1.order }
  }
  public func createReadingList(accessToken: String, title: String) async throws
    -> KavitaReadingList
  {
    let dto: KavitaReadingListInfoDto = try await transport.json(
      "/api/ReadingList/create", method: "POST", token: accessToken,
      body: KavitaCreateReadingListDto(title: title))
    guard let list = dto.toReadingList() else {
      throw KavitaError("Kavita did not return the new reading list.")
    }
    return list
  }
  public func renameReadingList(accessToken: String, readingListId: String, title: String)
    async throws
  {
    let dto: KavitaReadingListInfoDto = try await transport.json(
      "/api/ReadingList", token: accessToken, query: [("readingListId", readingListId)])
    try await transport.send(
      "/api/ReadingList/update", method: "POST", token: accessToken,
      body: KavitaUpdateReadingListDto(
        readingListId: kavitaRequiredInt(readingListId), title: title, summary: dto.summary ?? "",
        promoted: dto.promoted == true, coverImageLocked: dto.coverImageLocked == true,
        startingMonth: dto.startingMonth ?? 0,
        startingYear: dto.startingYear ?? 0, endingMonth: dto.endingMonth ?? 0,
        endingYear: dto.endingYear ?? 0, tags: (dto.tags ?? []).compactMap(\.title)))
  }
  public func deleteReadingList(accessToken: String, readingListId: String) async throws {
    try await transport.send(
      "/api/ReadingList", method: "DELETE", token: accessToken,
      query: [("readingListId", readingListId)])
  }
  public func addChapterToReadingList(accessToken: String, readingListId: String, chapterId: String)
    async throws
  {
    try await transport.send(
      "/api/ReadingList/update-by-chapter", method: "POST", token: accessToken,
      body: KavitaReadingListChapterDto(
        readingListId: kavitaRequiredInt(readingListId), chapterId: kavitaRequiredInt(chapterId),
        seriesId: 0))
  }
  public func removeReadingListEntry(accessToken: String, readingListId: String, entryId: String)
    async throws
  {
    try await transport.send(
      "/api/ReadingList/delete-item", method: "POST", token: accessToken,
      body: KavitaReadingListPositionDto(
        readingListId: kavitaRequiredInt(readingListId),
        readingListItemId: kavitaRequiredInt(entryId), fromPosition: 0, toPosition: 0))
  }
  public func moveReadingListEntry(
    accessToken: String, readingListId: String, entryId: String, fromPosition: Int, toPosition: Int
  ) async throws {
    try await transport.send(
      "/api/ReadingList/update-position", method: "POST", token: accessToken,
      body: KavitaReadingListPositionDto(
        readingListId: kavitaRequiredInt(readingListId),
        readingListItemId: kavitaRequiredInt(entryId), fromPosition: fromPosition,
        toPosition: toPosition))
  }
  public func addToWantToRead(accessToken: String, seriesIds: [String]) async throws {
    try await postWantToRead("add-series", accessToken, seriesIds)
  }
  public func removeFromWantToRead(accessToken: String, seriesIds: [String]) async throws {
    try await postWantToRead("remove-series", accessToken, seriesIds)
  }
  private func postWantToRead(_ path: String, _ token: String, _ seriesIds: [String]) async throws {
    let ids = distinctBy(seriesIds.compactMap(kotlinIntOrNull)) { $0 }
    if ids.isEmpty { return }
    try await transport.send(
      "/api/want-to-read/" + path, method: "POST", token: token,
      body: KavitaWantToReadRequestDto(seriesIds: ids))
  }
}
extension KavitaReadingListInfoDto {
  public func toReadingList() -> KavitaReadingList? {
    guard let id else { return nil }
    return KavitaReadingList(
      id: String(id), title: nonblank(title) ?? "Reading list \(id)",
      itemCount: max(itemCount ?? 0, 0),
      promoted: promoted == true, ownerUserName: nonblank(ownerUserName),
      startingYear: startingYear.flatMap { $0 > 0 ? $0 : nil },
      endingYear: endingYear.flatMap { $0 > 0 ? $0 : nil })
  }
}
