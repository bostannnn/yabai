import CoreModel
import FeatureLibrary
import SwiftUI
import YabaiUI

public struct ListsScreen: View {
  @Environment(\.dynamicTypeSize) private var typeSize
  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  #if os(macOS)
  @Environment(\.phonePreviewScale) private var textScale
  #else
  @ScaledMetric(relativeTo: .body) private var textScale: CGFloat = 1
  #endif
  private let art: ListFolderArt
  private let state: ListsScreenState
  private let cover: ListCover
  private let contentTopInset: CGFloat
  @Environment(\.loopColors) private var colors
  @Environment(\.listFlight) private var flight
  private let searchQuery: Binding<String>?
  private let library: ListsLibrarySearch?
  @State private var typing = false
  private let onScrolledChanged: (Bool) -> Void
  @State private var position = ScrollPosition(edge: .top)
  @State private var scroll = ListsScroll()
  public init(
    state: ListsScreenState, contentTopInset: CGFloat,
    cover: @escaping ListCover = libraryListCover, art: ListFolderArt? = nil,
    searchQuery: Binding<String>? = nil, library: ListsLibrarySearch? = nil,
    onScrolledChanged: @escaping (Bool) -> Void = { _ in }
  ) {
    self.art = art ?? ListFolderArt(cover: cover)
    self.searchQuery = searchQuery
    self.library = library
    self.state = state
    self.contentTopInset = contentTopInset
    self.cover = cover
    self.onScrolledChanged = onScrolledChanged
  }
  public var body: some View {
    if state.route.selection != nil {
      ListsPicker(state: state).appDynamicType().padding(.top, contentTopInset)
    } else {
      catalogue.appDynamicType()
    }
  }
  // Rows that change with every letter don't glide: each spring would start over before the last one ends.
  private var filtering: Bool { !trimmed(state.route.searchQuery).isEmpty }
  // At the accessibility sizes the tools would take most of the screen, and no folders pile up under them.
  private var toolsStay: Bool { !typeSize.isAccessibilitySize }
  private var catalogue: some View {
    GeometryReader { geometry in
      let columns = drawerColumns(width: geometry.size.width)
      let size = folderSize(columns: columns, height: geometry.size.height)
      VStack(spacing: .zero) {
        if toolsStay { tools.appStaysAboveScroll() }
        GeometryReader { pane in drawer(columns: columns, size: size, pane: pane.size) }
      }
    }
  }

  /// Search, the places, and a place's kinds and Sort.
  private var tools: some View {
    let searching = searchQuery != nil && state.route.searching
    let page = state.page
    return VStack(alignment: .leading, spacing: AppLayout.headingGap) {
      if let searchQuery {
        AppSearchBar(query: searchQuery, placeholder: "Search lists and books", compactPlaceholder: "Search",
                     searching: searching, focus: focus, onSearch: submit, onCancel: endSearch)
          .disabled(flight?.shown != nil || state.route.openListId != nil)
      }
      if !searching {
        HStack(spacing: AppLayout.headingGap) {
          ScrollView(.horizontal) { ListsPlacesRow(state: state, places: state.catalog.places) }.scrollIndicators(.hidden)
          if let page { ListsSortButton(page: page, named: state.columns > 1) { try? state.setChoice($0) } }
        }.transition(.opacity)
        if let page, !page.kinds.isEmpty {
          ListsKindsRow(page: page) { try? state.setChoice($0) }.transition(.opacity)
        }
      }
    }.padding(.horizontal, appGutter())
      .padding(.top, searching ? contentTopInset : contentTopInset + AppLayout.contentTop)
  }

  private var focus: Binding<Bool> {
    Binding { typing } set: { value in
      typing = value
      guard value, !state.route.searchOpen else { return }
      withAnimation(motion) { state.route.searchOpen = true }
    }
  }
  private var motion: Animation? { reduceMotion ? nil : AppMotion.listFold }
  private func submit() {
    typing = false
    state.submit()
  }
  private func endSearch() {
    typing = false
    withAnimation(motion) { try? state.endSearch() }
  }

