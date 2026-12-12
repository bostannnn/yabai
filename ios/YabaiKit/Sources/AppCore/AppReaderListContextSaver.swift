import CoreModel

/// Only the strings survive scene restoration. A new scene gets one restore attempt.
@MainActor public final class AppReaderListContextSaver {
  private var saved: AppReaderListContext?
  private var restoreChecked = false
  private var last: Key?
  private struct Key: Equatable {
    let context: AppReaderListContext?
    let item: [UInt16]?
    let reading: Bool
  }

  public init(restoring strings: [String] = []) {
    if let id = strings.first, let title = strings.dropFirst().first {
      saved = AppReaderListContext(listId: id, title: title, itemIds: Array(strings.dropFirst(2)))
    }
  }

  public func save() -> [String] { saved.map { [$0.listId, $0.title] + $0.itemIds } ?? [] }

  public func update(_ ui: AppUiState, restoreReaderListContext: (AppReaderListContext) -> Void) {
    let key = Key(context: ui.readerListContext, item: ui.selectedItemId.map(textKey), reading: ui.activeReader != nil)
    guard key != last else { return }
    last = key
    if let current = key.context {
      saved = current
      restoreChecked = true
    } else if key.reading {
      if restoreChecked { saved = nil }
      else {
        restoreChecked = true
        if let saved { restoreReaderListContext(saved) }
      }
    }
  }
}

extension AppUiState {
  /// Apply against the latest state at the restore callback, like AppViewModel.restoreReaderListContext.
  public mutating func restoreReaderListContext(_ context: AppReaderListContext) {
    guard readerListContext == nil, let id = selectedItemId,
          context.itemIds.contains(where: { textEquals($0, id) }) else { return }
    readerListContext = context
  }
}
