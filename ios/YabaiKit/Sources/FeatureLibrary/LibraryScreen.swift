import CoreModel
import OSLog
import SwiftUI
import YabaiUI

/// Library controls fill the phone slots by default; hosts may replace any slot.
@MainActor public struct LibraryScreenSlots {
  public var topContent: ((LibraryGridMetrics) -> AnyView)?
  public var headingActions: ((LibraryScreenState) -> AnyView)?
  public var appliedFilters: ((LibraryScreenState) -> AnyView)?
  public var searchTagStrip: ((LibraryScreenState) -> AnyView)?
  public var filterSheet: ((LibraryScreenState) -> AnyView)?
  public var dockedPanel: ((LibraryScreenState) -> AnyView)?
  public init() {
    headingActions = { AnyView(LibraryFilterRow(state: $0)) }
    appliedFilters = { AnyView(LibraryAppliedFiltersRow(state: $0)) }
    searchTagStrip = { state in AnyView(LibrarySearchTagStrip(suggestions: state.tagSuggestions, onFilterByTag: { state.callbacks.onFilterByTag?($0) })) }
    filterSheet = { AnyView(LibraryFilterSheetHost(screen: $0)) }
  }
}
private enum LibraryRowID: Hashable {
  case header, top, heading, filters, tags, empty
  case tile([UInt16])
  case placeholder(Int)
}
private struct LibraryRowFrame: Equatable {
  let index: Int
  let frame: CGRect
}
private struct LibraryFrames: PreferenceKey {
  static let defaultValue: [LibraryRowFrame] = []
  static func reduce(value: inout [LibraryRowFrame], nextValue: () -> [LibraryRowFrame]) {
    value += nextValue()
  }
}
public struct LibraryScreen: View {
  @Environment(\.libraryTagSorting) private var tagSorting
  @Environment(\.libraryMarqueesEnabled) private var marqueeEnabled
  @Environment(\.libraryFrontScreen) private var frontScreen
  @Environment(\.displayScale) private var scale
  let state: LibraryScreenState
  let slots: LibraryScreenSlots
  let contentTopInset: CGFloat
  @State private var viewport = LibraryViewportTracker()
  public init(
    state: LibraryScreenState, slots: LibraryScreenSlots = .init(), contentTopInset: CGFloat = 0
  ) {
    self.state = state
    self.slots = slots
    self.contentTopInset = contentTopInset
  }
  public var body: some View {
    GeometryReader { proxy in
      let columns =
        (try? libraryGridColumns(
          availableWidth: Float(proxy.size.width - AppLayout.gutter * 2),
          metrics: .init(cellSizeDp: state.input.gridCellSizeDp), pixelsPerPoint: Float(scale)))
        ?? .init(count: 1, cellWidth: 0)
      let railVisible = state.railVisible
      scrollContent(columns: columns.count)
        .overlay(alignment: .trailing) {
          if railVisible { LibraryRail(state: state, letters: state.letters) }
        }
        .overlay(alignment: .bottomTrailing) {
          LibraryBackToTop(state: state, columns: columns.count, railVisible: railVisible)
        }
    }
    .environment(\.libraryMarqueesEnabled, marqueeEnabled
      && (frontScreen == nil || frontScreen == ObjectIdentifier(state))
      && !state.saved.isFilterSheetOpen && !state.sortSheetOpen && state.deleteImportedItem == nil)
    .overlay { if state.saved.isFilterSheetOpen { slots.filterSheet?(state) } }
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
        sort: state.input.sortMode)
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
    .onDisappear { state.dispose() }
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
        if let header = state.input.header {
          LibraryHeaderBlock(header: header) { height in
            viewport.headerTitleHeight = height
            viewport.report(state, inset: contentTopInset, scale: scale)
          }.id(LibraryRowID.header).modifier(measure(0))
        }
        if state.input.hasTopContent, let top = slots.topContent {
          top(.init(cellSizeDp: LibraryCoverSize.Small.cellSizeDp)).id(LibraryRowID.top).modifier(
            measure(state.input.header == nil ? 0 : 1))
        }
        VStack(alignment: .leading, spacing: AppLayout.headingGap) {
          HStack {
            if let heading = state.gridHeading() {
              AppSectionHeading(heading.title, count: heading.count)
            }
            Spacer(minLength: .zero)
            slots.headingActions?(state)
          }
          if state.appliedFilterCount > 0 { slots.appliedFilters?(state).id(LibraryRowID.filters) }
          if !state.tagSuggestions.isEmpty { slots.searchTagStrip?(state).id(LibraryRowID.tags) }
        }.padding(.bottom, LibrarySeriesStackRaise).id(LibraryRowID.heading).modifier(
          measure(state.leadingCount - 1))
        if state.itemCount == 0 {
          emptyGridContent(columns: columns)
            .id(LibraryRowID.empty).modifier(measure(state.leadingCount))
        } else {
          LibraryGridTiles(state: state, columns: columns)
        }
      }.scrollTargetLayout().coordinateSpace(name: "library-content")
        .padding(.horizontal, AppLayout.gutter).padding(
          .top, contentTopInset + AppLayout.contentTop
        ).padding(.bottom, AppLayout.contentBottom)
    }.modifier(LibraryScrollTracking(state: state, viewport: viewport, contentTopInset: contentTopInset))
  }
  /// The screen's empty/loading branch, also rendered by the owner-level instrumentation port.
  @ViewBuilder func emptyGridContent(columns: Int) -> some View {
    if state.loading {
      LoadingLibraryState(columns: columns)
    } else {
      LibraryEmptyState(
        source: state.input.source, searchActive: !trimmed(state.input.searchQuery).isEmpty,
        filtersActive: !state.input.filters.isEmpty,
        sourceUnreachable: state.input.sourceUnreachable,
        sourceNotConnected: state.input.sourceNotConnected, callbacks: state.callbacks)
    }
  }
  private func measure(_ index: Int) -> LibraryMeasure { .init(index: index) }
}