  private func drawer(columns: Int, size: AppListFolderSize, pane: CGSize) -> some View {
    let width = max(0, pane.width - 2 * appGutter() - AppListFolderDefaults.gap * CGFloat(columns - 1)) / CGFloat(columns)
    return ScrollView {
      LazyVStack(alignment: .leading, spacing: .zero) {
        if !toolsStay { tools.padding(.bottom, AppLayout.gridGap) }
        ForEach(state.rows) { row in
          drawingRow(row, width: width, size: size, viewport: pane.height)
            .padding(.horizontal, appGutter())
            .id(row.firstCellIndex)
            .onGeometryChange(for: CGRect.self) { [space = scroll.content] proxy in
              proxy.frame(in: .named(space))
            } action: { frame in
              scroll.measure(frame, row: row, position: $position)
            }
            .onDisappear { scroll.forget(row) }
        }
        if filtering, !(state.searchResult.lists.isEmpty && state.searchResult.books.isEmpty) {
          elsewhere.padding(.horizontal, appGutter()).padding(.top, AppLayout.headingGap)
        }
      }.animation(reduceMotion || filtering ? nil : AppMotion.spatial, value: state.revision).scrollTargetLayout()
        .padding(.bottom, bottomSpace(size: size, viewport: pane.height))
        .coordinateSpace(name: scroll.content)
    }
      .scrollClipDisabled(toolsStay)
      .frame(width: pane.width, height: pane.height)
      .coordinateSpace(name: scroll.viewport)
      .scrollDismissesKeyboard(.immediately).scrollPosition($position)
      .onScrollGeometryChange(for: CGFloat.self) { $0.contentOffset.y + $0.contentInsets.top } action: { _, y in
        scroll.scroll(y, state: state, size: size)
      }
      .onScrollPhaseChange { _, phase in scroll.phase(phase, state: state, size: size) }
      .onDisappear { scroll.save(state, size: size) }
      .onChange(of: DrawerLayout(columns: columns, size: size), initial: true) { _, layout in
        var transaction = Transaction()
        transaction.disablesAnimations = true
        withTransaction(transaction) {
          try? state.resizeGrid(columns: layout.columns, overlaps: layout.size.overlaps)
        }
      }
      .task(latest: DrawerLayout(columns: state.columns, size: size, packed: state.overlaps)) {
        guard columns == state.columns, size.overlaps == state.overlaps else { return }
        scroll.restore(state, size: size, position: $position)
      }
      .onLatest(of: state.scrollReset) { _, _ in
        scroll.reset($position)
        scroll.restore(state, size: size, position: $position)
      }
      .onLatest(of: state.route.scrolled) { _, value in onScrolledChanged(value) }
      .onLatest(of: state.route.filter) { _, _ in try? state.synchronize() }
      .onLatest(of: state.route.searchQuery) { _, _ in try? state.synchronize() }
      .overlay(alignment: .topTrailing) {
        if trimmed(state.route.searchQuery).isEmpty, let letters = state.page?.letters {
          let top = toolsStay ? .zero : contentTopInset + AppLayout.contentTop
          let stripEnd = max(.zero, (appGutter() - AppLetterStripDefaults.width) / 2)
          let fitted = max(.zero, (pane.height - top - AppLayout.contentBottom) / CGFloat(max(1, state.letterStrip.count)))
          AppLetterStrip(letters: state.letterStrip, present: letters, current: state.currentLetter,
            letterHeight: min(AppLetterStripDefaults.letterHeightCompact, fitted)) { letter in
            if let index = state.letterTargets[letter],
               let row = state.rows.last(where: { $0.firstCellIndex <= index }) {
              scroll.seek(row, distance: row.jump(index: index, size: size), position: $position)
            }
          }.padding(.top, top).padding(.trailing, stripEnd)
        }
      }
  }
  private struct DrawerLayout: Equatable {
    let columns: Int
    let size: AppListFolderSize
    var packed: Bool = true
  }

  private func folderSize(columns: Int, height: CGFloat) -> AppListFolderSize {
    if columns > 1 && height >= AppListFolderDefaults.landscapeHeight {
      return AppListFolderDefaults.tablet(textScale: textScale, accessibility: typeSize.isAccessibilitySize)
    }
    return AppListFolderDefaults.phone(textScale: textScale, accessibility: typeSize.isAccessibilitySize)
  }

  private func bottomSpace(size: AppListFolderSize, viewport: CGFloat) -> CGFloat {
    if trimmed(state.route.searchQuery).isEmpty, let room = state.rows.last?.roomBelow(viewport: viewport, size: size) {
      return max(AppLayout.contentBottom, room)
    }
    // Let even the final letter come to the top.
    guard !state.letterTargets.isEmpty else { return AppLayout.contentBottom }
    return max(AppLayout.contentBottom, viewport - size.height)
  }

