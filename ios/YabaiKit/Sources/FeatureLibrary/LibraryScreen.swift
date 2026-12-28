import CoreModel
import SwiftUI
import YabaiUI

extension EnvironmentValues {
  @Entry package var libraryDockHeight: CGFloat = 0
}

/// Library controls fill the phone slots by default; hosts may replace any slot.
@MainActor public struct LibraryScreenSlots {
  package var push: LibraryPush?
  package var barHeight = libraryFoldBar
  package var otherFolds: [LibraryFoldState] = []
  package var foldTools: ((LibraryScreenState, Bool) -> AnyView)?
  public var headingActions: ((LibraryScreenState) -> AnyView)?
  public var appliedFilters: ((LibraryScreenState) -> AnyView)?
  public var searchTagStrip: ((LibraryScreenState) -> AnyView)?
  public var filterSheet: ((LibraryScreenState) -> AnyView)?
  public var dockedPanel: ((LibraryScreenState) -> AnyView)?
  public init() {
    headingActions = { AnyView(LibraryFilterRow(state: $0)) }
    appliedFilters = { AnyView(LibraryAppliedFiltersRow(state: $0)) }
    searchTagStrip = { state in
      let version = state.tagRevision
      return AnyView(LibrarySearchTagStrip(suggestions: state.tagSuggestions) { chip in
        state.chooseSuggestion(chip, version: version)
      })
    }
    filterSheet = { AnyView(LibraryFilterSheetHost(screen: $0)) }
  }
}
enum LibraryRowID: Hashable, Sendable {
  case top, heading, filters, tags, empty
  case tile([UInt16])
  case placeholder(Int)
}
public struct LibraryScreen: View {
  @Environment(\.libraryDockHeight) private var dockHeight
  @Environment(\.libraryMarqueesEnabled) private var marqueeEnabled
  @Environment(\.libraryFrontScreen) private var frontScreen
  @Environment(\.displayScale) private var scale
  let state: LibraryScreenState
  let slots: LibraryScreenSlots
  let contentTopInset: CGFloat
  @State var viewport = LibraryViewportTracker()
  @State private var plainScroll = ScrollPosition(idType: LibraryRowID.self)
  @Environment(\.loopColors) private var colors
  @Environment(\.dynamicTypeSize) private var type
  public init(
    state: LibraryScreenState, slots: LibraryScreenSlots = .init(), contentTopInset: CGFloat = 0
  ) {
    self.state = state
    self.slots = slots
    self.contentTopInset = contentTopInset
  }
  public var body: some View {
    GeometryReader { proxy in
      if let page = state.input.foldPage {
        LibraryFoldPane(screen: self, page: page, available: proxy.size, insets: proxy.safeAreaInsets)
      } else {
        plainPage(proxy)
          .modifier(PlainLibraryEdge(enabled: slots.push != nil))
          .padding(.top, slots.push == nil ? .zero : slots.barHeight)
          .modifier(LibraryPushedList(push: slots.push))
      }
    }
    .safeAreaInset(edge: .bottom, spacing: .zero) {
      if !state.isLeaving { LibraryPagingNotice(state: state) }
    }
    .environment(\.libraryOnlineCoverSources, state.input.onlineCoverSources)
    .environment(\.libraryMarqueesEnabled, marqueeEnabled
      && (frontScreen == nil || frontScreen == ObjectIdentifier(state))
      && !state.saved.isFilterSheetOpen && !state.browseControls.saved.expanded && state.quickBook == nil && state.deleteImportedItem == nil)
    .modifier(LibraryBrowseSynchronization(state: state))
    .modifier(LibraryQuickActions(state: state))
    .appDialog(
      isPresented: Binding(
        get: { state.deleteImportedItem != nil }, set: { if !$0 { state.deleteImportedItem = nil } }
      )
    ) {
      if let item = state.deleteImportedItem {
        LibraryDeleteImportedItemDialog(item: item, onDismiss: { state.deleteImportedItem = nil }) {
          item in
          state.callbacks.onDeleteImported?(item)
          state.deleteImportedItem = nil
        }
      }
    }
    .background {
      if !state.isLeaving {
        LibraryWindowTasks(state: state)
      }
    }
    .onDisappear {
      viewport.detach(state)
      state.dispose()
    }
  }
  func gridColumns(width: CGFloat) -> Int {
    let density = LibraryCoverSize.of(gridCellSizeDp: state.input.gridCellSizeDp)
    let columns =
      (try? libraryGridColumns(
        availableWidth: Float(width - AppLayout.gutter * 2),
        metrics: .init(cellSizeDp: density.layoutCellSize(largeText: type.isAccessibilitySize)),
        pixelsPerPoint: Float(scale)))
      ?? .init(count: 1, cellWidth: 0)
    return columns.count
  }

