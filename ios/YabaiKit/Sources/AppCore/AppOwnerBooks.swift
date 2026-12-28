import CoreCommon
import CoreModel
import FeatureDownloads
import Foundation

@MainActor struct AppOwnerBooks {
  let services: AppStateServices
  let state: AppStatePublication
  private var sync: AppOwnerSync { .init(services: services, state: state) }
  private var scope: TaskScope { state.scope }
  private var canSchedule: @Sendable (SourceType) -> Bool { services.policy.canScheduleDownload }

  func importDocument(_ uri: URL) async throws -> ReadableItem? {
    try await importDocument(uri, since: services.reader.readerOpenCount).item
  }

  private func importDocument(_ uri: URL, since openCount: UInt64) async throws
    -> (item: ReadableItem?, opened: Bool)
  {
    try Task.checkCancellation()
    let item = try await services.library.importDocument(uri: uri).importedItem
    try Task.checkCancellation()
    var current = state.uiState
    guard let item, services.reader.readerOpenCount == openCount else {
      try services.catalog.updateLibraryState(currentState: current, updateState: state.update)
      return (item, false)
    }
    current.topLevel = .Library
    try services.catalog.updateLibraryState(
      currentState: current, updateState: state.update, selectedSource: item.sourceType,
      selectedItemId: item.id, activeReader: item.format)
    services.reader.didOpenImport()
    return (item, true)
  }

  func deleteImportedItem(_ item: ReadableItem) async throws -> Bool {
    try Task.checkCancellation()
    let removed = try await services.library.deleteImportedItem(item: item).removed
    try Task.checkCancellation()
    let current = state.uiState
    let clear = removed && current.selectedItemId.map { textEquals($0, item.id) } == true
    try services.catalog.updateLibraryState(
      currentState: current, updateState: state.update, selectedSource: current.selectedSource,
      selectedItemId: clear ? nil : current.selectedItemId, activeReader: clear ? nil : current.activeReader)
    return removed
  }

  @discardableResult func imported(
    _ uri: URL, chooseAgain: (@MainActor @Sendable () -> Void)? = nil,
    unreadable: (@MainActor @Sendable () -> Void)? = nil,
    finished: @escaping @MainActor @Sendable (Bool) -> Void = { _ in }
  ) -> Task<Void, Error> {
    let openCount = services.reader.readerOpenCount
    return scope.launch { @MainActor in
      var opened = false
      state.importCount += 1
      defer {
        state.importCount -= 1
        finished(opened)
      }
      do {
        let result = try await importDocument(uri, since: openCount)
        try Task.checkCancellation()
        opened = result.opened
        if let item = result.item { services.toasts.show(AppToasts.imported(item)) }
        else if let unreadable { unreadable() }
        else { services.toasts.show(AppToasts.unreadableFile(chooseAgain)) }
      } catch {
        try Task.checkCancellation()
        if isCancellation(error) || (error as? CocoaError)?.code == .userCancelled {
          throw CancellationError()
        }
        services.toasts.show(AppToasts.importFailed(error))
      }
    }
  }

  func delete(_ item: ReadableItem) {
    scope.launch { @MainActor in
      do {
        if try await deleteImportedItem(item) {
          try Task.checkCancellation()
          services.toasts.show(AppToasts.removedFromLibrary(item))
        }
      } catch {
        try Task.checkCancellation()
        if isCancellation(error) { throw CancellationError() }
        services.toasts.show(AppToasts.removalFailed())
      }
    }
  }

  func mark(_ items: [ReadableItem], read: Bool) {
    guard !scope.isCancelled, !Task.isCancelled else { return }
    // Keep the first local write synchronous and wait for each journal turn before starting the next.
    let supported = items.drop(while: { !$0.supportsManualReadStatusAction() })
    let atRequest = services.sessions.progressByItemIdFlow.value
    guard let first = supported.first,
      let finishFirst = services.readStatus.beginReadStatus(items: [first], markAsRead: read)
    else { return }
    scope.launch { @MainActor in
      var changed = 0
      var failed = 0
      for (index, item) in supported.enumerated() {
        try Task.checkCancellation()
        // A later book may have been read while another book's journal write was pending.
        if index != 0, services.sessions.getProgress(item: item) != atRequest[item.id] { continue }
        guard let finish = index == 0 ? finishFirst :
          services.readStatus.beginReadStatus(items: [item], markAsRead: read) else { continue }
        changed += 1
        do {
          _ = try await finish()
        } catch {
          try Task.checkCancellation()
          if isCancellation(error) { throw CancellationError() }
          failed += 1
        }
      }
      try Task.checkCancellation()
      sync.refresh()
      let notice = AppToasts.readStatus(markedAsRead: read, count: changed)
      services.toasts.show(failed == 0 ? notice : .init(
        text: notice.text, icon: .error,
        supportingText: "Couldn’t update your journal for \(failed) \(failed == 1 ? "book" : "books")."))
    }
  }

