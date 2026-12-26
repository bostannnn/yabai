import CoreModel
import OSLog
import SwiftUI
import YabaiUI

extension EnvironmentValues {
  @Entry package var libraryDockHeight: CGFloat = 0
}

/// Library controls fill the phone slots by default; hosts may replace any slot.
@MainActor public struct LibraryScreenSlots {
  public var homeShelves = false
  public var topContent: ((LibraryGridMetrics) -> AnyView)?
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
  case header, top, heading, filters, tags, empty
  case tile([UInt16])
  case placeholder(Int)
}
public struct LibraryScreen: View {
  @Environment(\.libraryDockHeight) private var dockHeight
  @Environment(\.libraryTagSorting) private var tagSorting
  @Environment(\.libraryMarqueesEnabled) private var marqueeEnabled
  @Environment(\.libraryFrontScreen) private var frontScreen
  @Environment(\.displayScale) private var scale
  let state: LibraryScreenState
  let slots: LibraryScreenSlots
  let contentTopInset: CGFloat
  @State private var viewport = LibraryViewportTracker()
  @Environment(\.loopColors) private var colors
  @Environment(\.dynamicTypeSize) private var type
  @Environment(\.readingShelfToggle) private var headerToggle
  private var shelvesHidden: Bool { headerToggle?.wrappedValue ?? state.shelvesHidden }
  public init(
    state: LibraryScreenState, slots: LibraryScreenSlots = .init(), contentTopInset: CGFloat = 0
  ) {
    self.state = state
    self.slots = slots
    self.contentTopInset = contentTopInset
  }
  public var body: some View {
    GeometryReader { proxy in
      let docked = state.saved.isFilterSheetOpen && slots.dockedPanel != nil
        && proxy.size.width >= 840 && type < .xxxLarge
      let pane = slots.homeShelves && state.input.hasTopContent && !shelvesHidden && !state.selectionMode
        ? LoopReadingLayout.paneWidth(proxy.size, largeType: type >= .xxxLarge) : nil
      // On Parallel the filters occupy the reading pane. Keep both the shelf scroll
      // position and the catalog's column geometry while the filters are open.
      let reservedWidth = pane ?? (docked ? 360 : 0)
      let density = LibraryCoverSize.of(gridCellSizeDp: state.input.gridCellSizeDp)
      let columns =
        (try? libraryGridColumns(
          availableWidth: Float(proxy.size.width - reservedWidth - AppLayout.gutter * 2),
          metrics: .init(cellSizeDp: density.layoutCellSize(largeText: type.isAccessibilitySize)),
          pixelsPerPoint: Float(scale)))
        ?? .init(count: 1, cellWidth: 0)
      HStack(alignment: .top, spacing: .zero) {
        if let pane, let top = slots.topContent {
          ScrollView {
            top(.init(cellSizeDp: LibraryCoverSize.Small.cellSizeDp))
              .padding(.horizontal, AppLayout.gutter)
              .padding(.top, contentTopInset + AppLayout.contentTop)
              .padding(.bottom, AppLayout.contentBottom)
          }.frame(width: pane).environment(\.loopReadingPane, true)
            .opacity(docked ? 0 : 1)
            .allowsHitTesting(!docked)
            .accessibilityHidden(docked)
            .overlay {
              if docked { slots.dockedPanel?(state) }
            }
            .overlay(alignment: .trailing) {
              if !docked { Rectangle().fill(colors.hair).frame(width: AppLayout.hairline).accessibilityHidden(true) }
            }
        }
        let railVisible = state.railVisible
        scrollContent(columns: columns.count, beside: pane != nil)
          .onChange(of: columns.count, initial: true) { state.setGridColumns(columns.count) }
          .overlay(alignment: .trailing) {
            if railVisible { LibraryRail(state: state, letters: state.letters) }
          }
          .overlay(alignment: .bottomTrailing) {
            LibraryBackToTop(state: state, railVisible: railVisible)
              .padding(.bottom, dockHeight)
          }
        if docked && pane == nil { slots.dockedPanel?(state).frame(width: reservedWidth) }
      }.overlay { if !docked && state.saved.isFilterSheetOpen { slots.filterSheet?(state) } }
    }
    .safeAreaInset(edge: .bottom, spacing: .zero) {
      LibraryPagingNotice(state: state)
    }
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
    .task(id: state.paging.map(ObjectIdentifier.init)) { [paging = state.paging] in
      try? await paging?.observe()
    }
    .task(
      id: AlphabetTaskKey(
        context: textKey(state.input.browseContextKey), window: state.paging.map(ObjectIdentifier.init),
        sort: state.input.sortMode, reversed: state.input.sortReversed)
    ) {
      try? await state.observeAlphabet()
    }
    .task(
      id: SuggestionTaskKey(
        revision: state.revision, sorting: tagSorting.sortingFor(source: state.input.source))
    ) {
      try? await state.updateSuggestions(
        sorting: tagSorting.sortingFor(source: state.input.source) ?? .init())
    }
    .background { LibraryWindowTasks(state: state) }
    .onDisappear {
      viewport.detach(state)
      state.dispose()
    }
  }
  @ViewBuilder private func scrollContent(columns: Int, beside: Bool) -> some View {
    if state.refresh.canPullToRefresh {
      grid(columns: columns, beside: beside).refreshable { await state.refresh.pull() }
    } else {
      grid(columns: columns, beside: beside)
    }
  }
  private func grid(columns: Int, beside: Bool) -> some View {
    ScrollView {
      LazyVStack(alignment: .leading, spacing: AppLayout.gridGap) {
        if let header = state.input.header {
          LibraryHeaderBlock(header: header) { height in
            viewport.headerTitleHeight = height
            viewport.schedule(state, inset: contentTopInset, scale: scale)
          }.id(LibraryRowID.header).modifier(measure(0))
        }
        // A collapsed LazyVStack child is still a scroll target and consumes a gap.
        let showTop = !slots.homeShelves || (!shelvesHidden && !beside)
        let inlineToggle = slots.homeShelves && headerToggle == nil
        if state.input.hasTopContent, !state.selectionMode, let top = slots.topContent, showTop || inlineToggle {
          VStack(alignment: .leading, spacing: AppLayout.headingGap) {
            if showTop {
              top(.init(cellSizeDp: LibraryCoverSize.Small.cellSizeDp))
            }
            if inlineToggle {
              @Bindable var screen = state
              LoopShelfToggle(hidden: $screen.shelvesHidden)
            }
          }.id(LibraryRowID.top).modifier(measure(state.input.header == nil ? 0 : 1))
        }
        if !slots.homeShelves || !state.showsSelectionGridOnly {
          VStack(alignment: .leading, spacing: AppLayout.headingGap) {
            HStack {
              libraryHeadingContent(state.gridHeading(), actions: slots.headingActions?(state)) {
                state.callbacks.onFilterStateChanged($0)
              }.appDynamicType()
            }
            if state.appliedFilterCount > 0 { slots.appliedFilters?(state).id(LibraryRowID.filters) }
            if !state.tagSuggestions.isEmpty { slots.searchTagStrip?(state).id(LibraryRowID.tags) }
          }.padding(.bottom, LibrarySeriesStackRaise).id(LibraryRowID.heading).modifier(
            measure(state.leadingCount - 1))
        }
        if state.itemCount == 0 {
          emptyGridContent(columns: columns)
            .id(LibraryRowID.empty).modifier(measure(state.leadingCount))
        } else {
          LibraryGridTiles(state: state, columns: columns, viewport: viewport)
        }
      }.scrollTargetLayout().coordinateSpace(name: "library-content")
        // Clear both floating controls without making the last card a dead target.
        .padding(.bottom, AppLayout.contentBottom + dockHeight + (state.backToTopVisible
          ? AppLayout.iconTouchSize + AppLayout.gridGap + AppLayout.smallGap : .zero))
    }
    // Insets belong to the viewport. A restored scroll target must not
    // absorb the lazy stack's leading and top padding on tab re-entry.
    .contentMargins(.horizontal, AppLayout.gutter, for: .scrollContent)
    .contentMargins(.top, contentTopInset + AppLayout.contentTop, for: .scrollContent)
    .modifier(LibraryScrollTracking(state: state, viewport: viewport, contentTopInset: contentTopInset))
  }
  private func measure(_ index: Int) -> LibraryMeasure { .init(index: index, viewport: viewport) }
}

