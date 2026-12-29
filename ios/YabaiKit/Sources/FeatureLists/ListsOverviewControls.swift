import CoreModel
import SwiftUI
import YabaiUI

struct ListsNewButton: View {
  let onNewList: () -> Void, onNewSmart: () -> Void, onImport: () -> Void
  @Environment(\.loopColors) private var colors
  @State private var open = false
  @State private var next: (() -> Void)?

  var body: some View {
    AppIconButton(.Add, label: "New list", containerColor: colors.action, contentColor: colors.onAction) { open = true }
      .modifier(AppSideSheet(isPresented: $open, title: "New", height: .content, onDismiss: {
        let action = next
        next = nil
        action?()
      }, loop: true) {
        ListsNewChoices(onNewList: { next = onNewList; open = false },
                        onNewSmart: { next = onNewSmart; open = false },
                        onImport: { next = onImport; open = false })
      })
  }
}

struct ListsNewChoices: View {
  let onNewList: () -> Void, onNewSmart: () -> Void, onImport: () -> Void
  var body: some View {
    VStack(spacing: .zero) {
      AppSettingsRow("List", supporting: "Pick the books yourself", icon: .Checklist,
                     onClick: onNewList, showChevron: false)
      AppDivider()
      AppSettingsRow("Smart list", supporting: "Updates when books match your rules", icon: .Tune,
                     onClick: onNewSmart, showChevron: false)
      AppDivider()
      AppSettingsRow("Import a reading order", supporting: "From a .cbl file", icon: .Description,
                     onClick: onImport, showChevron: false)
    }
  }
}

struct ListsPicker: View {
  let state: ListsScreenState
  var body: some View {
    ScrollView {
      LazyVStack(spacing: .zero) {
        ForEach(state.pickable, id: \.id) { list in
          LoopMembershipRow(list.name, supporting: list.rowLine(state.catalog.progressByItemId),
                            checked: state.route.selection?.contains(list.id) == true) {
            state.tap(list)
          }
        }
      }.padding(.bottom, AppLayout.contentBottom)
    }
  }
}