  private func plainPage(_ proxy: GeometryProxy) -> some View {
    let docked = state.saved.isFilterSheetOpen && slots.dockedPanel != nil
      && proxy.size.width >= 840 && type < .xxxLarge
    let reservedWidth: CGFloat = docked ? 360 : 0
    let columns = gridColumns(width: proxy.size.width - reservedWidth)
    return HStack(alignment: .top, spacing: .zero) {
      let railVisible = state.railVisible
      scrollContent(columns: columns)
        .onChange(of: columns, initial: true) { state.setGridColumns(columns) }
        .overlay(alignment: .trailing) {
          if railVisible { LibraryRail(state: state, letters: state.letters) }
        }
        .overlay(alignment: .bottomTrailing) {
          LibraryBackToTop(state: state, railVisible: railVisible)
            .padding(.bottom, dockHeight)
        }
      if docked { slots.dockedPanel?(state).frame(width: reservedWidth) }
    }.environment(\.loopCommandsNamed, proxy.size.width - reservedWidth >= wideWindow)
    .overlay { if !docked && state.saved.isFilterSheetOpen { slots.filterSheet?(state) } }
  }

  @ViewBuilder private func scrollContent(columns: Int) -> some View {
    if state.refresh.canPullToRefresh {
      grid(columns: columns).refreshable { await state.refresh.pull() }
    } else {
      grid(columns: columns)
    }
  }
  private func grid(columns: Int) -> some View {
    ScrollView {
      LazyVStack(alignment: .leading, spacing: AppLayout.gridGap) {
        catalogHeading.id(LibraryRowID.heading).modifier(measure(state.leadingCount - 1))
        catalogRows(columns: columns)
      }.scrollTargetLayout().coordinateSpace(name: "library-content")
        // Clear both floating controls without making the last card a dead target.
        .padding(.bottom, AppLayout.contentBottom + dockHeight + (state.backToTopVisible
          ? AppLayout.iconTouchSize + AppLayout.gridGap + AppLayout.smallGap : .zero))
    }
    // Insets belong to the viewport. A restored scroll target must not
    // absorb the lazy stack's leading and top padding on tab re-entry.
    .contentMargins(.horizontal, AppLayout.gutter, for: .scrollContent)
    .contentMargins(.top, contentTopInset + AppLayout.contentTop, for: .scrollContent)
    .scrollPosition($plainScroll)
    .modifier(LibraryScrollTracking(state: state, viewport: viewport, contentTopInset: contentTopInset,
                                    scroll: $plainScroll))
  }
  var catalogHeading: some View {
    VStack(alignment: .leading, spacing: AppLayout.headingGap) {
      if state.searchApplied, state.callbacks.onSearch != nil { LibraryAppliedSearch(state: state) }
      HStack {
        libraryHeadingContent(state.gridHeading(), actions: slots.headingActions?(state)) {
          state.callbacks.onFilterStateChanged($0)
        }.appDynamicType()
      }
      if state.appliedFilterCount > 0 { slots.appliedFilters?(state).id(LibraryRowID.filters) }
      if !state.tagSuggestions.isEmpty { slots.searchTagStrip?(state).id(LibraryRowID.tags) }
    }.padding(.bottom, LibrarySeriesStackRaise)
  }

  @ViewBuilder func catalogRows(columns: Int) -> some View {
    if state.itemCount == 0 {
      emptyGridContent(columns: columns)
        .id(LibraryRowID.empty).modifier(measure(state.leadingCount))
    } else {
      LibraryGridTiles(state: state, columns: columns, viewport: viewport)
    }
  }

  private func measure(_ index: Int) -> LibraryMeasure { .init(index: index, viewport: viewport) }
}

/// The words whose results fill the grid. A press goes on searching with them.
private struct LibraryAppliedSearch: View {
  let state: LibraryScreenState
  @State private var place = LoopPlace()
  var body: some View {
    AppSearchField(
      query: Binding(get: { state.input.searchQuery }, set: { if $0.isEmpty { state.callbacks.onClearSearch?() } }),
      placeholder: "Search", onClick: { state.callbacks.onSearch?(place.frame) }
    )
    .disabled(state.pickingBooks)
    .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { [place] in place.frame = $0 }
    .accessibilityIdentifier("library-applied-search")
  }
}

struct LibraryRail: View {
  let state: LibraryScreenState
  let letters: [String]
  var body: some View {
    AlphabetNavigationRail(
      sections: letters, activeSection: state.activeLetter, onSectionSelected: state.jump
    ).padding(.trailing, AppLayout.smallGap)
  }
}

