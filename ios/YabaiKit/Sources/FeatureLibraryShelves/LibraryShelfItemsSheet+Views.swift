import CoreModel
import FeatureLibrary
import Observation
import OSLog
import SwiftUI
import YabaiUI

private struct ShelfBrowserFrame: Equatable { let index: Int; let frame: CGRect }
private struct ShelfBrowserFrames: PreferenceKey {
  static let defaultValue: [ShelfBrowserFrame] = []
  static func reduce(value: inout [ShelfBrowserFrame], nextValue: () -> [ShelfBrowserFrame]) { value += nextValue() }
}
private struct ShelfBrowserMeasure: ViewModifier {
  let index: Int
  func body(content: Content) -> some View {
    content.background {
      GeometryReader { proxy in
        Rectangle().opacity(0).preference(key: ShelfBrowserFrames.self,
          value: [.init(index: index, frame: proxy.frame(in: .named("shelf-browser-content")))])
      }
    }
  }
}
public struct LibraryShelfItemsBrowser: View {
  @Environment(\.libraryCoverGeneration) private var generation
  @Environment(\.libraryMarqueesEnabled) private var marqueeEnabled
  let state: LibraryShelfItemsBrowserState
  @State private var scroll = ScrollPosition(edge: .top)
  @State private var frames: [ShelfBrowserFrame] = []
  @State private var offset: CGFloat = 0
  @State private var viewport: CGFloat = 0
  @State private var moving = false
  public init(state: LibraryShelfItemsBrowserState) { self.state = state }
  public var body: some View {
    AppBackground {
      GeometryReader { proxy in
        ScrollView {
          LazyVStack(alignment: .leading, spacing: AppLayout.gridGap) {
            ShelfBrowserHeader(state: state).padding(.horizontal, AppLayout.gutter)
              .modifier(ShelfBrowserMeasure(index: 0))
            if state.entries.isEmpty { ShelfBrowserEmptyState(state: state).padding(.horizontal, AppLayout.gutter) }
            else if state.showsList { ShelfBrowserList(state: state) }
            else { ShelfBrowserGrid(state: state, availableWidth: proxy.size.width - AppLayout.gutter * 2)
              .padding(.horizontal, AppLayout.gutter) }
          }.coordinateSpace(name: "shelf-browser-content")
            .padding(.top, AppLayout.contentTop)
            .padding(.bottom, AppLayout.contentBottom)
        }.scrollPosition($scroll)
          .onPreferenceChange(ShelfBrowserFrames.self) { frames = $0; report() }
          .onScrollGeometryChange(for: ShelfBrowserViewport.self) {
            .init(offset: $0.contentOffset.y + $0.contentInsets.top, height: $0.containerSize.height)
          } action: { _, value in offset = value.offset; viewport = value.height; report() }
          .onScrollPhaseChange { _, phase in moving = phase == .interacting || phase == .decelerating; report() }
          .onChange(of: state.scrollReset) { _, _ in
            Logger(subsystem: "com.example.unifiedreader", category: "library").debug("Shelf handling scroll to top")
            withTransaction(Transaction(animation: nil)) { scroll.scrollTo(edge: .top) }
          }
      }
    }.environment(\.libraryMarqueesEnabled, marqueeEnabled && state.marqueesEnabled)
      .modifier(LibraryShelfBrowserTopBar(state: state))
      .onAppear { state.opened() }
      .task(id: ShelfBrowserPrefetchPass(context: state.browseContextKey, generation: generation,
        entries: state.entries, indices: state.visibleIndices, scrolling: state.scrolling,
        direction: state.direction, variant: state.coverVariant)) {
        try? await state.prefetch.run(context: state.browseContextKey, generation: generation,
          entries: state.entries, request: .init(visibleItemIndices: state.visibleIndices,
            isScrollInProgress: state.scrolling, scrollDirection: state.direction),
          variant: state.coverVariant, key: state.prefetchKey, visible: state.onCoverVisible, sleep: state.sleep)
      }
      .onDisappear { state.dispose() }
      .appDialog(isPresented: Binding(get: { state.deleteImportedItem != nil }, set: { if !$0 { state.deleteImportedItem = nil } })) {
        if let item = state.deleteImportedItem {
          LibraryDeleteImportedItemDialog(item: item, onDismiss: { state.deleteImportedItem = nil },
                                          coverImageUrlProvider: state.coverURL) { item in
            state.onDeleteImported?(item); state.deleteImportedItem = nil
          }
        }
      }
  }
  private func report() {
    let top = max(0, offset - AppLayout.contentTop)
    let visible = frames.filter { $0.frame.maxY > top && $0.frame.minY < top + viewport }.map(\.index).sorted()
    state.reportViewport(indices: visible, offset: offset, scrolling: moving)
  }
}
public struct ShelfBrowserHeader: View {
  let state: LibraryShelfItemsBrowserState
  public init(state: LibraryShelfItemsBrowserState) { self.state = state }
  public var body: some View {
    VStack(alignment: .leading, spacing: AppLayout.gridGap) {
      ScrollView(.horizontal) {
        ShelfBrowserTabs(state: state)
      }.scrollIndicators(.hidden)
      AppSearchField(query: Binding(get: { state.search.query }, set: state.setSearchQuery),
        placeholder: "Title or author", contentDescription: state.search.placeholder)
      HStack {
        Text("\(state.kind.title) · \(state.entries.count)")
          .loopText(LoopType.section).accessibilityAddTraits(.isHeader)
        Spacer(minLength: AppLayout.headingGap)
        if state.usesOptionsSheet {
          AppTextButton(state.options.label, action: state.options.open)
        }
      }
    }
  }
}
struct ShelfBrowserTabs: View {
  let state: LibraryShelfItemsBrowserState
  var body: some View {
    HStack(spacing: AppLayout.inset) {
        ForEach(state.tabs, id: \.0) { kind, count in
          LoopViewTab(kind.title, selected: kind == state.kind) {
            // Valid progress inputs are guaranteed by the coherent shelf snapshot.
            try? state.selectKind(kind)
          }.accessibilityValue(Text(appCount(Int32(clamping: count))))
        }
    }
  }
}
struct ShelfBrowserGrid: View {
  @Environment(\.dynamicTypeSize) private var type
  @Environment(\.displayScale) private var displayScale
  let state: LibraryShelfItemsBrowserState
  var availableWidth: CGFloat? = nil