  @ViewBuilder func drawingRow(_ row: ListsDrawingRow, width: CGFloat,
                               size: AppListFolderSize = AppListFolderDefaults.phone(),
                               viewport: CGFloat = .zero) -> some View {
    if let first = row.cells.first {
      Group {
        if row.isDrawer && size.overlaps {
          ListsPile(row: row, size: size, width: width, viewport: viewport,
                    space: scroll.viewport, state: state, art: art)
        } else if row.isDrawer || first.cell.isHeading {
          HStack(alignment: .top, spacing: AppListFolderDefaults.gap) {
            ForEach(row.cells.indices, id: \.self) { i in
              let placed = row.cells[i]
              if filtering, case .Heading(_, let title, let count, _, _) = placed.cell {
                AppSearchLabel(title, count: count.map(String.init), horizontalInset: .zero)
              } else if case .Heading(_, let title, let count, let span, _) = placed.cell {
                let n = CGFloat(span ?? row.columns)
                AppSectionHeading(title, count: count.map(String.init), countBelow: typeSize.isAccessibilitySize)
                  .frame(width: width * n + AppListFolderDefaults.gap * (n - 1), alignment: .leading)
              } else if case .Folder(let section, let list, let line, _, _, _, _) = placed.cell,
                        let value = state.presentations[list.id] {
                let key = ListFolderKey(list.id, section)
                ListFolder(key: key, presentation: value, line: line, size: size, art: art, state: state)
                  .frame(width: width).modifier(FlightOrigin(key: key, size: size, ids: value.folderBooks.map(\.id)))
              } else {
                Spacer().frame(width: width)
              }
            }
          }.padding(.bottom, row.isDrawer ? AppLayout.gridGap : .zero)
        } else {
          cell(first)
        }
      }.padding(.top, first.top).padding(.bottom, first.bottom)
    }
  }

  @ViewBuilder private func cell(_ placed: ListsCellPresentation) -> some View {
    switch placed.cell {
    case .Card(let underWay):
      ListUnderWayRow(underWay: underWay, cover: cover) { state.actions.onContinue(underWay) }
    case .Places, .Tools, .Heading, .Folder, .Blank: EmptyView()
    case .Rows(_, let lists, let top, _, _, _, _, let query?):
      ListsFoundLine(values: lists, columns: state.columns, divided: !top) { list in
        if let presentation = state.presentations[list.id] {
          ListsFoundList(presentation: presentation, line: placed.listLines[list.id] ?? "", query: query, cover: cover) {
            state.tap(list)
          }.appContextMenu(state.menu(list))
        }
      }
    case .Rows(_, let lists, let top, let bottom, _, _, _, nil):
      VStack(spacing: .zero) {
        if !top { AppListRowDivider() }
        ForEach(lists, id: \.self) { list in
          if let presentation = state.presentations[list.id] {
            ListRow(
              presentation: presentation, line: placed.listLines[list.id] ?? "",
              pinned: state.catalog.preference(list).isPinned,
              selected: state.route.selection.map { $0.contains(list.id) },
              cover: cover,
              onClick: { state.tap(list) }, menu: state.menu(list))
          }
        }
      }.padding(.top, top ? AppListRowDefaults.panelPadding : .zero)
        .padding(.bottom, bottom ? AppListRowDefaults.panelPadding : .zero)
        .modifier(ListsPanelSegment(top: top, bottom: bottom))
    case .Books(let books, let top, _, _):
      ListsFoundLine(values: books, columns: min(state.columns, 2), divided: !top) { book in
        ListsFoundBookRow(book: book, item: state.itemsById[book.entry.itemId],
                          line: placed.bookLines[book.entry.itemId] ?? "", query: trimmed(state.route.searchQuery),
                          cover: cover) { state.open(book) }
      }.foregroundStyle(colors.onBackground)
    case .Folds(let finished, let hidden):
      ListsFolds(finished: finished, hidden: hidden, openFold: state.openFold) {
        try? state.toggleFold($0)
      }
    case .Hidden(let count):
      HStack {
        Text(count == 1 ? "1 list hidden" : "\(count) lists hidden").appTextStyle(
          DesignTokens.Typography.bodyMedium)
        AppTextButton("What Lists shows", action: state.actions.onShowWhatListsShows)
      }
    case .NoMatch(let query):
      LoopEmptyMessage("No matches", body: "No list, and no book in a list, matches “\(query)”.") { elsewhere }
        .frame(maxWidth: .infinity).padding(.vertical, AppLayout.sectionGap)
    }
  }

