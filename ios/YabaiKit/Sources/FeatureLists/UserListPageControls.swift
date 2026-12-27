import CoreModel
import SwiftUI
import YabaiUI

public struct UserListPageToolbarItems: View {
  let actions: [AppContextAction]
  public init(actions: [AppContextAction]) { self.actions = actions }
  public var body: some View {
    let keep = actions.first { $0.id == "keep" }
    AppNativeMenu("More for this list", sections: [.init(id: "list", title: "", actions: actions)])
      #if os(macOS)
      .menuStyle(.button).buttonStyle(.plain).menuIndicator(.hidden)
      #endif
      .accessibilityValue(keep.map { $0.title + ", " + ($0.supporting ?? "") } ?? "")
  }
}
public struct UserListBookSelectionActions: View {
  let state: UserListPageState
  let onMoveToTop: (ModelStringSet) -> Void, onRemove: (ModelStringSet) -> Void
  let canSelectAll: Bool
  public init(
    state: UserListPageState, canSelectAll: Bool = true, onMoveToTop: @escaping (ModelStringSet) -> Void,
    onRemove: @escaping (ModelStringSet) -> Void
  ) {
    self.state = state
    self.canSelectAll = canSelectAll
    self.onMoveToTop = onMoveToTop
    self.onRemove = onRemove
  }
  public var body: some View {
    AppPanel {
      ViewThatFits(in: .horizontal) {
        HStack(spacing: AppLayout.smallGap) {
          summary.fixedSize()
          Spacer(minLength: .zero)
          commands.fixedSize()
        }
        VStack(spacing: AppLayout.smallGap) {
          summary
          commands
        }.frame(maxWidth: .infinity)
      }.padding(AppLayout.smallGap)
    }
  }
  private var summary: some View {
    HStack(spacing: AppLayout.smallGap) {
      AppIconButton(.Close, label: "Stop selecting") { state.select(nil) }
      Text("\(state.selection?.count ?? 0) selected").loopText(LoopType.action)
    }
  }
  private var commands: some View {
    HStack(spacing: AppLayout.smallGap) {
      if canSelectAll {
        AppIconButton(.SelectAll, label: "Select all", action: state.selectAll)
      }
      if state.list.kind != .ServerShelf && state.list.kind != .ServerCollection {
        AppIconButton(.VerticalAlignTop, label: "Move to the top", enabled: !(state.selection?.isEmpty ?? true)) {
          onMoveToTop(state.selection ?? [])
          state.select(nil)
        }
      }
      AppTextButton("Remove", enabled: !(state.selection?.isEmpty ?? true), destructive: true) {
        onRemove(state.selection ?? [])
        state.select(nil)
      }
    }
  }
}

struct UserListOrderChoices: View {
  let list: UserList
  let onSetOrder: (UserListOrder) -> Void
  let onSetHideFinished: (Bool) -> Void
  var body: some View {
    VStack(spacing: .zero) {
      ForEach(list.orders, id: \.self) { order in
        let checked = order == list.order
        AppSettingsRow(
          order.label, supporting: order == .Custom ? "Read next follows this order." : nil,
          onClick: { if !checked { onSetOrder(order) } }, showChevron: false,
          trailing: { AppRoundCheck(checked: checked).accessibilityHidden(true) }
        )
        .accessibilityAddTraits(checked ? .isSelected : [])
      }
      AppSettingsRow(
        "Hide finished", onClick: { onSetHideFinished(!list.hideFinished) }, showChevron: false,
        trailing: {
          AppSwitch(checked: list.hideFinished, label: "Hide finished", onCheckedChange: onSetHideFinished)
        })
    }
  }
}
