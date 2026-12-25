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
  let summaries: [SourceType: String]
  let onSourceOrderChanged: ([SourceType]) -> Void
  @Environment(\.loopColors) private var colors
  @Environment(\.dynamicTypeSize) private var textSize
  @State private var state: SourceOrderSettingsState
  @State private var reorder: AppReorderState
  public init(sourceOrder: [SourceType], summaries: [SourceType: String] = [:], onSourceOrderChanged: @escaping ([SourceType]) -> Void) {
    self.summaries = summaries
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
                source.displayName(), supporting: summaries[source],
                trailing: {
                  if state.order.count > 1 {
                    HStack(spacing: .zero) {
                      let moves = state.moves(for: source)
                      ForEach([-1, 1], id: \.self) { delta in
                        let move = moves.first { $0.id == String(delta) }
                        let direction = delta < 0 ? "up" : "down"
                        AppIconButton(
                          delta < 0 ? .ArrowUpward : .ArrowDownward,
                          label: "Move \(source.displayName()) \(direction)", enabled: move != nil
                        ) { move?.action() }
                      }
                      AppReorderHandleIcon(state: reorder, index: index, label: source.displayName(), count: state.order.count)
                    }
                  }
                },
                leading: {
                  SourcePlace(place: index + 1)
                  // Larger text needs the mark's room for the name, which would break in the middle of a word.
                  if !textSize.isAccessibilitySize { SourceMark(source) }
                })
            }.appReorderableItem(state: reorder, index: index)
          }
        }.appReorderContainer(state: reorder)
      }
    }.onChange(of: sourceOrder) { _, order in state.receive(order) }
  }
}

/// "01": where the source stands. The row's leading slot overhangs its line, so the number steps back onto it.
private struct SourcePlace: View {
  let place: Int
  @Environment(\.loopColors) private var colors
  var body: some View {
    Text(place < 10 ? "0\(place)" : "\(place)").appTextStyle(AppMaterialTypography.labelMedium).monospacedDigit()
      .foregroundStyle(colors.muted).padding(.leading, AppLayout.headingGap)
  }
}
private enum ReaderNavigationDefaults { static let noGap: CGFloat = 0 }
