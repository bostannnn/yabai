import SwiftUI
import YabaiUI

public struct UserListEditor: View {
  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  @Environment(\.appTheme) private var theme
  @Bindable private var state: UserListEditorState
  private let cover: ListCover, onDelete: () -> Void
  private let contentTopInset: CGFloat
  public init(
    state: UserListEditorState, contentTopInset: CGFloat,
    cover: @escaping ListCover = libraryListCover, onDelete: @escaping () -> Void
  ) {
    self.state = state
    self.contentTopInset = contentTopInset
    self.cover = cover
    self.onDelete = onDelete
  }
  public var body: some View {
    ScrollView {
      VStack(alignment: .leading, spacing: AppLayout.sectionGap) {
        AppTextField(
          "Name", value: Binding(get: { state.draft.name }, set: state.rename), singleLine: true)
        if state.serverName == nil {
          AppTextField(
            "Description", value: Binding(get: { state.draft.description }, set: state.describe))
        }
        VStack(alignment: .leading, spacing: AppLayout.headingGap) {
          AppGroupLabel("Order")
          if state.orders.count > 1 {
            AppSegmentedRow {
              ForEach(state.orders, id: \.self) { order in
                AppSegment(order.label, selected: state.draft.order == order) {
                  state.setOrder(order)
                }
              }
            }
          }
          Text(state.orderLine).appTextStyle(DesignTokens.Typography.bodyMedium)
        }
        if state.showsBooks {
          VStack(alignment: .leading, spacing: AppLayout.headingGap) {
            AppSectionHeading("Books", count: String(state.draft.itemIds.count))
            AppPanel {
              if state.rows.isEmpty {
                AppSettingsRow(
                  "No books yet",
                  supporting:
                    "Long-press covers in the library and choose Add to list, or use Add to list on a book's page."
                )
              }
              ForEach(state.rows) { row in
                VStack(spacing: .zero) {
                  if row.index > 0 { AppSettingsRowDivider() }
                  AppBookRow(
                    row.title,
                    cover: {
                      if let item = row.item { cover(item) }
                    }, supporting: { if !row.line.isEmpty { AppBookRowLine(row.line) } },
                    trailing: {
                      if state.canReorder {
                        AppNativeMenu(
                          "Move \(row.title)",
                          sections: [
                            .init(id: "move", title: "", actions: state.menu(index: row.index))
                          ])
                        AppReorderHandleIcon(
                          state: state.reorder, index: row.index, label: row.title)
                      }
                    },
                    leading: {
                      AppIconButton(
                        .Remove, label: "Remove \(row.title)",
                        contentColor: theme.colors.error.color
                      ) { state.remove(row.itemId) }
                      if state.canReorder { AppBookRowNumber(row.index + 1) }
                    }
                  ).padding(.trailing, AppLayout.menuInset)
                }.appReorderableItem(state: state.reorder, index: row.index)
              }
            }.appReorderContainer(state: state.reorder).animation(reduceMotion ? nil : AppMotion.spatial, value: state.draft.itemIds)
          }
        }
        if state.canDelete {
          AppTextButton("Delete \(state.noun)", destructive: true, action: state.requestDelete)
        }
      }.padding(.horizontal, appGutter()).padding(.top, contentTopInset + AppLayout.contentTop)
        .padding(.bottom, AppLayout.contentBottom)
    }.appDialog(isPresented: $state.confirmDelete) {
      AppDialogCard("Delete “\(state.draft.name)”?", subtitle: state.deleteLine) {
      } actions: {
        AppDialogDismissButton("Cancel") { state.confirmDelete = false }
        AppDialogConfirmButton("Delete", destructive: true) { state.delete(onDelete) }
      }
    }
  }
}
/// The host places these in the system bar on the existing pushed list page.
public struct UserListEditorToolbarItems: View {
  let state: UserListEditorState
  let onCancel: () -> Void, onDone: (UserListDraft) -> Void
  public init(
    state: UserListEditorState, onCancel: @escaping () -> Void,
    onDone: @escaping (UserListDraft) -> Void
  ) {
    self.state = state
    self.onCancel = onCancel
    self.onDone = onDone
  }
  public var body: some View {
    AppTextButton("Cancel", action: onCancel)
    AppButton("Done", enabled: state.canSave) { onDone(state.draft) }
  }
}