/// Geometry is input to callbacks only. No SwiftUI view subscribes to this buffer.
@MainActor private final class LibraryViewportTracker {
  var frames: [LibraryRowFrame] = []
  var headerTitleHeight: CGFloat = 0
  var offset: CGFloat = 0
  var height: CGFloat = 0
  var moving = false

  func report(_ state: LibraryScreenState, inset contentTopInset: CGFloat, scale: CGFloat) {
    let top = max(0, offset - contentTopInset - AppLayout.contentTop)
    let visible = frames.filter { $0.frame.maxY > top && $0.frame.minY < top + height }.sorted {
      $0.index < $1.index
    }
    guard let first = visible.first else { return }
    state.reportViewport(
      position: .init(
        index: first.index, offset: max(0, Int(((top - first.frame.minY) * scale).rounded()))),
      visible: visible.map(\.index), scrolling: moving,
      headerTitleVisible: frames.first(where: { $0.index == 0 }).map { $0.frame.minY + headerTitleHeight > top })
  }
}

private struct LibraryScrollTracking: ViewModifier {
  @Environment(\.displayScale) private var scale
  let state: LibraryScreenState
  let viewport: LibraryViewportTracker
  let contentTopInset: CGFloat
  @State private var scroll = ScrollPosition(idType: LibraryRowID.self)
  @State private var pendingNativeRestore: LibraryScrollPosition?

