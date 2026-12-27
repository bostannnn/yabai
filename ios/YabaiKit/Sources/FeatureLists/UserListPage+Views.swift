import CoreModel
import FeatureLibrary
import SwiftUI
import YabaiUI

extension UserListPageDefaults {
  static func columns(width: CGFloat, cellSizeDp: Int, scale: CGFloat) -> Int {
    let available = max(0, width - 2 * appGutter())
    return (try? libraryGridColumns(availableWidth: Float(available), metrics: .init(cellSizeDp: cellSizeDp),
                                    pixelsPerPoint: Float(scale)))?.count ?? 1
  }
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
  private let art: ListFolderArt
  private let pileLibrary: ListPileLibrary
  private let badgedCover: ListCover
  private let onBack: () -> Void
  private let preference: ListPreference
  private let onPin: (Bool) -> Void, onHide: (Bool) -> Void
  @Environment(\.displayScale) private var scale
  private let cellSizeDp: Int
  private let contentTopInset: CGFloat
  private let keepDownloadedLine: String?
  private let onSetKeepDownloaded: (Bool) -> Void, onScrolledChanged: (Bool) -> Void
  private let context: LibraryItemActionContext?
  private let onDeleteImported: ((ReadableItem) -> Void)?
  private let onRename: (String, String) -> Void, onDelete: () -> Void
  private let selectionActions: UserListBookSelectionActions?
  @State private var orderOpen = false
  @State private var headingHeight: CGFloat = .zero
  @Environment(\.listPageInsets) private var insets
  #if os(macOS)
  @Environment(\.phonePreviewScale) private var previewScale
  private var fontScale: Float { Float(previewScale) }
  #else
  @LibraryFoldFontScale private var fontScale
  #endif
  #if DEBUG
  @Environment(\.listPageBody) private var bodyProbe
  #endif
  public init(
    state: UserListPageState, contentTopInset: CGFloat, cellSizeDp: Int = defaultLibraryGridCellSizeDp,
    cover: ListCover? = nil, art: ListFolderArt? = nil,
    pileLibrary: ListPileLibrary = .init(),
    onBack: @escaping () -> Void = {}, preference: ListPreference = .init(),
    onPin: @escaping (Bool) -> Void = { _ in }, onHide: @escaping (Bool) -> Void = { _ in },
    onSetOrder: @escaping (UserListOrder) -> Void, onSetHideFinished: @escaping (Bool) -> Void,
    keepDownloadedLine: String? = nil, onSetKeepDownloaded: @escaping (Bool) -> Void = { _ in },
    onScrolledChanged: @escaping (Bool) -> Void = { _ in },
    itemActionContext: LibraryItemActionContext? = nil,
    onDeleteImported: ((ReadableItem) -> Void)? = nil,
    onRename: @escaping (String, String) -> Void, onDelete: @escaping () -> Void,
    selectionActions: UserListBookSelectionActions? = nil
  ) {
    self.pileLibrary = pileLibrary
    self.cellSizeDp = cellSizeDp
    self.state = state
    self.contentTopInset = contentTopInset
    let folderArt = art ?? ListFolderArt(cover: cover ?? libraryListCover)
    self.art = folderArt
    if let cover, folderArt.onCoverVisible == nil {
      badgedCover = cover
    } else {
      badgedCover = { AnyView(ListPageJacket(item: $0, art: folderArt)) }
    }
    self.onBack = onBack
    self.preference = preference
    self.onPin = onPin
    self.onHide = onHide
    self.cover = cover ?? libraryListCover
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
    #if DEBUG
    let _ = bodyProbe?.record()
    #endif
    GeometryReader { proxy in
      let size = CGSize(width: proxy.size.width - insets.leading - insets.trailing, height: proxy.size.height)
      if fontScale < listLargeText, let width = listPaneWidth(size: size, scale: fontScale, empty: state.books.isEmpty) {
        ListPageWide(state: state, size: size, paneWidth: width, scale: fontScale, library: pileLibrary,
          art: art, context: context, onDeleteImported: onDeleteImported, onBack: onBack,
          actions: menu, selection: selectionActions, controls: booksControls) { width in
            let columns = UserListPageDefaults.columns(width: width, cellSizeDp: cellSizeDp, scale: scale)
            bookRows(columns: columns, beside: true)
              .animation(reduceMotion ? nil : AppMotion.spatial, value: state.revision)
          }
          .onAppear { onScrolledChanged(false) }
      } else {
        ListFolderTones(first: state.coverItems.first, art: art) { tones in
          layers(tones)
        }
      }
    }
    .modifier(AppSideSheet(isPresented: $orderOpen, title: "List order", height: .content, loop: true) {
      UserListOrderChoices(list: state.list, onSetOrder: onSetOrder, onSetHideFinished: onSetHideFinished)
    } primaryAction: { LoopDoneButton { orderOpen = false } })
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
          LoopNameField("Name", value: $state.renameName, readingTitle: true, focusRequest: true)
          if state.list.server == nil && state.list.smart == nil {
            LoopDescriptionField("Description", value: $state.renameDescription)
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
  private var menu: [AppContextAction] {
    state.menu(preference: preference, keepDownloadedLine: keepDownloadedLine,
      onSetKeepDownloaded: onSetKeepDownloaded, onPin: onPin, onHide: onHide)
  }

  private func layers(_ tones: LoopCoverTones?) -> UserListPageLayers<some View, some View> {
    UserListPageLayers(tones: tones, onScrolledChanged: onScrolledChanged) { showName, overArt in
      UserListBar(name: showName ? state.list.name : nil, overArt: overArt,
        back: { if state.selection != nil { state.select(nil) } else { onBack() } },
        add: state.selection == nil ? state.onAddBooks : nil,
        actions: state.selection == nil ? menu : [])
    } header: { hidden in
      UserListHeader(state: state, cover: art.cover, onNameHidden: hidden)
        .padding(.top, contentTopInset + AppLayout.contentTop)
    } sheet: { width, viewport in
      booksContent(width: width, viewport: viewport)
        .animation(reduceMotion ? nil : AppMotion.spatial, value: state.revision)
    }
  }

  // Also used for the kit's intrinsic-size cover alignment render.
  var pageContent: some View { layers(nil).content(width: .zero, viewport: .zero) }

  private var emptyBooks: some View {
    AppPanel { AppSettingsRow(state.emptyTitle, supporting: state.emptyLine) }
  }

  @ViewBuilder private func booksContent(width: CGFloat, viewport: CGFloat) -> some View {
    let columns = UserListPageDefaults.columns(width: width, cellSizeDp: cellSizeDp, scale: scale)
    let bottom = AppLayout.contentBottom + insets.bottom
    if state.books.isEmpty {
      if state.firstBooksAction != nil {
        ListEmptyPlaces(columns: columns)
          .padding(.horizontal, appGutter()).padding(.top, AppLayout.inset)
          .frame(height: viewport)
      } else {
        emptyBooks.padding(.horizontal, appGutter()).padding(.top, AppLayout.inset)
          .padding(.bottom, bottom).frame(minHeight: viewport, alignment: .top)
      }
    } else {
      LazyVStack(alignment: .leading, spacing: .zero,
                 pinnedViews: fontScale < listLargeText ? [.sectionHeaders] : []) {
        Section {
          bookRows(columns: columns)
            .padding(.horizontal, appGutter())
            .padding(.bottom, bottom)
            .frame(minHeight: max(.zero, viewport - headingHeight), alignment: .top)
        } header: {
          sheetHeading
            .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { headingHeight = $0 }
        }
      }
    }
  }

  private var sheetHeading: some View {
    let selecting = state.selection != nil && selectionActions != nil
    // Keep the normal line's height even when the selection tools fit on a shorter line.
    return ZStack {
      booksHeading
        .opacity(selecting ? 0 : 1)
        .allowsHitTesting(!selecting)
        .accessibilityHidden(selecting)
      if selecting { selectionActions }
    }
    .frame(maxWidth: .infinity, minHeight: AppLayout.iconTouchSize + AppLayout.smallGap * 2)
    .padding(.horizontal, appGutter())
    .padding(.vertical, AppLayout.headingGap)
    .background(colors.background, in: UnevenRoundedRectangle(
      topLeadingRadius: DesignTokens.Radius.radiusSheet, topTrailingRadius: DesignTokens.Radius.radiusSheet))
  }

  @ViewBuilder private func bookRows(columns: Int, beside: Bool = false) -> some View {
    #if DEBUG
    let _ = bodyProbe?.recordGrid()
    #endif
    if state.shown.isEmpty {
      emptyBooks
    } else if state.list.kind == .ServerCollection {
      LazyVStack(spacing: .zero) {
        ForEach(state.shown) { row in
          AppBookRow(
            row.title, onClick: { state.tap(row.book) },
            contentPadding: AppListRowDefaults.contentPadding,
            cover: { cover(row.book.item ?? row.book.entry.asReadableItem()) },
            supporting: { AppBookRowLine(row.line) }, trailing: { AppIcon(.NavigateNext) })
            .background(colors.soft)
        }
      }
    } else {
      let gap = AppLayout.gridGap
      LazyVGrid(
        columns: Array(repeating: GridItem(.flexible(), spacing: gap, alignment: .top), count: columns),
        spacing: gap
      ) {
        ForEach(state.shown) { row in book(row, beside: beside) }
      }
    }
  }

  private var booksHeading: some View {
    ViewThatFits(in: .horizontal) {
      HStack(spacing: AppLayout.smallGap) {
        heading.fixedSize()
        selectButton
        Spacer(minLength: .zero)
        booksControls.fixedSize()
      }
      VStack(alignment: .leading, spacing: AppLayout.headingGap) {
        HStack {
          heading
          Spacer(minLength: .zero)
          selectButton
        }
        AppFlowRow {
          filtersChip
          orderChip
        }
      }
      // One line is as tall as its buttons and keeps clear of the covers by itself.
      .padding(.bottom, AppLayout.smallGap)
    }
  }
  private var heading: some View {
    HStack(spacing: AppLayout.countGap) {
      Text(state.facts.heading).foregroundStyle(colors.onBackground)
      Text(state.headingCount).foregroundStyle(colors.muted)
    }.loopText(LoopType.section).accessibilityElement(children: .combine).accessibilityAddTraits(.isHeader)
  }
  private var booksControls: some View {
    HStack(spacing: .zero) {
      filtersChip
      if state.showsFilters && state.list.kind != .Finished {
        Rectangle().fill(colors.hair).frame(width: AppLayout.hairline, height: AppLayout.smallIcon)
      }
      orderChip
    }.environment(\.joinedChips, true)
      .background(colors.raised, in: Capsule())
  }
  @ViewBuilder private var orderChip: some View {
    if state.list.isEditable && state.list.orders.count > 1 {
      AppChip(state.list.order == .Custom ? "List order" : state.list.order.label,
              selected: state.list.hideFinished, leadingIcon: .SwapVert) {
        orderOpen = true
      }.accessibilityValue(state.list.order.label)
    } else if state.list.kind != .Finished {
      AppChip("Hide finished", selected: state.list.hideFinished) {
        onSetHideFinished(!state.list.hideFinished)
      }
    }
  }
  @ViewBuilder private var selectButton: some View {
    if state.canSelect && !state.shown.isEmpty {
      AppIconButton(.Check, label: "Select books") { state.select([]) }
    }
  }
  var filtersChip: AppChip? {
    guard state.showsFilters else { return nil }
    return AppChip(
      "Filters", selected: state.filtersCount > 0, badgeCount: state.filtersCount,
      leadingIcon: .FilterList, onClick: state.openFilters)
  }
  private func book(_ row: UserListPageState.Book, beside: Bool) -> some View {
    let id = row.book.entry.itemId
    let selected = state.selection.map { $0.contains(id) }
    let travels = !beside && state.coverItems.prefix(AppListFolderDefaults.covers).contains { textEquals($0.id, id) }
    return AppCoverButton(row.title, action: { state.tap(row.book) }) {
      VStack(alignment: .leading, spacing: UserListPageDefaults.titleGap) {
        ListBookCoverFace(
          book: row.book, number: row.number,
          selection: selected, everyBookIsRead: state.list.kind == .Finished,
          cover: row.number != nil || selected != nil || (row.book.isFinished && state.list.kind != .Finished)
            ? badgedCover : cover)
          .modifier(FlightTarget(id: travels ? id : nil))
        Text(row.title).loopText(AppBookType.title(row.title, style: AppListCoverDefaults.titleStyle)).lineLimit(2)
          .foregroundStyle(theme.colors[.onSurface].color)
        Text(row.line).appTextStyle(
          DesignTokens.Typography.bodySmall.adjusted(weight: row.isNext ? AppWeight.strong : AppWeight.supporting)
        ).foregroundStyle(row.isNext ? colors.action : colors.muted).lineLimit(2)
      }.opacity(row.book.isMissing ? 0.55 : row.book.isFinished && state.selection == nil && state.list.kind != .Finished ? 0.7 : 1)
    }
    .accessibilityValue(row.number.map { "Number \($0), " + row.line } ?? row.line)
    .accessibilityAddTraits(selected == true ? .isSelected : [])
    .appContextMenu(state.bookMenu(row.book, context: context, onDeleteImported: onDeleteImported))
  }
}
private struct ListBookCoverFace: View {
  @Environment(\.appTheme) private var theme
  let book: UserListBook
  let number: Int?
  let selection: Bool?
  let everyBookIsRead: Bool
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
      .modifier(ListBookMarks(number: number, selection: selection, finished: book.isFinished && !everyBookIsRead))
  }
}

struct ListBookMarks: ViewModifier {
  @Environment(\.loopColors) private var colors
  let number: Int?
  let selection: Bool?
  let finished: Bool

  func body(content: Content) -> some View {
    content
      .overlay {
        if selection == true {
          RoundedRectangle(cornerRadius: DesignTokens.Radius.radiusCover)
            .strokeBorder(colors.action, lineWidth: AppLayout.progressRingWidth)
        }
      }
      .overlay(alignment: .topLeading) {
        if let number {
          AppListNumberBadge(number).modifier(LoopListBadgeSize()).padding(UserListPageDefaults.badgeInset)
            .modifier(FlightPart(.rest))
        }
      }
      .overlay(alignment: .topTrailing) {
        if let selection {
          AppRoundCheck(checked: selection, ringBackdrop: .surface)
            .padding(UserListPageDefaults.badgeInset)
        } else if finished {
          AppFinishedCheck(size: UserListPageDefaults.checkSize, iconSize: UserListPageDefaults.checkIconSize)
            .padding(UserListPageDefaults.badgeInset).accessibilityLabel("Finished")
            .modifier(FlightPart(.rest))
        }
      }
  }
}