private struct LibraryScrollTracking: ViewModifier {
  @Environment(\.libraryScrollHidesDock) private var hiddenDock
  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  @Environment(\.displayScale) private var scale
  let state: LibraryScreenState
  let viewport: LibraryViewportTracker
  let contentTopInset: CGFloat
  @State private var scroll = ScrollPosition(idType: LibraryRowID.self)

  func body(content: Content) -> some View {
    let viewportID = state.viewportID
    content.scrollPosition($scroll)
      .onAppear { viewport.attach(state, inset: contentTopInset, scale: scale) }
      .onChange(of: viewportID) {
        viewport.dockTravel.begin(at: nil)
        hiddenDock?.wrappedValue = false
        viewport.attach(state, inset: contentTopInset, scale: scale)
      }
      .onDisappear {
        viewport.dockTravel.begin(at: nil)
        hiddenDock?.wrappedValue = false
        viewport.detach(state)
      }
      .onScrollGeometryChange(for: LibraryViewport.self) { geometry in
        .init(
          id: viewportID,
          offset: geometry.contentOffset.y + geometry.contentInsets.top,
          height: geometry.containerSize.height)
      } action: { _, value in
        guard value.id == state.viewportID else { return }
        viewport.pendingDock = hiddenDock
        viewport.geometry = value
        viewport.schedule(state, inset: contentTopInset, scale: scale)
      }
      .onScrollPhaseChange { old, phase in
        if phase == .tracking || (phase == .interacting && old != .tracking) {
          viewport.dockTravel.begin(at: viewport.geometry?.offset)
        } else if phase != .interacting {
          viewport.dockTravel.begin(at: nil)
        }
        viewport.moving = phase == .interacting || phase == .decelerating
        viewport.schedule(state, inset: contentTopInset, scale: scale)
      }
      .onChange(of: state.scrollCommand) { _, command in if let command { execute(command) } }
      .onChange(of: state.selectionMode) { _, selecting in
        // Selecting takes the shelf away. A scroll still resting on it, such as the jump to the
        // results of a filter, has no row left to hold and would end anywhere in the grid.
        if selecting, state.input.header == nil, state.input.hasTopContent,
          state.scrollPosition.index < state.leadingCount { restAtTop() }
      }
  }
  private func restAtTop() {
    viewport.pendingRestore = nil
    withTransaction(Transaction(animation: nil)) { scroll.scrollTo(edge: .top) }
  }
  private func rowID(_ index: Int) -> LibraryRowID {
    if index == 0 && state.input.header != nil { return .header }
    if state.input.hasTopContent && index == (state.input.header == nil ? 0 : 1) { return .top }
    if index < state.leadingCount { return .heading }
    if let item = state.item(at: index - state.leadingCount) { return .tile(textKey(item.id)) }
    return .placeholder(index - state.leadingCount)
  }
  private func execute(_ command: LibraryScrollCommand) {
    if command.targetsTopEdge || (state.shelvesHidden && command.position == .init()) {
      // The first row starts below the content padding. Target the actual scroll edge.
      Logger(subsystem: "com.example.unifiedreader", category: "library").debug("Library handling scroll to top")
      restAtTop()
      return
    }
    viewport.pendingRestore = (command.position, rowID(command.position.index), $scroll)
    if command.animated && !reduceMotion {
      withAnimation(AppMotion.spatial) {
        scroll.scrollTo(id: rowID(command.position.index), anchor: .top)
      }
    } else {
      scroll.scrollTo(id: rowID(command.position.index), anchor: .top)
    }
    viewport.finishRestore()
  }
}