  func body(content: Content) -> some View {
    content.scrollPosition($scroll)
      .onPreferenceChange(LibraryFrames.self) { value in
        viewport.frames = value
        viewport.report(state, inset: contentTopInset, scale: scale)
        finishRestore()
      }
      .onScrollGeometryChange(for: LibraryViewport.self) { geometry in
        .init(
          offset: geometry.contentOffset.y + geometry.contentInsets.top,
          height: geometry.containerSize.height)
      } action: { _, value in
        viewport.offset = value.offset
        viewport.height = value.height
        viewport.report(state, inset: contentTopInset, scale: scale)
      }
      .onScrollPhaseChange { _, phase in
        viewport.moving = phase == .interacting || phase == .decelerating
        viewport.report(state, inset: contentTopInset, scale: scale)
      }
      .onChange(of: state.scrollCommand) { _, command in if let command { execute(command) } }
  }
  private func rowID(_ index: Int) -> LibraryRowID {
    if index == 0 && state.input.header != nil { return .header }
    if state.input.hasTopContent && index == (state.input.header == nil ? 0 : 1) { return .top }
    if index < state.leadingCount { return .heading }
    if let item = state.item(at: index - state.leadingCount) { return .tile(textKey(item.id)) }
    return .placeholder(index - state.leadingCount)
  }
  private func execute(_ command: LibraryScrollCommand) {
    if command.targetsTopEdge {
      // The first row starts below the content padding. Target the actual scroll edge.
      pendingNativeRestore = nil
      Logger(subsystem: "com.example.unifiedreader", category: "library").debug("Library handling scroll to top")
      withTransaction(Transaction(animation: nil)) { scroll.scrollTo(edge: .top) }
      return
    }
    pendingNativeRestore = command.position
    if command.animated {
      withAnimation(AppMotion.spatial) {
        scroll.scrollTo(id: rowID(command.position.index), anchor: .top)
      }
    } else {
      scroll.scrollTo(id: rowID(command.position.index), anchor: .top)
    }
    finishRestore()
  }
  private func finishRestore() {
    guard let pending = pendingNativeRestore,
      let frame = viewport.frames.first(where: { $0.index == pending.index })
    else { return }
    pendingNativeRestore = nil
    if pending.offset != 0 {
      scroll.scrollTo(
        y: frame.frame.minY + CGFloat(pending.offset) / max(1, scale) + contentTopInset
          + AppLayout.contentTop)
    }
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
  let columns: Int
  let railVisible: Bool
  var body: some View {
    if shouldShowLibraryBackToTop(
      firstVisibleItemIndex: state.scrollPosition.index,
      firstVisibleItemScrollOffset: state.scrollPosition.offset,
      leadingContentItemCount: state.leadingCount, columnCount: columns)
    {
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
          indices: state.visibleIndices, scrolling: state.scrolling, forward: state.scrollingForward,
          generation: generation,
          revision: state.revision, pagingRevision: state.paging?.revision ?? 0)
      ) {
        let visible = state.visibleIndices.compactMap { index -> ReadableItem? in
          state.item(at: index - state.leadingCount)
        }
        try? await state.prefetch.run(
          context: state.input.browseContextKey, generation: generation,
          items: visible.map(Optional.some),
          visibleIndices: Array(visible.indices), leadingCount: 0,
          variant: libraryGridCoverImageVariant(gridCellSizeDp: state.input.gridCellSizeDp),
          scrolling: state.scrolling, forward: state.scrollingForward,
          limit: state.input.gridCellSizeDp <= 140 ? 2 : 4,
          key: state.prefetchKey, visible: state.onCoverVisible)
      }
  }
}
private struct LibraryMeasure: ViewModifier {
  let index: Int
  func body(content: Content) -> some View {
    content.background {
      GeometryReader { geometry in
        Rectangle().opacity(0).preference(
          key: LibraryFrames.self,
          value: [.init(index: index, frame: geometry.frame(in: .named("library-content")))])
      }
    }
  }
}
private struct LibraryViewport: Equatable {
  let offset: CGFloat
  let height: CGFloat
}
private struct AlphabetTaskKey: Hashable {
  let context: [UInt16]
  let window: ObjectIdentifier?
  let sort: LibrarySortMode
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
  let indices: [Int]
  let scrolling: Bool
  let forward: Bool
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
  public init(
    state: LibraryScreenState, connectionStatus: String? = nil, downloads: AnyView? = nil, @ViewBuilder leading: () -> Leading
  ) {
    self.state = state
    self.downloads = downloads
    status = connectionStatus
    self.leading = leading()
  }
  public func body(content: Content) -> some View {
    content.appTopBar(
      surfaceVisible: state.scrolled,
      containerColor: state.selectionMode ? .surfaceSelected : nil
    ) {
      if state.selectionMode {
        LibrarySelectionTopBar(state: state)
      } else {
        leading
        if let status {
          AppCoverButton(status, action: { state.callbacks.onRetrySource?() }) {
            AppStatusPill(status, tone: .neutral)
          }
        }
      }
    } actions: {
      if !state.selectionMode {
        if let downloads { downloads }
        else { AppIconButton(.Download, label: "Downloads", action: state.callbacks.onDownloads) }
        LibraryTopBarMoreMenu(
          onImportFile: { state.callbacks.onImportFile?() },
          refresh: state.input.source == .LOCAL ? nil : state.refresh.action
        ) { state.startSelection() }
      }
    }
  }
}

private struct LibraryGridTiles: View {
  @Environment(\.libraryCoverGeneration) private var generation
  let state: LibraryScreenState
  let columns: Int
  var body: some View {
    let context = state.effectiveContext
    let leading = state.leadingCount
    let window = state.paging
    let revision = window?.revision ?? 0
    LazyVGrid(
      columns: Array(repeating: GridItem(.flexible(), spacing: AppLayout.gridGap), count: columns),
      spacing: AppLayout.gridGap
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
            ).equatable()
          } else {
            LibraryGridPlaceholderCard()
          }
        }.id(slot.id).modifier(LibraryMeasure(index: leading + slot.index))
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
