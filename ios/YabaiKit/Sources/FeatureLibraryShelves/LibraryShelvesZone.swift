import CoreModel
import FeatureLibrary
import Observation
import SwiftUI
import YabaiUI

public struct LibraryShelvesSavedState: Codable, Equatable, Sendable {
  public var selectedTabName: String
  public init(selectedTabName: String = "InProgress") { self.selectedTabName = selectedTabName }
}
@MainActor @Observable public final class LibraryShelvesZoneState {
  public private(set) var shelves: LibraryShelvesState
  public private(set) var browseContextKey: String
  public package(set) var saved: LibraryShelvesSavedState
  public private(set) var actionContext: LibraryItemActionContext
  // Keep the leading jacket, not its pixel offset, so a size change can reflow
  // the strip without losing position. The three tabs share no scroll state.
  private var leadingJackets: [LibraryShelfTab: [UInt16]] = [:]

  func leadingJacket(for tab: LibraryShelfTab) -> [UInt16]? {
    guard selectedTab == tab, let id = leadingJackets[tab],
          strip.contains(where: { $0.id == id }) else { return nil }
    return id
  }
  func rememberLeadingJacket(_ id: [UInt16]?, for tab: LibraryShelfTab) {
    // SwiftUI can clear the outgoing tab's position while removing its view.
    guard let id, selectedTab == tab, leadingJackets[tab] != id else { return }
    leadingJackets[tab] = id
  }

  public let prefetch = LibraryShelvesPreviewCoverPrefetcher()
  @ObservationIgnored public var onItemSelected: (ReadableItem) -> Void
  @ObservationIgnored package var canSelectItem: ((ReadableItem) -> Bool)?
  @ObservationIgnored public var onSelectItem: ((ReadableItem) -> Void)?
  @ObservationIgnored public var onDeleteImportedItem: ((ReadableItem) -> Void)?
  public var deleteImportedItem: ReadableItem?
  @ObservationIgnored public var onBrowseShelf: (LibraryShelfBrowserKind) -> Void
  public init(
    browseContextKey: String = "library-shelves", state: LibraryShelvesState,
    saved: LibraryShelvesSavedState = .init(), actionContext: LibraryItemActionContext = .init(),
    onItemSelected: @escaping (ReadableItem) -> Void = { _ in },
    onBrowseShelf: @escaping (LibraryShelfBrowserKind) -> Void = { _ in }
  ) {
    self.browseContextKey = browseContextKey
    shelves = state
    self.saved = saved
    self.actionContext = actionContext
    self.onItemSelected = onItemSelected
    self.onBrowseShelf = onBrowseShelf
  }
  public func update(
    browseContextKey: String, state: LibraryShelvesState,
    actionContext: LibraryItemActionContext = .init()
  ) {
    if !textEquals(self.browseContextKey, browseContextKey) {
      saved = .init()
      leadingJackets.removeAll()
    }
    self.browseContextKey = browseContextKey
    shelves = state
    self.actionContext = actionContext
  }
  public var cardItem: ReadableItem? {
    actionContext.readingOrderCard?.item ?? shelves.continueReading.first?.item
  }
  public var cardProgress: ItemProgressSummary? {
    actionContext.readingOrderCard.map { $0.progress } ?? shelves.continueReading.first?.progress
  }
  var tabs: [(LibraryShelfTab, Int)] {
    libraryShelfTabCounts(shelves)
  }
  var selectedTab: LibraryShelfTab? {
    tabs.first { $0.0.rawValue == saved.selectedTabName }?.0 ?? tabs.first?.0
  }
  public var selectedShelf: LibraryShelfBrowserKind? { selectedTab?.browserKind }
  public func select(_ kind: LibraryShelfBrowserKind) {
    if let tab = tabs.first(where: { $0.0.browserKind == kind }) {
      saved.selectedTabName = tab.0.rawValue
    }
  }
  public func seeAll() { if let selectedShelf { onBrowseShelf(selectedShelf) } }
  public func openReadingCardDetails() {
    if let cardItem { actionContext.onOpenItemPage(cardItem) }
  }
  public func continueReading() {
    if let order = actionContext.readingOrderCard {
      order.onRead()
    } else if let cardItem {
      onItemSelected(cardItem)
    }
  }
  func contextActions(for item: ReadableItem) -> [AppContextAction] {
    let selectable =
      onSelectItem != nil && (canSelectItem?(item) ?? (
        actionContext.downloadableItemIds.contains(item.id)
          && !actionContext.downloadingItemIds.contains(item.id)))
    return libraryItemMenuEntries(
      item: item, context: actionContext, canSelect: selectable,
      canDeleteImported: onDeleteImportedItem != nil
    ).enumerated().map { index, entry in
      AppContextAction(
        id: String(index), title: entry.title, enabled: entry.enabled,
        destructive: entry.action == .deleteImported || entry.action == .deleteDownload,
        dividerBefore: entry.dividerBefore
      ) { [weak self] in
        guard let self else { return }
        performLibraryItemMenuAction(
          entry.action, item: item, context: actionContext,
          onDeleteImported: { deleteImportedItem = $0 }, onSelect: { onSelectItem?($0) })
      }
    }
  }
  public var stripItems: [ReadableItem] { strip.map(\.item) }
  var strip: [ShelfStripEntry] {
    switch selectedTab {
    case .InProgress:
      // User choice (2026-12-13): keep the reading card's book in the strip in shelf order.
      let entries = shelves.continueReading
      var preview = entries.prefix(ShelfStripItemLimit)
      if entries.count > ShelfStripItemLimit, let id = actionContext.readingOrderCard?.item.id,
        !preview.contains(where: { textEquals($0.item.id, id) }),
        let card = entries.dropFirst(ShelfStripItemLimit).first(where: { textEquals($0.item.id, id) })
      {
        preview = preview.dropLast() + [card]
      }
      return preview.map {
        .init(
          item: $0.item, supporting: $0.tileSupportingText(),
          trailing: (try? $0.tileMetaText()) ?? "", progress: $0.progress)
      }
    case .UpNext:
      return shelves.nextInSeries.prefix(ShelfStripItemLimit).map {
        .init(
          item: $0.item, supporting: $0.tileSupportingText(), trailing: $0.tileMetaText(),
          progress: actionContext.progressByItemId[$0.item.id])
      }
    case .Finished:
      return shelves.recentlyFinished.prefix(ShelfStripItemLimit).map {
        .init(
          item: $0.item, supporting: $0.tileSupportingText(),
          trailing: $0.tileMetaText(nowEpochMillis: nowMillis()), progress: $0.progress)
      }
    case nil: return []
    }
  }
  @ObservationIgnored public var nowMillis: () -> Int64 = {
    Int64(Date().timeIntervalSince1970 * 1000)
  }
}
struct ShelfStripEntry {
  var id: [UInt16] { textKey(item.id) }
  let item: ReadableItem
  let supporting: String
  let trailing: String
  let progress: ItemProgressSummary?
}

