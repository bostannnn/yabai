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
  public func receive(_ sourceOrder: [SourceType]) { order = sourceOrder }
  public func move(from: Int, to: Int) {
    order = order.movedItem(fromIndex: from, toIndex: to)
    onSourceOrderChanged(order)
  }
}
public struct SourceOrderSettingsGroup: View {
  let sourceOrder: [SourceType]
  let onSourceOrderChanged: ([SourceType]) -> Void
  @Environment(\.appTheme) private var theme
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
          theme.colors[.onSurfaceVariant].color)
      AppSettingsGroup {
        VStack(spacing: ReaderNavigationDefaults.noGap) {
          ForEach(Array(state.order.enumerated()), id: \.element) { index, source in
            VStack(spacing: ReaderNavigationDefaults.noGap) {
              if index > 0 { AppSettingsRowDivider() }
              AppSettingsRow(
                source.displayName(), icon: source.navigationIcon(),
                trailing: {
                  AppReorderHandleIcon(state: reorder, index: index, label: source.displayName(), count: state.order.count)
                })
            }.appReorderableItem(state: reorder, index: index)
          }
        }.appReorderContainer(state: reorder)
      }
    }.onChange(of: sourceOrder) { _, order in state.receive(order) }
  }
}
private enum ReaderNavigationDefaults { static let noGap: CGFloat = 0 }
