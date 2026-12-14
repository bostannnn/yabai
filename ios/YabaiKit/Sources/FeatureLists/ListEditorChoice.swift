import SwiftUI
import YabaiUI

/// The host commits the draft with Done. Closing this sheet never writes to the store.
struct ListEditorChoice<Value: Hashable>: View {
  let title: String
  let options: [Value]
  let selected: Value
  let label: (Value) -> String
  var icon: AppIcons = .SwapVert
  let onSelected: (Value) -> Void
  @Environment(\.loopColors) private var colors
  @State private var open = false

  var body: some View {
    AppSettingsRow(
      title, supporting: label(selected), icon: icon, onClick: { open = true },
      supportingColor: colors.action)
      .modifier(AppSideSheet(isPresented: $open, title: title, height: .content, loop: true) {
        VStack(spacing: .zero) {
          ForEach(options, id: \.self) { option in
            LoopChoice(label(option), icon: icon, selected: option == selected) {
              open = false
              onSelected(option)
            }
          }
        }.padding(.horizontal, AppLayout.inset).padding(.bottom, AppLayout.contentBottom)
      })
  }
}
