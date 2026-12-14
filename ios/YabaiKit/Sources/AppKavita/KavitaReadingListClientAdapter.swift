import CoreModel
import DataKavita
import FeatureLists

extension KavitaSessionRequests {
  func withLists<T: Sendable>(_ block: @Sendable (any KavitaListsApi, String) async throws -> T)
    async throws -> T
  {
    guard let session = store.sessionFlow.value else {
      throw ListsError.illegalState("Kavita is not connected.")
    }
    do {
      return try await run(session) { api, token, _ in try await block(api.lists, token) }
    } catch let error as KavitaError {
      try Task.checkCancellation()
      throw ListsError.illegalState(error.message)
    }
  }
}

public final class KavitaReadingListClientAdapter: ServerShelfClient {
  public let sourceType = SourceType.KAVITA
  public let isOrdered = true
  private let requests: KavitaSessionRequests

  public init(
    kavitaApiFactory: any KavitaApiFactory, kavitaCredentialStore: any KavitaCredentialStore
  ) {
    requests = KavitaSessionRequests(kavitaApiFactory, kavitaCredentialStore)
  }

  public func fetchShelves() async throws -> [RemoteShelfContents]? {
    guard let username = requests.store.sessionFlow.value?.username else { return nil }
    return try await requests.withLists { lists, token in
      try await lists.getReadingLists(accessToken: token).map {
        RemoteShelfContents(shelf: $0.toRemote(username: username), itemIds: nil)
      }
    }
  }

  public func fetchItems(remoteId: String) async throws -> [String] {
    try await requests.withLists { lists, token in
      try await lists.getReadingListEntries(accessToken: token, readingListId: remoteId).map {
        sourceType.remoteItemId($0.chapterId)
      }
    }
  }

  public func createShelf(name: String) async throws -> RemoteShelf {
    try await requests.withLists { lists, token in
      try await lists.createReadingList(accessToken: token, title: name)
        .toRemote(username: nil).copy { $0.isOwned = true }
    }
  }

  public func renameShelf(shelf: RemoteShelf, name: String) async throws -> RemoteShelf {
    try await requests.withLists { lists, token in
      try await lists.renameReadingList(
        accessToken: token, readingListId: shelf.remoteId, title: name)
      return shelf.copy { $0.name = name }
    }
  }

  public func deleteShelf(remoteId: String) async throws {
    try await requests.withLists {
      try await $0.deleteReadingList(accessToken: $1, readingListId: remoteId)
    }
  }

  public func setOnShelf(remoteId: String, itemIds: [String], onShelf: Bool) async throws {
    let ids = itemIds.compactMap(chapterId)
    guard !ids.isEmpty else { return }
    try await requests.withLists { lists, token in
      if onShelf {
        for id in ids {
          try await lists.addChapterToReadingList(
            accessToken: token, readingListId: remoteId, chapterId: id)
        }
      } else {
        let entries = try await lists.getReadingListEntries(
          accessToken: token, readingListId: remoteId)
        for id in ids {
          if let entry = entries.first(where: { textEquals($0.chapterId, id) }) {
            try await lists.removeReadingListEntry(
              accessToken: token, readingListId: remoteId, entryId: entry.id)
          }
        }
      }
    }
  }

  public func move(remoteId: String, itemId: String, fromPosition: Int, toPosition: Int)
    async throws
  {
    guard let id = chapterId(itemId) else { return }
    try await requests.withLists { lists, token in
      let entries = try await lists.getReadingListEntries(
        accessToken: token, readingListId: remoteId)
      guard
        let (from, entry) = entries.enumerated().first(where: {
          textEquals($0.element.chapterId, id)
        })
      else { return }
      try await lists.moveReadingListEntry(
        accessToken: token, readingListId: remoteId, entryId: entry.id, fromPosition: from,
        toPosition: toPosition)
    }
  }

  private func chapterId(_ itemId: String) -> String? {
    let prefix = sourceType.remoteItemId("")
    guard literalPrefix(itemId, prefix) else { return nil }
    return String(decoding: itemId.utf16.dropFirst(prefix.utf16.count), as: UTF16.self)
  }
}

extension KavitaReadingList {
  fileprivate func toRemote(username: String?) -> RemoteShelf {
    RemoteShelf(
      remoteId: id, name: title, isPublic: promoted,
      isOwned: ownerUserName.map { owner in
        username.map { caseInsensitiveCompare(owner, $0) == 0 } ?? false
      }
        ?? !promoted,
      itemCount: itemCount, startYear: startingYear, endYear: endingYear)
  }
}
