import CoreModel
import FeatureLibrary
import SwiftUI
import YabaiUI

public struct ListsScreen: View {
  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  private let state: ListsScreenState
  private let cover: ListCover
  private let contentTopInset: CGFloat
  private let onScrolledChanged: (Bool) -> Void
  @State private var position = ScrollPosition(edge: .top)
  @State private var frames: [Int: CGRect] = [:]
  @State private var restored = false
  @State private var restoreOffset: Int?
  @State private var scrollY: CGFloat = 0
  @State private var scrollInset: CGFloat = 0
  @State private var coordinateSpace = UUID()
  public init(
    state: ListsScreenState, contentTopInset: CGFloat,
    cover: @escaping ListCover = libraryListCover,
    onScrolledChanged: @escaping (Bool) -> Void = { _ in }
  ) {
    self.state = state
    self.contentTopInset = contentTopInset
    self.cover = cover
    self.onScrolledChanged = onScrolledChanged
  }
  public var body: some View {
    GeometryReader { geometry in
      let space = coordinateSpace
      ScrollView {
        LazyVStack(alignment: .leading, spacing: .zero) {
          ForEach(state.rows) { row in
            drawingRow(
              row,
              width: max(
                .zero,
                (geometry.size.width - appGutter() * 2 - AppLayout.gridGap
                  * CGFloat(state.columns - 1)) / CGFloat(state.columns))
            )
            // Keep the gutter inside each scroll target, including Search rows.
            .padding(.horizontal, appGutter())
            .id(row.firstCellIndex)
            .onGeometryChange(for: CGRect.self) {
              $0.frame(in: .named(space))
            } action: { frame in
              frames[row.firstCellIndex] = frame
              if let restoreOffset,
                row.firstCellIndex == state.route.gridState.firstVisibleItemIndex
              {
                position.scrollTo(y: max(.zero, frame.minY + CGFloat(restoreOffset) - scrollInset))
                self.restoreOffset = nil
              }
            }
          }
        }.animation(reduceMotion ? nil : AppMotion.spatial, value: state.revision).scrollTargetLayout()
          .padding(.top, contentTopInset + AppLayout.contentTop).padding(
            .bottom, AppLayout.contentBottom
          )
          .coordinateSpace(name: coordinateSpace)
      }.scrollPosition($position)
        .onScrollGeometryChange(for: ListsScrollGeometry.self) {
          .init(y: $0.contentOffset.y, inset: $0.contentInsets.top)
        } action: { _, value in
          scrollY = value.y
          scrollInset = value.inset
          guard restored, restoreOffset == nil else { return }
          let top = value.y + value.inset
          if let row = frames.filter({ $0.value.maxY > top }).min(by: { $0.key < $1.key }) {
            state.reportScroll(index: row.key, offset: Int(max(.zero, top - row.value.minY)))
          }
        }
        .task {
          guard !restored else { return }
          let saved = state.route.gridState
          restored = true
          if saved.firstVisibleItemIndex > 0 || saved.firstVisibleItemScrollOffset > 0 {
            restoreOffset = saved.firstVisibleItemScrollOffset
            position.scrollTo(id: saved.firstVisibleItemIndex, anchor: .top)
          }
        }
        .onChange(of: state.scrollReset) { _, _ in
          restoreOffset = nil
          frames = [:]
          position.scrollTo(edge: .top)
        }
        .onChange(of: state.route.scrolled) { _, value in onScrolledChanged(value) }
        .onChange(of: state.route.filter) { _, _ in try? state.synchronize() }
        .onChange(of: state.route.searchQuery) { _, _ in try? state.synchronize() }
        .overlay(alignment: .topTrailing) {
          if trimmed(state.route.searchQuery).isEmpty, let letters = state.page?.letters {
            let top = contentTopInset + AppLayout.contentTop
            let stripEnd = max(.zero, (appGutter() - AppLetterStripDefaults.width) / 2)
            let fitted = max(.zero, (geometry.size.height - top - AppLayout.contentBottom) / CGFloat(max(1, state.letterStrip.count)))
            AppLetterStrip(letters: state.letterStrip, present: letters, current: state.currentLetter,
              letterHeight: min(AppLetterStripDefaults.letterHeightCompact, fitted)) { letter in
              if let index = state.letterTargets[letter] { position.scrollTo(id: index, anchor: .top) }
            }.padding(.top, top).padding(.trailing, stripEnd)
          }
        }
    }
  }
  @ViewBuilder func drawingRow(_ row: ListsDrawingRow, width: CGFloat) -> some View {
    if let first = row.cells.first, case .Tile = first.cell {
      HStack(alignment: .top, spacing: AppLayout.gridGap) {
        ForEach(Array(row.cells.enumerated()), id: \.offset) { _, placed in
          cell(placed, width: width).frame(width: width)
        }
      }.padding(.top, first.top).padding(.bottom, first.bottom)
    } else if let placed = row.cells.first {
      cell(placed, width: width).padding(.top, placed.top).padding(.bottom, placed.bottom)
    }
  }
  @ViewBuilder private func cell(_ placed: ListsCellPresentation, width: CGFloat) -> some View {
    switch placed.cell {
    case .Places(let places):
      ScrollView(.horizontal) { ListsPlacesRow(state: state, places: places) }.scrollIndicators(
        .hidden)
    case .Tools(let page): ListsToolRow(page: page) { try? state.setChoice($0) }
    case .Card(let underWay):
      ListUnderWayCard(
        underWay: underWay, cover: cover, onContinue: { state.actions.onContinue(underWay) },
        onOpen: { state.actions.onOpenList(underWay.list) })
    case .Heading(_, let title, let count, let seeAll, let seeAllCount):
      HStack {
        AppSectionHeading(title, count: count.map(String.init))
        Spacer(minLength: .zero)
        if let seeAll { AppTextButton("See all \(seeAllCount)") { try? state.setFilter(seeAll) } }
      }
    case .Tile(_, let list, let caption): tile(list, caption: caption)
    case .Strip(let row):
      ScrollView(.horizontal) {
        LazyHStack(alignment: .top, spacing: AppLayout.gridGap) {
          ForEach(row.lists, id: \.self) { list in
            stripTile(list, width: width)
          }
        }.padding(.trailing, appGutter())
      }.padding(.trailing, -appGutter()).scrollIndicators(.hidden)
    case .Rows(_, let lists, let top, let bottom, _, _, _, let highlight):
      VStack(spacing: .zero) {
        if !top { AppListRowDivider() }
        ForEach(lists, id: \.self) { list in
          if let presentation = state.presentations[list.id] {
            ListRow(
              presentation: presentation, line: placed.listLines[list.id] ?? "",
              pinned: state.catalog.preference(list).isPinned,
              selected: state.route.selection.map { $0.contains(list.id) }, highlight: highlight,
              cover: cover,
              onClick: { state.tap(list) }, menu: state.menu(list))
          }
        }
      }.padding(.top, top ? AppListRowDefaults.panelPadding : .zero)
        .padding(.bottom, bottom ? AppListRowDefaults.panelPadding : .zero)
        .modifier(ListsPanelSegment(top: top, bottom: bottom))
    case .Books(let books, let top, let bottom, _):
      VStack(spacing: .zero) {
        if !top { AppListRowDivider() }
        ForEach(books, id: \.self) { book in
          AppBookRow(
            state.itemsById[book.entry.itemId]?.libraryBookTitle() ?? book.entry.title,
            onClick: {
              state.actions.onOpenBook(
                state.itemsById[book.entry.itemId] ?? book.entry.asReadableItem())
            }, contentPadding: AppListRowDefaults.contentPadding,
            cover: { cover(state.itemsById[book.entry.itemId] ?? book.entry.asReadableItem()) },
            supporting: {
              if let primary = book.entry.primaryText { AppBookRowLine(primary) }
              AppBookRowLine(placed.bookLines[book.entry.itemId] ?? "")
            }, trailing: { AppIcon(.NavigateNext) })
        }
      }.modifier(ListsPanelSegment(top: top, bottom: bottom))
    case .Letter(let letter): AppGroupLabel(letter)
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
      AppEmptyState("No list or book in a list matches “\(query)”.", body: "")
    }
  }
  func stripTile(_ list: UserList, width: CGFloat) -> some View {
    tile(list, caption: state.presentations[list.id]?.tileCaption ?? "")
      .frame(width: width)
  }
  @ViewBuilder private func tile(_ list: UserList, caption: String) -> some View {
    if let presentation = state.presentations[list.id] {
      ListTile(
        presentation: presentation, caption: caption,
        selected: state.route.selection.map { $0.contains(list.id) }, cover: cover,
        onClick: { state.tap(list) }, menu: state.menu(list))
    }
  }
}
private struct ListsScrollGeometry: Equatable {
  let y: CGFloat
  let inset: CGFloat
}
private struct ListsPanelSegment: ViewModifier {
  @Environment(\.appTheme) private var theme
  let top: Bool, bottom: Bool
  func body(content: Content) -> some View {
    content.background(theme.colors.surfaceContainer.color).clipShape(
      AppListRowDefaults.segmentShape(top: top, bottom: bottom))
  }
}
private struct ListsToolRow: View {
  let page: ListsPlacePage
  let onChoiceChange: (ListsPlaceChoice) -> Void
  @State private var sortOpen = false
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
        AppChip(page.choice.sort.label, selected: false, leadingIcon: .SwapVert) {
          sortOpen = true
        }.modifier(AppSideSheet(isPresented: $sortOpen, title: "Sort lists", height: .content, loop: true) {
          VStack(spacing: .zero) {
            ForEach(page.sorts, id: \.self) { sort in
              LoopChoice(sort.label, icon: listOrderIcon(sort), selected: sort == page.choice.sort) {
                sortOpen = false
                onChoiceChange(page.choice.copy { $0.sort = sort })
              }
            }
          }.padding(.horizontal, AppLayout.inset).padding(.bottom, AppLayout.contentBottom)
        })
      }
    }.scrollIndicators(.hidden)
  }
}
private func listOrderIcon(_ sort: ListsSort) -> AppIcons {
  switch sort {
  case .Name: .FormatSize
  case .Recent: .History
  case .Size: .MenuBook
  case .Year: .SwapVert
  }
}

