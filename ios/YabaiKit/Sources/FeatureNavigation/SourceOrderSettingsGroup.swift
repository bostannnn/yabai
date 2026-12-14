import CoreModel
import SwiftUI
import YabaiUI

@MainActor @Observable public final class SourceOrderSettingsState {
  public private(set) var order: [SourceType]
  @ObservationIgnored public var onSourceOrderChanged: ([SourceType]) -> Void
  public init(sourceOrder: [SourceType], onSourceOrderChanged: @escaping ([SourceType]) -> Void) {
    order = sourceOrder
    self.onSourceOrderChanged = onSourceOrderChanged
  }

  // Resolve the source again when the menu action runs, since a drag can change its index.
  func moves(for source: SourceType) -> [AppContextAction] {
    guard let index = order.firstIndex(of: source) else { return [] }
    return [-1, 1].compactMap { delta in
      guard order.indices.contains(index + delta) else { return nil }
      return AppContextAction(id: String(delta), title: delta < 0 ? "Move up" : "Move down") {
        guard let current = self.order.firstIndex(of: source) else { return }
        self.move(from: current, to: current + delta)
      }
    }
  }

  public func receive(_ sourceOrder: [SourceType]) { order = sourceOrder }
  public func move(from: Int, to: Int) {
    guard from != to, order.indices.contains(from), order.indices.contains(to) else { return }
    order = order.movedItem(fromIndex: from, toIndex: to)
    onSourceOrderChanged(order)
  }
}
public struct SourceOrderSettingsGroup: View {
  let sourceOrder: [SourceType]
  let onSourceOrderChanged: ([SourceType]) -> Void
  @Environment(\.loopColors) private var colors
  @State private var state: SourceOrderSettingsState
  @State private var reorder: AppReorderState
  public init(sourceOrder: [SourceType], onSourceOrderChanged: @escaping ([SourceType]) -> Void) {
    self.sourceOrder = sourceOrder
    self.onSourceOrderChanged = onSourceOrderChanged
    let state = SourceOrderSettingsState(
      sourceOrder: sourceOrder, onSourceOrderChanged: onSourceOrderChanged)
    _state = State(initialValue: state)
    _reorder = State(initialValue: AppReorderState { state.move(from: $0, to: $1) })
  }
  public var body: some View {
    // A replacement host can keep the same order, even during a drag.
    state.onSourceOrderChanged = onSourceOrderChanged
    return VStack(alignment: .leading, spacing: AppLayout.gridGap) {
      Text("The source menu lists your sources in this order.")
        .appTextStyle(DesignTokens.Typography.bodyMedium).foregroundStyle(
          colors.muted)
      AppSettingsGroup {
        VStack(spacing: ReaderNavigationDefaults.noGap) {
          ForEach(Array(state.order.enumerated()), id: \.element) { index, source in
            VStack(spacing: ReaderNavigationDefaults.noGap) {
              if index > 0 { AppSettingsRowDivider() }
              AppSettingsRow(
                source.displayName(), icon: source.navigationIcon(), iconTint: colors.action,
                trailing: {
                  if state.order.count > 1 {
                    HStack(spacing: .zero) {
                      AppNativeMenu(
                        "Move \(source.displayName())",
                        sections: [.init(id: "order", title: "", actions: state.moves(for: source))])
                      AppReorderHandleIcon(state: reorder, index: index, label: source.displayName(), count: state.order.count)
                    }
                  }
                })
            }.appReorderableItem(state: reorder, index: index)
          }
        }.appReorderContainer(state: reorder)
      }
    }.onChange(of: sourceOrder) { _, order in state.receive(order) }
  }
}
private enum ReaderNavigationDefaults { static let noGap: CGFloat = 0 }