private struct LibraryRail: View {
  let state: LibraryScreenState
  let letters: [String]
  var body: some View {
    AlphabetNavigationRail(
      sections: letters, activeSection: state.activeLetter, onSectionSelected: state.jump
    ).padding(.trailing, AppLayout.smallGap)
  }
}

private struct LibraryBackToTop: View {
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
  let state: LibraryScreenState
  var body: some View {
    LibraryPrefetchTask(state: state)
      .task(
        id: BadgeTaskKey(
          revision: state.revision,
          pagingRevision: state.paging?.revision ?? 0)
      ) {
        try? await state.badges.resolve(
          items: state.renderedItems,
          needed: state.input.windowBadgesNeeded
            && (state.paging != nil || state.input.resolveWindowBadgesForVisibleItems),
          resolver: state.badgeResolver)
      }
      .task(
        id: RestoreTaskKey(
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
    Rectangle().opacity(0).allowsHitTesting(false).accessibilityHidden(true)
      .task(
        id: PrefetchTaskKey(
          scrolling: state.scrolling, generation: generation,
          revision: state.revision, pagingRevision: state.paging?.revision ?? 0)
      ) {
        try? await state.observePrefetch(generation: generation)
      }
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
  let state: LibraryScreenState
  let status: String?
  let downloads: AnyView?
  let leading: Leading
  private var hidden: Binding<Bool> {
    Binding(get: { state.shelvesHidden }, set: { state.shelvesHidden = $0 })
  }
  public init(
    state: LibraryScreenState, connectionStatus: String? = nil, downloads: AnyView? = nil, @ViewBuilder leading: () -> Leading
  ) {
    self.state = state
    self.downloads = downloads
    status = connectionStatus
    self.leading = leading()
  }
  public func body(content: Content) -> some View {
    let toggle = state.input.hasTopContent && !state.selectionMode
    content.environment(\.readingShelfToggle, toggle ? hidden : nil)
      .modifier(ReadingHeaderBar(selecting: state.selectionMode) {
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
        if toggle {
          AppIconButton(state.shelvesHidden ? .ShowShelves : .HideShelves,
            label: state.shelvesHidden ? "Show shelves" : "Hide shelves", action: { state.shelvesHidden.toggle() })
            .modifier(ReadingAction(shelf: true, active: state.shelvesHidden))
        }
        if let downloads { downloads.modifier(ReadingAction()) }
        else { AppIconButton(.Download, label: "Downloads", action: state.callbacks.onDownloads).modifier(ReadingAction()) }
        menu.modifier(ReadingAction())
      }
    })
  }
  private var menu: some View {
    LibraryTopBarMoreMenu(
      onImportFile: { state.callbacks.onImportFile?() },
      refresh: state.input.source == .LOCAL ? nil : state.refresh.action,
      shelvesHidden: state.input.hasTopContent ? hidden : nil,
      browse: state.browseControls
    ) { state.startSelection() }
  }
}

private struct LibraryGridTiles: View {
  @Environment(\.libraryCoverGeneration) private var generation
  let state: LibraryScreenState
  let columns: Int
  let viewport: LibraryViewportTracker
  var body: some View {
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
          .onChange(of: revision) { _, _ in window?.demand(slot.index) }
      }
    }.scrollTargetLayout()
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
  let items: [ReadableItem]
  let base: Int
  let endIndex: Int
  var startIndex: Int { 0 }
  @MainActor init(state: LibraryScreenState) {
    pages = state.paging?.pages ?? []
    items = state.paging == nil ? state.input.items : []
    base = state.paging?.config.enablePlaceholders == false ? state.paging?.loadedStart ?? 0 : 0
    endIndex = state.itemCount
  }
  subscript(index: Int) -> Element {
    if items.indices.contains(index) { return .init(index: index, source: items[index...index]) }
    let absolute = base + index
    for page in pages
    where absolute >= page.itemsBefore && absolute < page.itemsBefore + page.data.count {
      let row = absolute - page.itemsBefore
      return .init(index: index, source: page.data[row...row])
    }
    return .init(index: index)
  }
}