  private func showDownloadResult(_ result: DownloadQueueActionResult) {
    guard !scope.isCancelled, !Task.isCancelled else { return }
    let notice = AppToasts.download(result) { [weak state] in
      state?.clearDownloadNotice()
      state?.isDownloadsSheetVisible = true
    }
    if notice.icon == .download {
      state.showDownloadNotice(notice, entryId: result.entryId, host: services.toasts)
    } else {
      services.toasts.show(notice)
    }
  }

  func download(_ item: ReadableItem) {
    services.downloads.onDownloadRemoteItem(
      stateProvider: state.provider, updateState: state.update, scope: scope,
      item: item, canScheduleSource: canSchedule, onResult: showDownloadResult)
  }

  func download(_ items: [ReadableItem]) {
    services.downloads.onDownloadRemoteItems(
      stateProvider: state.provider, updateState: state.update, scope: scope,
      items: items, canScheduleSource: canSchedule, onResult: showDownloadResult)
  }

  func keepDownloaded(_ items: [ReadableItem], onResult: @escaping KeepDownloadedCallback) {
    let submit = services.downloads.keepDownloadedAction(
      state: state.provider, update: state.update, scope: scope, canSchedule: canSchedule
    ) { outcome in
      if case .failed(let result) = outcome {
        if let result { showDownloadResult(result) }
        else { services.toasts.show(.init(text: "Couldn’t download the book", icon: .error)) }
      }
      onResult(outcome)
    }
    submit(items)
  }

  private func removalFailed() {
    sync.refreshAvailability(state.uiState.items)
    services.toasts.show(AppToasts.downloadRemovalFailed())
  }

  func replaceReaderCopy(_ item: ReadableItem) async -> Bool {
    do {
      return try await services.downloads.replaceReaderCopy(
        stateProvider: state.provider, updateState: state.update, scope: scope,
        item: item, canScheduleSource: canSchedule, catalog: services.catalog,
        onRemovalFailure: removalFailed, onResult: showDownloadResult)
    } catch {
      if !isCancellation(error) && !Task.isCancelled {
        services.toasts.show(.init(text: "Couldn’t download the book", icon: .error))
      }
      return false
    }
  }

  func downloadAgain(_ item: ReadableItem) {
    services.downloads.onDownloadAgain(
      stateProvider: state.provider, updateState: state.update, scope: scope,
      item: item, canScheduleSource: canSchedule, catalog: services.catalog,
      onRemovalFailure: removalFailed, onResult: showDownloadResult)
  }

  func deleteLocalFile(_ item: ReadableItem) {
    services.downloads.onDeleteRemoteLocalFile(
      stateProvider: state.provider, updateState: state.update, scope: scope,
      item: item, catalog: services.catalog, onRemovalFailure: removalFailed,
      onDownloadResult: showDownloadResult, showToast: services.toasts.show)
  }

  func openDownloadedEntry(_ id: String) {
    scope.launch { @MainActor in
      try Task.checkCancellation()
      guard let item = try await services.downloads.resolveOpenItem(entryId: id) else { return }
      try Task.checkCancellation()
      let catalogItem = state.uiState.items.first { textEquals($0.id, item.id) }
      state.isDownloadsSheetVisible = false
      services.reader.onItemSelected(
        item: catalogItem ?? item, updateState: state.update, scope: scope,
        refreshProgress: sync.refresh, onSyncFailures: sync.failures,
        selectedReaderItem: catalogItem == nil ? item : nil)
    }
  }
}