public struct ListsSelectionActions: View {
  let state: ListsScreenState
  private let title: String?
  public init(state: ListsScreenState, title: String? = nil) {
    self.state = state
    self.title = title
  }
  public var body: some View {
    VStack(spacing: AppLayout.headingGap) {
      HStack {
        AppIconButton(.Close, label: "Close") { state.select(nil) }
        Text(title ?? "\(state.route.selection?.count ?? 0) selected").appTextStyle(
          DesignTokens.Typography.sectionHeading)
        AppTextButton("Select all", action: state.selectAll)
      }
      HStack {
        AppTonalButton(
          "Pin", enabled: !(state.route.selection?.isEmpty ?? true), action: state.pinSelection)
        AppButton(
          "Hide", enabled: !(state.route.selection?.isEmpty ?? true), action: state.hideSelection)
      }
    }.padding(AppLayout.inset)
  }
}
public struct ListsToolbarItems: View {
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
    AppNativeMenu(
      "New list", icon: .Add,
      sections: [
        .init(
          id: "new", title: "",
          actions: [
            .init(
              id: "smart", title: "Smart list", supporting: "Filters in a library, kept up to date",
              icon: .Tune, action: onNewSmart),
            .init(
              id: "list", title: "List", supporting: "You pick the books, in your order",
              icon: .Checklist, action: onNewList),
            .init(
              id: "import", title: "Import a reading order", supporting: "From a .cbl file",
              icon: .Description, action: onImport),
          ])
      ])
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

/// The host uses this content with its tab-bar search role and the same route owner.
public struct ListsSearchResults: View {
  private let state: ListsScreenState
  private let contentTopInset: CGFloat
  private let cover: ListCover
  public init(
    state: ListsScreenState, contentTopInset: CGFloat, cover: @escaping ListCover = libraryListCover
  ) {
    self.state = state
    self.contentTopInset = contentTopInset
    self.cover = cover
  }
  public var body: some View {
    ListsScreen(state: state, contentTopInset: contentTopInset, cover: cover)
  }
}

struct ListsPlacesRow: View {
  let state: ListsScreenState
  let places: [ListsPair<ListsFilter, Int?>]
  var body: some View {
    HStack(spacing: AppLayout.headingGap) {
      ForEach(places, id: \.first) { place in
        AppChip(
          place.first.label(), selected: state.shown == place.first,
          count: place.second.map { Int32(clamping: $0) }
        ) { try? state.setFilter(place.first) }
      }
    }
  }
}
