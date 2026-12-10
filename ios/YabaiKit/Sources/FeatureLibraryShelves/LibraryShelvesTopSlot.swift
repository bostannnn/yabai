import CoreModel
import FeatureLibrary
import Observation
import SwiftUI

public enum LibraryShelvesSlotPresentation: Equatable, Sendable {
  case absent, placeholder, content
}
@MainActor @Observable public final class LibraryShelvesTopSlotState {
  public private(set) var shouldReserveSlot: Bool
  public let zone: LibraryShelvesZoneState
  public init(shouldReserveSlot: Bool, zone: LibraryShelvesZoneState) {
    self.shouldReserveSlot = shouldReserveSlot
    self.zone = zone
  }
  public func update(shouldReserveSlot: Bool) { self.shouldReserveSlot = shouldReserveSlot }
  public var presentation: LibraryShelvesSlotPresentation {
    guard shouldReserveSlot else { return .absent }
    return zone.shelves.isLoading ? .placeholder : zone.shelves.hasContent ? .content : .absent
  }
}
public struct LibraryShelvesTopSlot: View {
  let state: LibraryShelvesTopSlotState
  let metrics: LibraryGridMetrics
  let timeLeft: (ReadableItem, ItemProgressSummary) -> Int64?
  let provider: LibraryCoverURLProvider
  let key: LibraryCoverURLProvider?
  let visible: LibraryCoverVisibleAction
  public init(
    state: LibraryShelvesTopSlotState, gridMetrics: LibraryGridMetrics = .init(),
    coverImageUrlProvider: @escaping LibraryCoverURLProvider,
    coverPrefetchKeyProvider: LibraryCoverURLProvider? = nil,
    onCoverVisible: @escaping LibraryCoverVisibleAction,
    readingTimeLeftMillis: @escaping (ReadableItem, ItemProgressSummary) -> Int64? = { _, _ in nil }
  ) {
    timeLeft = readingTimeLeftMillis
    self.state = state
    metrics = gridMetrics
    provider = coverImageUrlProvider
    key = coverPrefetchKeyProvider
    visible = onCoverVisible
  }
  public var body: some View {
    switch state.presentation {
    case .absent: EmptyView()
    case .placeholder: LibraryShelvesSlotPlaceholder()
    case .content:
      LibraryShelvesZone(
        state: state.zone, gridMetrics: metrics, coverImageUrlProvider: provider,
        coverPrefetchKeyProvider: key, onCoverVisible: visible, readingTimeLeftMillis: timeLeft)
    }
  }
}