public struct LibraryShelvesZone: View {
  @Environment(\.loopReadingPane) private var pane
  @Environment(\.libraryCoverGeneration) private var generation
  let state: LibraryShelvesZoneState
  let provider: LibraryCoverURLProvider
  let key: LibraryCoverURLProvider
  let visible: LibraryCoverVisibleAction
  let timeLeft: (ReadableItem, ItemProgressSummary) -> Int64?
  let variant: LibraryCoverImageVariant
  public init(
    state: LibraryShelvesZoneState, gridMetrics: LibraryGridMetrics = .init(),
    coverImageUrlProvider: @escaping LibraryCoverURLProvider,
    coverPrefetchKeyProvider: LibraryCoverURLProvider? = nil,
    onCoverVisible: @escaping LibraryCoverVisibleAction,
    readingTimeLeftMillis: @escaping (ReadableItem, ItemProgressSummary) -> Int64? = { _, _ in nil }
  ) {
    self.state = state
    provider = coverImageUrlProvider
    key = coverPrefetchKeyProvider ?? coverImageUrlProvider
    visible = onCoverVisible
    timeLeft = readingTimeLeftMillis
    variant = gridMetrics.coverImageVariant
  }
  public var body: some View {
    if state.shelves.hasContent {
      VStack(alignment: .leading, spacing: pane ? AppLayout.sectionGap : LoopReadingLayout.shelfGap) {
        if let item = state.cardItem {
          let order = state.actionContext.readingOrderCard
          LoopReadingCard(LibraryReadingCard(
            item: item, progress: state.cardProgress,
            overline: order?.overline ?? "Continue reading",
            coverImageUrlProvider: provider, onCoverVisible: visible, imageVariant: variant,
            onContinue: state.continueReading,
            continueLabel: order?.readLabel ?? "Continue", actionContext: state.actionContext,
            timeLeftMillis: state.cardProgress.flatMap { timeLeft(item, $0) },
            footnote: order?.thenLine)).id(textKey(item.id))
        }
        if state.selectedTab != nil {
          LibraryShelfTabsBand(state: state, provider: provider, variant: variant)
        }
      }.appDialog(
        isPresented: Binding(
          get: { state.deleteImportedItem != nil },
          set: { if !$0 { state.deleteImportedItem = nil } })
      ) {
        if let item = state.deleteImportedItem {
          LibraryDeleteImportedItemDialog(
            item: item, onDismiss: { state.deleteImportedItem = nil },
            coverImageUrlProvider: provider
          ) { item in
            state.onDeleteImportedItem?(item)
            state.deleteImportedItem = nil
          }
        }
      }.task(
        id: ShelfPrefetchPass(
          context: state.browseContextKey, shelves: state.shelves, generation: generation,
          variant: variant)
      ) {
        try? await state.prefetch.run(
          context: state.browseContextKey, state: state.shelves, generation: generation,
          variant: variant, key: key, visible: visible)
      }
    }
  }
}
private struct ShelfPrefetchPass: Hashable {
  let context: String
  let shelves: LibraryShelvesState
  let generation: Int64
  let variant: LibraryCoverImageVariant
}