  @ViewBuilder private var elsewhere: some View {
    if let library {
      let words = trimmed(state.route.searchQuery)
      AppSearchEndRow("Search \(library.name) for “\(words)”") { library.search(words) }
        .accessibilityIdentifier("lists-search-library")
    }
  }
}
/// The same words in the open library.
public struct ListsLibrarySearch {
  let name: String
  let search: (String) -> Void
  public init(_ name: String, search: @escaping (String) -> Void) {
    self.name = name
    self.search = search
  }
}
struct ListsPanelSegment: ViewModifier {
  @Environment(\.loopColors) private var colors
  let top: Bool, bottom: Bool
  func body(content: Content) -> some View {
    content.background(colors.soft).clipShape(
      AppListRowDefaults.segmentShape(top: top, bottom: bottom))
  }
}
private struct ListsKindsRow: View {
  let page: ListsPlacePage
  let onChoiceChange: (ListsPlaceChoice) -> Void
  var body: some View {
    ScrollView(.horizontal) {
      HStack(spacing: AppLayout.smallGap) {
        ForEach(page.kinds, id: \.first) { kind in
          AppTabPill(
            kind.first.label, selected: kind.first == page.choice.kind,
            count: kind.first == .All ? nil : Int32(clamping: kind.second)
          ) {
            onChoiceChange(page.choice.copy { $0.kind = kind.first })
          }
        }
      }
    }.scrollIndicators(.hidden)
  }
}
/// Stands at the end of the places, so it is always in the same spot. On a phone the heading over the folders names the order.
private struct ListsSortButton: View {
  let page: ListsPlacePage
  let named: Bool
  let onChoiceChange: (ListsPlaceChoice) -> Void
  @State private var sortOpen = false
  var body: some View {
    let label = "Sort by " + page.choice.sort.label
    Group {
      if named {
        AppChip(page.choice.sort.label, selected: false, leadingIcon: .SwapVert) { sortOpen = true }
          .fixedSize().accessibilityLabel(label)
      } else {
        AppIconButton(.SwapVert, label: label) { sortOpen = true }
      }
    }.modifier(AppSideSheet(isPresented: $sortOpen, title: "Sort lists", height: .content, loop: true) {
      ListsPlaceSortOptions(page: page) { choice in
        sortOpen = false
        onChoiceChange(choice)
      }
    })
  }
}
private func listOrderIcon(_ sort: ListsSort) -> AppIcons {
  switch sort {
  case .Name: .FormatSize
  case .Recent: .Clock
  case .Size: .MenuBook
  case .Year: .Date
  }
}

public struct ListsSelectionActions: View {
  let state: ListsScreenState
  public init(state: ListsScreenState) {
    self.state = state
  }
  public var body: some View {
    let enabled = !(state.route.selection?.isEmpty ?? true)
    HStack(spacing: AppLayout.gridGap) {
      AppTonalButton("Pin", enabled: enabled, action: state.pinSelection)
      AppTonalButton("Hide", enabled: enabled, action: state.hideSelection)
    }
    .environment(\.appButtonFullWidth, true)
    .padding(.horizontal, appGutter())
    .padding(.vertical, AppLayout.headingGap)
  }
}
public struct ListsToolbarItems: View {
  @Environment(\.loopColors) private var colors
  let onNewSmart: () -> Void, onNewList: () -> Void, onImport: () -> Void, onWhatShows: () -> Void,
    onSelect: () -> Void
  public init(
    onNewSmart: @escaping () -> Void, onNewList: @escaping () -> Void,
    onImport: @escaping () -> Void,
    onWhatShows: @escaping () -> Void, onSelect: @escaping () -> Void
  ) {
    self.onNewSmart = onNewSmart
    self.onNewList = onNewList
    self.onImport = onImport
    self.onWhatShows = onWhatShows
    self.onSelect = onSelect
  }
  public var body: some View {
    ListsNewButton(onNewList: onNewList, onNewSmart: onNewSmart, onImport: onImport)
    AppNativeMenu(
      "More options",
      sections: [
        .init(
          id: "more", title: "",
          actions: [
            .init(id: "showing", title: "What Lists shows", action: onWhatShows),
            .init(id: "select", title: "Select several", icon: .SelectAll, action: onSelect),
          ])
      ])
  }
}

struct ListsPlacesRow: View {
  @Environment(\.loopColors) private var colors
  let state: ListsScreenState
  let places: [ListsPair<ListsFilter, Int?>]
  var body: some View {
    HStack(spacing: AppLayout.headingGap) {
      ForEach(places, id: \.first) { place in
        let selected = state.shown == place.first
        let label = place.first.label() + (place.second.map { ", \($0)" } ?? "")
        AppCoverButton(label, action: { try? state.setFilter(place.first) }) {
          HStack(spacing: AppLayout.headingGap) {
            Text(place.first.label())
            if let count = place.second { Text(String(count)) }
          }.loopText(LoopType.action).foregroundStyle(selected ? colors.action : colors.muted)
            .padding(.horizontal, AppLayout.headingGap).frame(minHeight: AppLayout.iconTouchSize)
            .overlay(alignment: .bottom) {
              if selected { Capsule().fill(colors.action).frame(height: 3) }
            }
        }.accessibilityAddTraits(selected ? .isSelected : [])
      }
    }
  }
}

struct ListsPlaceSortOptions: View {
  let page: ListsPlacePage
  let change: (ListsPlaceChoice) -> Void
  var body: some View {
    VStack(spacing: .zero) {
      ForEach(page.sorts, id: \.self) { sort in
        LoopChoice(sort.label, icon: listOrderIcon(sort), selected: sort == page.choice.sort) {
          change(page.choice.copy { $0.sort = sort })
        }
      }
    }.padding(.horizontal, AppLayout.inset).padding(.bottom, AppLayout.contentBottom)
  }
}
