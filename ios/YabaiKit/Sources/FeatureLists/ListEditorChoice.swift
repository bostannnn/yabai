import SwiftUI
import YabaiUI

/// The host commits the draft with Done. Closing this sheet never writes to the store.
struct ListEditorChoice<Value: Hashable>: View {
  let title: String
  let options: [Value]
  let selected: Value
  let label: (Value) -> String
  var summary: String? = nil
  let onSelected: (Value) -> Void
  @Environment(\.loopColors) private var colors
  @Environment(\.dynamicTypeSize) private var type
  @State private var open = false

  var body: some View {
    let current = label(selected)
    let stacked = type >= .xxxLarge
    AppSettingsRow(
      title, supporting: stacked ? current : nil, onClick: { open = true }, showChevron: false,
      buttonLabel: "\(title), \(current)", supportingColor: colors.action, horizontalInset: .zero,
      trailing: {
        if !stacked { Text(summary ?? current).loopText(LoopType.action).foregroundStyle(colors.action) }
        AppIcon(.KeyboardArrowDown, size: AppLayout.fieldIcon).foregroundStyle(colors.action)
      })
      .modifier(AppSideSheet(isPresented: $open, title: title, height: .content, loop: true) {
        choices
      })
  }
  var choices: some View {
    VStack(spacing: .zero) {
      ForEach(options, id: \.self) { option in
        let checked = option == selected
        AppSettingsRow(
          label(option),
          onClick: {
            open = false
            onSelected(option)
          },
          showChevron: false, horizontalInset: .zero,
          trailing: { AppRoundCheck(checked: checked).accessibilityHidden(true) }
        )
        .accessibilityAddTraits(checked ? .isSelected : [])
      }
    }.padding(.horizontal, AppLayout.inset).padding(.bottom, AppLayout.contentBottom)
  }

}
