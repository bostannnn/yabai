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
    var count = 0
    for item in items {
      try Task.checkCancellation()
      if try await apply(item: item, markAsRead: markAsRead).applied { count += 1 }
    }
    if count > 0 { onProgressChanged(count) }
  }
}
