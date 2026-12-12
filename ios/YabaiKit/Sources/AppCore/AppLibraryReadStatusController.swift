import CoreModel
import DataRepository

public struct AppLibraryReadStatusController: Sendable {
  private let apply: ApplyReadStatusChangeUseCase
  public init(applyReadStatusChangeUseCase: ApplyReadStatusChangeUseCase) {
    apply = applyReadStatusChangeUseCase
  }
  @MainActor public func setReadStatus(
    items: [ReadableItem], markAsRead: Bool, onProgressChanged: (Int) -> Void
  ) async throws {
    try Task.checkCancellation()
    guard let finish = beginReadStatus(items: items, markAsRead: markAsRead) else { return }
    onProgressChanged(try await finish())
  }

  // Main.immediate runs through the first supported item's local write. The next
  // item must wait for that item's journal, even when the caller supplied a batch.
  @MainActor func beginReadStatus(
    items: [ReadableItem], markAsRead: Bool
  ) -> (@MainActor @Sendable () async throws -> Int)? {
    for (index, item) in items.enumerated() {
      guard let updateJournal = apply.begin(item: item, markAsRead: markAsRead) else { continue }
      return { [apply] in
        try Task.checkCancellation()
        try await updateJournal()
        var count = 1
        for next in items.dropFirst(index + 1) {
          try Task.checkCancellation()
          if try await apply(item: next, markAsRead: markAsRead).applied { count += 1 }
        }
        try Task.checkCancellation()
        return count
      }
    }
    return nil
  }
}