  private var columns: [GridItem] {
    let density = LibraryCoverSize.of(gridCellSizeDp: state.gridCellSizeDp)
    let minimum = density.layoutCellSize(largeText: type.isAccessibilitySize)
    guard let availableWidth, let metrics = try? libraryGridColumns(
      availableWidth: Float(max(.zero, availableWidth)), metrics: .init(cellSizeDp: minimum),
      pixelsPerPoint: Float(displayScale))
    else { return [GridItem(.adaptive(minimum: CGFloat(minimum)), spacing: AppLayout.gridGap, alignment: .top)] }
    return Array(repeating: GridItem(.flexible(), spacing: AppLayout.gridGap, alignment: .top), count: metrics.count)
  }

  var body: some View {
    LazyVGrid(columns: columns,
              spacing: LoopReadingLayout.gridRowGap) {
      ForEach(Array(state.entries.enumerated()), id: \.element.item.id) { index, entry in
        ShelfBrowserGridCard(entry: entry, state: state)
          .modifier(ShelfBrowserMeasure(index: index + ShelfBrowserLeadingRows))
          .modifier(ShelfSwitchEntrance(switchedAt: state.switchedAtMillis, now: state.uptimeMillis()))
          .id("\(state.kind.rawValue):\(entry.item.id)")
      }
    }
  }
}
struct ShelfBrowserList: View {
  let state: LibraryShelfItemsBrowserState
  var body: some View {
    LazyVStack(spacing: AppLayout.actionGap) {
      ForEach(Array(state.entries.enumerated()), id: \.element.item.id) { index, entry in
        ShelfListRow(item: entry.item, title: entry.title, supportingText: entry.supportingText,
          trailingText: entry.trailingText, coverImageUrlProvider: state.coverURL, onCoverVisible: state.onCoverVisible,
          progressFraction: entry.progressFraction, isDownloaded: state.actionContext.isDownloaded(item: entry.item),
          isRead: entry.isRead, notifyCoverVisibleOnCompose: false, contextActions: state.contextActions(for: entry.item)) {
            state.onItemSelected(entry.item)
          }
          .modifier(ShelfBrowserMeasure(index: index + ShelfBrowserLeadingRows))
          .modifier(ShelfSwitchEntrance(switchedAt: state.switchedAtMillis, now: state.uptimeMillis()))
          .id("\(state.kind.rawValue):\(entry.item.id)")
      }
    }
  }
}
struct ShelfBrowserGridCard: View {
  let entry: LibraryShelfBrowserEntry
  let state: LibraryShelfItemsBrowserState
  var body: some View {
    let size = LibraryCoverSize.of(gridCellSizeDp: state.gridCellSizeDp)
    let duplicate = textEquals(entry.supportingText, entry.title) || textEquals(entry.supportingText, entry.trailingText)
    let byline = size.showsTitle && !duplicate ? entry.supportingText : nil
    let reading = state.kind == .ContinueReading && entry.trailingText.hasSuffix("%")
    let status = reading ? entry.trailingText + " read" : entry.trailingText
    LibraryCoverActionCard(item: entry.item, title: entry.title, coverImageUrlProvider: state.coverURL,
      imageVariant: state.coverVariant, isDownloaded: state.actionContext.isDownloaded(item: entry.item), isRead: entry.isRead,
      outOfReach: state.actionContext.isOutOfReach(item: entry.item),
      showTitle: size.showsTitle, supportingText: byline,
      trailingText: status, reserveTrailingLine: true, gridSize: size, progress: entry.progressFraction,
      contextActions: state.contextActions(for: entry.item)) { state.onItemSelected(entry.item) }
  }
}
private struct ShelfBrowserEmptyState: View {
  let state: LibraryShelfItemsBrowserState
  var body: some View {
    AppEmptyState(state.emptyTitle, body: state.emptyBody) {
      AppEmptyStateBooks()
    } actions: {
      if state.search.consumesBack { AppTonalButton("Clear search") { state.setSearchQuery("") } }
      else { AppButton("Back to library", action: state.back) }
    }
  }
}
@MainActor @Observable final class ShelfSwitchEntranceState {
  private(set) var offset: CGFloat
  init(switchedAt: Int64?, now: Int64) {
    offset = switchedAt.map { now >= $0 && now - $0 < 300 } == true ? AppLayout.controlInset : 0
  }
  func enter() { offset = 0 }
}
private struct ShelfSwitchEntrance: ViewModifier {
  @Environment(\.accessibilityReduceMotion) private var reduced
  @State private var state: ShelfSwitchEntranceState
  init(switchedAt: Int64?, now: Int64) { _state = State(initialValue: .init(switchedAt: switchedAt, now: now)) }
  func body(content: Content) -> some View {
    content.offset(x: reduced ? 0 : state.offset)
      .transition(reduced ? .identity : .opacity.animation(AppMotion.effects))
      .task { withAnimation(reduced ? nil : AppMotion.spatial) { state.enter() } }
  }
}
private struct ShelfBrowserViewport: Equatable { let offset: CGFloat; let height: CGFloat }
private struct ShelfBrowserPrefetchPass: Hashable {
  let context: String; let generation: Int64; let entries: [LibraryShelfBrowserEntry]
  let indices: [Int]; let scrolling: Bool; let direction: ShelfBrowserCoverPrefetchScrollDirection
  let variant: LibraryCoverImageVariant
}