struct LibraryBackToTop: View {
  let state: LibraryScreenState
  let railVisible: Bool
  var body: some View {
    if state.backToTopVisible {
      LibraryBackToTopButton(onClick: state.backToTop).padding(
        .trailing, railVisible ? AppLayout.iconTouchSize : AppLayout.gutter
      ).padding(.bottom, AppLayout.contentBottom)
    }
  }
}

private struct LibraryWindowTasks: View {
  @Environment(\.libraryTagSorting) private var tagSorting
  let state: LibraryScreenState
  var body: some View {
    LibraryPrefetchTask(state: state)
      .task(latest: state.paging.map(ObjectIdentifier.init)) { [paging = state.paging] in
        try? await paging?.observe()
      }
      .task(
        latest: AlphabetTaskKey(
          context: textKey(state.input.browseContextKey), window: state.paging.map(ObjectIdentifier.init),
          sort: state.input.sortMode, reversed: state.input.sortReversed)
      ) {
        try? await state.observeAlphabet()
      }
      .task(
        latest: SuggestionTaskKey(
          revision: state.revision, sorting: tagSorting.sortingFor(source: state.input.source))
      ) {
        try? await state.updateSuggestions(
          sorting: tagSorting.sortingFor(source: state.input.source) ?? .init())
      }
      .task(
        latest: BadgeTaskKey(
          revision: state.revision,
          pagingRevision: state.paging?.revision ?? 0)
      ) {
        try? await state.badges.resolve(
          items: state.paging == nil ? state.gridItems : state.renderedItems,
          needed: state.input.windowBadgesNeeded
            && (state.paging != nil || state.input.resolveWindowBadgesForVisibleItems),
          resolver: state.badgeResolver)
      }
      .task(
        latest: RestoreTaskKey(
          count: state.itemCount, loading: state.loading, revision: state.revision,
          pagingRevision: state.paging?.revision ?? 0)
      ) {
        state.pagingWindowChanged()
        try? await state.restoreIfReady()
      }
  }
}

private struct LibraryPrefetchTask: View {
  @Environment(\.libraryCoverGeneration) private var generation
  let state: LibraryScreenState
  var body: some View {
    let key = PrefetchTaskKey(
      scrolling: state.scrolling, generation: generation,
      revision: state.revision, pagingRevision: state.paging?.revision ?? 0)
    Rectangle().opacity(0).allowsHitTesting(false).accessibilityHidden(true)
      .task(latest: key) { try? await state.observePrefetch(generation: generation) }
      .task(latest: key) { try? await state.observeSeriesStacks(generation: generation) }
  }
}
private struct AlphabetTaskKey: Hashable {
  let context: [UInt16]
  let window: ObjectIdentifier?
  let sort: LibrarySortMode
  let reversed: Bool
}
private struct SuggestionTaskKey: Hashable {
  let revision: Int
  let sorting: LibraryTagSorting?
}
private struct BadgeTaskKey: Hashable {
  let revision: Int
  let pagingRevision: Int
}
private struct PrefetchTaskKey: Hashable {
  let scrolling: Bool
  let generation: Int64
  let revision: Int
  let pagingRevision: Int
}
private struct RestoreTaskKey: Hashable {
  let count: Int
  let loading: Bool
  let revision: Int
  let pagingRevision: Int
}

/// Line 46 applies this to its host and supplies SourceNavigationMenu in the leading slot.
public struct LibraryPhoneTopBar<Leading: View>: ViewModifier {
  @Environment(\.loopColors) private var colors
  package let bar: LibraryPhoneBar<Leading>
  public init(
    state: LibraryScreenState, connectionStatus: String? = nil, downloads: AnyView? = nil,
    @ViewBuilder leading: () -> Leading
  ) {
    bar = LibraryPhoneBar(state: state, status: connectionStatus, downloads: downloads, leading: leading())
  }

  public func body(content: Content) -> some View {
    VStack(spacing: .zero) {
      bar
      content.modifier(PlainLibraryEdge())
    }
    #if os(iOS)
    .toolbar(.hidden, for: .navigationBar)
    #endif
    .background(colors.background)
  }
}

private struct PlainLibraryEdge: ViewModifier {
  var enabled = true
  @Environment(\.loopColors) private var colors
  @ViewBuilder func body(content: Content) -> some View {
    if enabled {
      content.mask(alignment: .top) {
        GeometryReader { proxy in
          LinearGradient(colors: [.clear, colors.onBackground],
                         startPoint: .top, endPoint: .init(x: 0.5,
                           y: AppLayout.contentTop / max(1, proxy.size.height + proxy.safeAreaInsets.bottom)))
            .padding(.bottom, -proxy.safeAreaInsets.bottom)
        }
      }
    } else {
      content
    }
  }
}

