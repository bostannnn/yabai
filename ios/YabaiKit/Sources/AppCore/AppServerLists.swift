import CoreCommon
import CoreModel
import FeatureLists
import Foundation

/// Server reads and changes are independent of device-only writes. Mirroring never rolls them back.
@MainActor final class AppServerLists {
  let serverLists: ServerListStores
  private let mirror: any ServerWantToRead
  private let scope: TaskScope
  private var writers: [ListsPair<SourceType, UserListKind>: SerialWriter] = [:]
  private let mirrorWriter = SerialWriter()

  init(_ stores: ServerListStores, mirror: any ServerWantToRead, scope: TaskScope) {
    serverLists = stores
    self.mirror = mirror
    self.scope = scope
  }

  func refreshShelves() {
    for server in serverLists.all { quietly { try await server.refresh() } }
  }

  func refreshList(_ list: UserList) {
    guard let server = serverLists.forList(list) else { return }
    quietly { try await server.refreshList(listId: list.id) }
  }

  private func quietly(_ read: @escaping @Sendable () async throws -> Void) {
    scope.launch {
      try Task.checkCancellation()
      _ = try await runSuspendCatching(read)
      try Task.checkCancellation()
    }
  }

  // ServerListStores routes every mutation by this same source and kind.
  func writer(for server: any ServerShelfStore) -> SerialWriter {
    let key = ListsPair(server.sourceType, server.kind)
    if let writer = writers[key] { return writer }
    let writer = SerialWriter()
    writers[key] = writer
    return writer
  }

  func changeServer(
    _ server: any ServerShelfStore, _ failure: @escaping ListCallback,
    _ change: @escaping @Sendable () async throws -> Void
  ) {
    writer(for: server).enqueue(on: scope) {
      do { try await change() }
      catch {
        if isCancellation(error) { throw CancellationError() }
        try await MainActor.run {
          try Task.checkCancellation()
          failure(shelfChangeFailedMessage(sourceName: server.sourceType.displayName(), error: error))
        }
      }
    }
  }

  func mirrorWantToRead(
    _ list: UserList, _ changed: [ReadableItem], catalog: ModelStringMap<ReadableItem>,
    added: Bool, _ failure: @escaping ListCallback
  ) {
    let ids = ModelStringSet(changed.map(\.id))
    let remaining = list.entries.filter { !ids.contains($0.itemId) }.compactMap { catalog[$0.itemId] }
    let series = wantToReadSeriesChange(changed, added: added, remaining: remaining, seriesIdOf: mirror.seriesIdOf)
    guard !series.isEmpty else { return }
    mirrorWriter.enqueue(on: scope) { [mirror] in
      do {
        if added { try await mirror.add(seriesIds: series) }
        else { try await mirror.remove(seriesIds: series) }
      } catch {
        if isCancellation(error) { throw CancellationError() }
        try await MainActor.run {
          try Task.checkCancellation()
          let name = mirror.sourceType.displayName()
          let message: String?
          switch error {
          case ListsError.illegalState(let text), ListsError.illegalArgument(let text): message = text
          default:
            message = (error as? any LocalizedError)?.errorDescription
              ?? (error as NSError).userInfo[NSLocalizedDescriptionKey] as? String
          }
          failure("\(name)'s Want to read didn't change: \(message ?? "\(name) couldn't be reached")")
        }
      }
    }
  }

  func createServerList(
    _ source: SourceType, name: String, items: [ReadableItem],
    onCreated: @escaping ListCallback = { _ in }, onFailure: @escaping ListCallback = { _ in }
  ) {
    guard let server = serverLists.forNewList(source) else { return onFailure("Server unavailable") }
    changeServer(server, onFailure) {
      let id = try await server.createShelf(name: name, items: items)
      try await AppListDrafts.acknowledge(id, onCreated)
    }
  }
}
