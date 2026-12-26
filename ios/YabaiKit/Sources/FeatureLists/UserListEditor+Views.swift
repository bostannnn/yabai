import SwiftUI
import YabaiUI

public struct UserListEditor: View {
  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  @Environment(\.loopColors) private var colors
  @State private var options: [UInt16]?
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
        LoopNameField(
          "Name", value: Binding(get: { state.draft.name }, set: state.rename), readingTitle: true)
        if state.serverName == nil {
          LoopDescriptionField(
            "Description", value: Binding(get: { state.draft.description }, set: state.describe))
        }
        VStack(alignment: .leading, spacing: AppLayout.headingGap) {
          if state.orders.count > 1 {
            ListEditorChoice(
              title: "Order", options: state.orders, selected: state.draft.order,
              label: { $0.label }, onSelected: state.setOrder)
          }
          Text(state.orderLine).loopText(DesignTokens.Typography.bodyMedium)
        }
        if state.canDelete {
          AppTextButton("Delete \(state.noun)", destructive: true, action: state.requestDelete)
        }
        if state.showsBooks {
          VStack(alignment: .leading, spacing: AppLayout.headingGap) {
            AppSectionHeading(state.canReorder ? "Reading order" : "Books", count: String(state.rows.count))
            if state.canReorder && state.rows.count > 1 {
              Text("Drag a handle to move a book, or tap a title for options.")
                .loopText(DesignTokens.Typography.bodyMedium).foregroundStyle(colors.muted)
            }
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
                    row.title, onClick: { options = row.id },
                    cover: {
                      if let item = row.item { cover(item) }
                    }, supporting: { if !row.line.isEmpty { AppBookRowLine(row.line) } },
                    trailing: {
                      if state.canReorder && state.rows.count > 1 {
                        AppReorderHandleIcon(
                          state: state.reorder, index: row.index, label: row.title)
                      }
                    },
                    leading: {
                      if state.canReorder {
                        Text(String(format: "%02d", row.index + 1)).loopText(LoopType.action)
                          .foregroundStyle(colors.action).padding(.leading, AppLayout.headingGap)
                      }
                    }
                  ).padding(.trailing, AppLayout.menuInset)
                }.appReorderableItem(state: state.reorder, index: row.index)
              }
            }.appReorderContainer(state: state.reorder).animation(reduceMotion ? nil : AppMotion.spatial, value: state.draft.itemIds)
          }
        }
      }.padding(.horizontal, appGutter()).padding(.top, contentTopInset + AppLayout.contentTop)
        .padding(.bottom, AppLayout.contentBottom)
    }.modifier(AppSideSheet(
      isPresented: Binding(get: { activeRow != nil }, set: { if !$0 { options = nil } }),
      title: state.canReorder ? "Reading order" : "Books",
      height: .content, loop: true
    ) {
      if let row = activeRow { moveChoices(row) }
    }).appDialog(isPresented: $state.confirmDelete) {
      deletion
    }
  }

  func moveChoices(_ row: UserListEditorState.Row) -> some View {
    VStack(spacing: .zero) {
      HStack(spacing: AppLayout.gridGap) {
        if let item = row.item {
          cover(item).frame(width: AppLayout.iconTouchSize, height: AppLayout.iconTouchSize * 1.5)
            .accessibilityHidden(true)
        }
        VStack(alignment: .leading, spacing: AppLayout.smallGap) {
          Text(row.title).loopText(AppBookType.title(row.title, style: LoopType.openingTitle))
          Text("Book \(row.index + 1) of \(state.rows.count)")
            .loopText(LoopType.caption).foregroundStyle(colors.muted)
        }.frame(maxWidth: .infinity, alignment: .leading)
      }.padding(AppLayout.inset)
      AppDivider()
      ForEach(state.menu(index: row.index)) { item in
        AppSettingsRow(item.title, icon: item.icon, onClick: {
          options = nil
          item.action()
        }, showChevron: false)
      }
      AppSettingsRow("Remove from list", icon: .Remove, onClick: {
        options = nil
        state.remove(row.itemId)
      }, showChevron: false)
    }.padding(.bottom, AppLayout.contentBottom)
  }

  var deletion: some View {
    AppDialogCard("Delete “\(state.draft.name)”?", subtitle: state.deleteLine) {
    } actions: {
      ListDeleteActions(cancel: { state.confirmDelete = false }) { state.delete(onDelete) }
    }
  }

  private var activeRow: UserListEditorState.Row? {
    guard let options else { return nil }
    return state.rows.first { $0.id == options }
  }
}
public struct UserListSaveAction: View {
  @Environment(\.loopColors) private var colors
  let state: UserListEditorState
  let onSave: () -> Void
  public init(state: UserListEditorState, onSave: @escaping () -> Void) {
    self.state = state
    self.onSave = onSave
  }
  public var body: some View {
    LoopDoneButton(action: onSave)
      .disabled(!state.canSave)
      .environment(\.appButtonFullWidth, true)
      .padding(.horizontal, appGutter())
      .padding(.vertical, AppLayout.headingGap)
      .background(colors.background)
  }
}