package struct LibraryPhoneBar<Leading: View>: View {
  let state: LibraryScreenState
  let status: String?
  let downloads: AnyView?
  let leading: Leading
  @Environment(\.loopColors) private var colors
  package var body: some View {
    let selecting = state.selectionMode
    HStack(spacing: .zero) {
      if state.selectionMode {
        if state.input.addingToList != nil { leading }
        LibrarySelectionTopBar(state: state)
      } else {
        leading
        if let status {
          AppCoverButton(status, action: { state.callbacks.onRetrySource?() }) {
            AppStatusPill(status, tone: .neutral, collapsible: true)
          }
        }
        Spacer(minLength: .zero)
        if let downloads { downloads.modifier(ReadingAction()) }
        else { AppIconButton(.Download, label: "Downloads", action: state.callbacks.onDownloads).modifier(ReadingAction()) }
        menu.modifier(ReadingAction())
      }
    }
    .environment(\.loopOverReadingArt, false)
    .appContentColor(colors.onBackground)
    .padding(.horizontal, selecting ? LoopSelectionLayout.inset : AppLayout.gutter)
    .padding(.top, selecting ? .zero : AppLayout.tinyGap)
    .frame(minHeight: selecting ? LoopSelectionLayout.headerHeight : nil)
    .frame(maxWidth: .infinity, alignment: .leading)
  }

  private var menu: some View {
    LibraryTopBarMoreMenu(
      onImportFile: { state.callbacks.onImportFile?() },
      refresh: state.input.source == .LOCAL ? nil : state.refresh.action,
      browse: state.browseControls
    ) { state.startSelection() }
  }
}

private struct LibraryGridTiles: View {
  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  @Environment(\.libraryCoverGeneration) private var generation
  let state: LibraryScreenState
  let columns: Int
  let viewport: LibraryViewportTracker
  #if DEBUG
  @Environment(\.pileBody) private var bodyRan
  #endif
  var body: some View {
    #if DEBUG
    let _ = bodyRan?.record("grid")
    #endif
    let context = state.effectiveContext
    let leading = state.leadingCount
    let window = state.paging
    let revision = window?.revision ?? 0
    LazyVGrid(
      columns: Array(repeating: GridItem(.flexible(), spacing: AppLayout.gridGap, alignment: .top), count: columns),
      spacing: LoopReadingLayout.gridRowGap
    ) {
      ForEach(LibraryGridSlots(state: state), id: \.id) { slot in
        Group {
          if let item = slot.source.first {
            // Reset removes the old registry entry. Re-resolve the URL even
            // when the page itself stays put, then compare the resolved tile.
            let _ = generation
            LibraryGridCoverCard(
              model: .init(item: item, state: state, context: context),
              state: state, source: slot.source, index: slot.index
            ).equatable().modifier(GridCoverFocus(id: item.id))
          } else {
            LibraryGridPlaceholderCard()
          }
        }.id(slot.id).modifier(LibraryMeasure(index: leading + slot.index, viewport: viewport))
          .onAppear { window?.demand(slot.index) }
          .onLatest(of: revision) { _, _ in window?.demand(slot.index) }
      }
    }.scrollTargetLayout()
      .animation(reduceMotion ? nil : AppMotion.spatial, value: state.gridMove)
  }
}

/// A lazy collection gives ForEach item identities without allocating every unloaded placeholder.
private struct LibraryGridSlots: RandomAccessCollection {
  struct Element {
    let index: Int
    let source: ArraySlice<ReadableItem>
    let id: LibraryRowID
    init(index: Int, source: ArraySlice<ReadableItem> = []) {
      self.index = index
      self.source = source
      id = source.isEmpty ? .placeholder(index) : .tile(textKey(source[source.startIndex].id))
    }
  }
  let pages: [LibraryGridRootsPage]
  let pageSize: Int
  let items: [ReadableItem]
  let base: Int
  let endIndex: Int
  var startIndex: Int { 0 }
  @MainActor init(state: LibraryScreenState) {
    pages = state.paging?.pages ?? []
    pageSize = state.paging?.config.pageSize ?? 1
    items = state.paging == nil ? state.gridItems : []
    base = state.paging?.config.enablePlaceholders == false ? state.paging?.loadedStart ?? 0 : 0
    endIndex = state.itemCount
  }
  subscript(index: Int) -> Element {
    if items.indices.contains(index) { return .init(index: index, source: items[index...index]) }
    return .init(index: index, source: pages.gridSlot(at: base + index, pageSize: pageSize))
  }
}
