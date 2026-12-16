import CoreModel
import FeatureLibrary
import SwiftUI
import YabaiUI

extension UserListPageDefaults {
  public static let cellSizeDp = 140
  public static let mosaicWidth: CGFloat = 96
  public static let mosaicWidthCompact: CGFloat = 96
  public static let titleGap: CGFloat = 6
  public static let badgeInset: CGFloat = 8
  public static let badgePaddingH: CGFloat = 7
  public static let badgePaddingV: CGFloat = 2
  public static let checkSize: CGFloat = 24
  public static let checkIconSize: CGFloat = 16
}
public struct UserListPage: View {
  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  @Environment(\.loopColors) private var colors
  @Bindable private var state: UserListPageState
  @Environment(\.appTheme) private var theme
  private let cover: ListCover, onSetOrder: (UserListOrder) -> Void,
    onSetHideFinished: (Bool) -> Void
  private let contentTopInset: CGFloat
  private let keepDownloadedLine: String?
  private let onSetKeepDownloaded: (Bool) -> Void, onScrolledChanged: (Bool) -> Void
  private let context: LibraryItemActionContext?
  private let onDeleteImported: ((ReadableItem) -> Void)?
  private let onRename: (String, String) -> Void, onDelete: () -> Void
  private let selectionActions: UserListBookSelectionActions?
  @State private var orderOpen = false
  public init(
    state: UserListPageState, contentTopInset: CGFloat,
    cover: @escaping ListCover = libraryListCover,
    onSetOrder: @escaping (UserListOrder) -> Void, onSetHideFinished: @escaping (Bool) -> Void,
    keepDownloadedLine: String? = nil, onSetKeepDownloaded: @escaping (Bool) -> Void = { _ in },
    onScrolledChanged: @escaping (Bool) -> Void = { _ in },
    itemActionContext: LibraryItemActionContext? = nil,
    onDeleteImported: ((ReadableItem) -> Void)? = nil,
    onRename: @escaping (String, String) -> Void, onDelete: @escaping () -> Void,
    selectionActions: UserListBookSelectionActions? = nil
  ) {
    self.state = state
    self.contentTopInset = contentTopInset
    self.cover = cover
    self.onSetOrder = onSetOrder
    self.onSetHideFinished = onSetHideFinished
    self.keepDownloadedLine = keepDownloadedLine
    self.onSetKeepDownloaded = onSetKeepDownloaded
    self.onScrolledChanged = onScrolledChanged
    context = itemActionContext
    self.onDeleteImported = onDeleteImported
    self.onRename = onRename
    self.onDelete = onDelete
    self.selectionActions = selectionActions
  }
  public var body: some View {
    ScrollView {
      pageContent
    }.onScrollGeometryChange(for: Bool.self) {
      $0.contentOffset.y + $0.contentInsets.top > 0
    } action: { _, value in
      onScrolledChanged(value)
    }
    .appDialog(
      isPresented: Binding(
        get: { state.deleteImportedItem != nil },
        set: { if !$0 { state.dismissImportedRemoval() } })
    ) {
      if let item = state.deleteImportedItem {
        LibraryDeleteImportedItemDialog(
          item: item, onDismiss: state.dismissImportedRemoval,
          onConfirmDelete: state.confirmImportedRemoval)
      }
    }
    .appDialog(isPresented: $state.renameOpen) {
      AppDialogCard("Rename") {
        VStack(spacing: AppLayout.gridGap) {
          AppTextField("Name", value: $state.renameName, focusRequest: true, singleLine: true)
          if state.list.server == nil && state.list.smart == nil {
            AppTextField("Description", value: $state.renameDescription)
          }
        }
      } actions: {
        AppDialogDismissButton("Cancel") { state.renameOpen = false }
        AppDialogConfirmButton("Save", enabled: !trimmed(state.renameName).isEmpty) {
          state.rename(onRename)
        }
      }
    }.appDialog(isPresented: $state.deleteOpen) {
      AppDialogCard(
        "Delete “\(state.list.name)”?",
        subtitle: state.list.server.map {
          "It goes from \($0.sourceType.displayName()) too; its books stay in your library."
        } ?? "The list goes; its books stay in your library."
      ) {
      } actions: {
        ListDeleteActions(cancel: { state.deleteOpen = false }) {
          state.deleteOpen = false
          onDelete()
        }
      }
    }
  }
  var pageContent: some View {
    VStack(alignment: .leading, spacing: AppLayout.sectionGap) {
      UserListHeader(state: state, cover: cover)
      if let keepDownloadedLine {
        AppPanel {
          AppSettingsRow(
            "Keep the next \(KeepDownloadedCount) downloaded", supporting: keepDownloadedLine,
            icon: .Download,
            onClick: { onSetKeepDownloaded(!state.list.keepNextDownloaded) }, showChevron: false,
            trailing: {
              AppSwitch(
                checked: state.list.keepNextDownloaded,
                label: "Keep the next \(KeepDownloadedCount) downloaded",
                onCheckedChange: onSetKeepDownloaded)
            })
        }
      }
      VStack(alignment: .leading, spacing: AppLayout.headingGap) {
        ViewThatFits(in: .horizontal) {
          HStack(spacing: AppLayout.headingGap) {
            booksHeading.fixedSize(horizontal: true, vertical: false)
            Spacer(minLength: .zero)
            booksControls.fixedSize(horizontal: true, vertical: false)
          }
          VStack(alignment: .leading, spacing: AppLayout.headingGap) {
            booksHeading
            booksControls
          }
        }.modifier(AppSideSheet(isPresented: $orderOpen, title: "List order", height: .content, loop: true) {
          UserListOrderChoices(list: state.list, onSetOrder: onSetOrder, onSetHideFinished: onSetHideFinished)
        } primaryAction: { LoopDoneButton { orderOpen = false } })
        if state.selection != nil { selectionActions }
      }
      if state.shown.isEmpty {
        if state.books.isEmpty, let add = state.onAddBooks {
          VStack(spacing: AppLayout.headingGap) {
            Text(state.emptyTitle).loopText(LoopType.section).accessibilityAddTraits(.isHeader)
            Text(state.emptyLine).loopText(LoopType.body)
              .foregroundStyle(theme.colors[.onSurfaceVariant].color)
            LoopPrimaryAction("Add books", icon: .ArrowForward, action: add)
              .accessibilityIdentifier("empty-list-add-books")
              .padding(.top, AppLayout.headingGap)
          }
          .multilineTextAlignment(.center)
          .frame(maxWidth: .infinity)
          .padding(.vertical, AppLayout.sectionGap)
        } else {
          AppEmptyState(state.emptyTitle, body: state.emptyLine) {}
        }
      } else if state.list.kind == .ServerCollection {
        AppPanel {
          ForEach(state.shown) { row in
            AppBookRow(
              row.title, onClick: { state.tap(row.book) },
              contentPadding: AppListRowDefaults.contentPadding,
              cover: { cover(row.book.item ?? row.book.entry.asReadableItem()) },
              supporting: { AppBookRowLine(row.line) }, trailing: { AppIcon(.NavigateNext) })
          }
        }
      } else {
        LazyVGrid(
          columns: Array(repeating: GridItem(.flexible(), spacing: AppLayout.gridGap), count: 3),
          spacing: AppLayout.gridGap
        ) {
          ForEach(state.shown) { row in book(row) }
        }
      }
    }.animation(reduceMotion ? nil : AppMotion.spatial, value: state.revision).padding(.horizontal, appGutter()).padding(.top, contentTopInset + AppLayout.contentTop)
      .padding(.bottom, AppLayout.contentBottom)
  }
  private var booksHeading: some View {
    let title = state.list.kind == .ServerCollection ? "Series" : "Books"
    return Text("\(title) · \(state.headingCount)").loopText(LoopType.section)
      .accessibilityAddTraits(.isHeader)
  }
  private var booksControls: some View {
    HStack(spacing: AppLayout.headingGap) {
      HStack(spacing: .zero) {
        filtersChip
        if state.showsFilters {
          Rectangle().fill(colors.hair).frame(width: AppLayout.hairline, height: AppLayout.smallIcon)
        }
        if state.list.isEditable && state.list.orders.count > 1 {
          AppChip("Sort", selected: state.list.hideFinished, leadingIcon: .SwapVert) {
            orderOpen = true
          }.accessibilityValue(state.list.order.label)
        } else {
          AppChip("Hide finished", selected: state.list.hideFinished) {
            onSetHideFinished(!state.list.hideFinished)
          }
        }
      }.environment(\.joinedChips, true)
        .background(colors.raised, in: Capsule())
      if state.canSelect && state.selection == nil && !state.shown.isEmpty {
        AppIconButton(.Check, label: "Select books") { state.select([]) }
      }
    }
  }
  var filtersChip: AppChip? {
    guard state.showsFilters else { return nil }
    return AppChip(
      "Filters", selected: state.filtersCount > 0, badgeCount: state.filtersCount,
      leadingIcon: .FilterList, onClick: state.openFilters)
  }
  private func book(_ row: UserListPageState.Book) -> some View {
    let selected = state.selection.map { $0.contains(row.book.entry.itemId) }
    return AppCoverButton(row.title, action: { state.tap(row.book) }) {
      VStack(alignment: .leading, spacing: UserListPageDefaults.titleGap) {
        ListBookCoverFace(
          book: row.book, number: row.number,
          selection: selected, cover: cover)
        Text(row.title).appTextStyle(AppListCoverDefaults.titleStyle).lineLimit(1)
          .foregroundStyle(theme.colors[.onSurface].color)
        Text(row.line).appTextStyle(
          DesignTokens.Typography.bodySmall.adjusted(weight: row.isNext ? 600 : 400)
        ).foregroundStyle(theme.colors[row.isNext ? .primary : .onSurfaceVariant].color).lineLimit(
          1)
      }.opacity(row.book.isMissing ? 0.55 : row.book.isFinished && state.selection == nil ? 0.7 : 1)
    }
    .accessibilityValue(row.number.map { "Number \($0), " + row.line } ?? row.line)
    .accessibilityAddTraits(selected == true ? .isSelected : [])
    .appContextMenu(state.bookMenu(row.book, context: context, onDeleteImported: onDeleteImported))
  }
}
private struct ListBookCoverFace: View {
  @Environment(\.appTheme) private var theme
  @Environment(\.loopColors) private var colors
  let book: UserListBook
  let number: Int?
  let selection: Bool?
  let cover: ListCover
  var body: some View {
    ZStack {
      if book.isMissing {
        theme.colors.surfaceContainerHigh.color
      } else {
        cover(book.item ?? book.entry.asReadableItem())
      }
    }.aspectRatio(2 / 3, contentMode: .fit)
      .clipShape(RoundedRectangle(cornerRadius: DesignTokens.Radius.radiusCover))
      .overlay {
        if selection == true {
          RoundedRectangle(cornerRadius: DesignTokens.Radius.radiusCover)
            .strokeBorder(colors.action, lineWidth: AppLayout.progressRingWidth)
        }
      }
      .overlay(alignment: .topLeading) {
        if let number { AppListNumberBadge(number).padding(UserListPageDefaults.badgeInset) }
      }
      .overlay(alignment: .topTrailing) {
        if let selection {
          AppRoundCheck(checked: selection, ringBackdrop: .surface)
            .padding(UserListPageDefaults.badgeInset)
        } else if book.isFinished {
          AppCoverBadge(color: .primary, round: true) {
            AppIcon(.Check, size: UserListPageDefaults.checkIconSize).foregroundStyle(
              theme.colors.onPrimary.color
            )
            .frame(width: UserListPageDefaults.checkSize, height: UserListPageDefaults.checkSize)
          }.padding(UserListPageDefaults.badgeInset).accessibilityLabel("Finished")
        }
      }
  }
}
public struct UserListPageToolbarItems: View {
  let actions: [AppContextAction]
  public init(actions: [AppContextAction]) { self.actions = actions }
  public var body: some View {
    AppNativeMenu("More for this list", sections: [.init(id: "list", title: "", actions: actions)])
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
