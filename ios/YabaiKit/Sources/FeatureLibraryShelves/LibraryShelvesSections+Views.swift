import CoreModel
import FeatureLibrary
import SwiftUI
import YabaiUI

struct LibraryShelfTabsBand: View {
  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  @Environment(\.loopReadingPane) private var pane
  @Environment(\.loopColors) private var colors
  let state: LibraryShelvesZoneState
  let provider: LibraryCoverURLProvider
  let variant: LibraryCoverImageVariant
  private var tiles: some View {
    let entries = state.strip
    return ForEach(entries, id: \.id) { entry in
      ShelfStripCard(entry: entry, menu: state.contextActions(for: entry.item),
                     context: state.actionContext, provider: provider, variant: variant, pane: pane, count: entries.count) {
        state.onItemSelected(entry.item)
      }.accessibilityIdentifier("library-shelf-card-\(entry.item.id)")
    }
  }
  @Environment(\.dynamicTypeSize) private var typeSize
  @ViewBuilder private var shelfTabs: some View {
    if state.tabs.count == 1, let (tab, count) = state.tabs.first {
      let value = appCount(Int32(clamping: count))
      AppCoverButton("\(tab.label), \(value)", action: state.seeAll) {
        HStack(spacing: AppLayout.headingGap) {
          Text(tab.label).loopText(LoopReadingLayout.singleShelf)
          Text(value).loopText(LoopReadingLayout.shelfCount).monospacedDigit().foregroundStyle(colors.muted)
        }.frame(minHeight: AppLayout.menuItemHeight)
      }.accessibilityAddTraits([.isSelected, .isHeader])
    } else {
      segments
    }
  }
  private var segments: some View {
    LoopShelfSegments {
      ForEach(state.tabs, id: \.0) { tab, count in
        LoopShelfSegment(tab.label, count: appCount(Int32(clamping: count)), selected: state.selectedTab == tab) {
          state.select(tab.browserKind)
        }
      }
    }
  }
  private var heading: some View {
    let layout = typeSize.isAccessibilitySize
      ? AnyLayout(VStackLayout(alignment: .trailing, spacing: AppLayout.smallGap))
      : AnyLayout(HStackLayout(spacing: AppLayout.controlInset))
    return layout {
      shelfTabs.frame(maxWidth: .infinity, alignment: .leading)
      AppCoverButton("See all", action: state.seeAll) {
        Text("See all").loopText(LoopReadingLayout.shelfTab)
          .foregroundStyle(colors.muted).frame(minWidth: 44, minHeight: AppLayout.menuItemHeight)
      }.fixedSize().layoutPriority(1)
    }
  }
  var body: some View {
    VStack(alignment: .leading, spacing: AppLayout.controlInset) {
      heading
      Group {
        if pane {
          LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: AppLayout.gridGap), count: 4),
                    spacing: AppLayout.gridGap) { tiles }
        } else if let tab = state.selectedTab {
          ScrollView(.horizontal) {
            HStack(alignment: .top, spacing: LoopReadingLayout.shelfColumnGap) { tiles }
              .scrollTargetLayout()
          }.scrollIndicators(.hidden)
            .scrollPosition(id: Binding(
              get: { state.leadingJacket(for: tab) },
              set: { state.rememberLeadingJacket($0, for: tab) }), anchor: .leading)
        }
      }.id(state.selectedShelf).transition(reduceMotion ? .identity : .opacity.combined(with: .offset(x: AppLayout.controlInset)))
    }.animation(reduceMotion ? nil : AppMotion.effects, value: state.selectedShelf)
  }
}
struct ShelfStripCard: View {
  let entry: ShelfStripEntry
  let menu: [AppContextAction]
  let context: LibraryItemActionContext
  let provider: LibraryCoverURLProvider
  let variant: LibraryCoverImageVariant
  var pane = false
  let count: Int
  let action: () -> Void
  var body: some View {
    ShelfPreviewCard(
      item: entry.item, title: entry.item.libraryPrimaryText(),
      supportingText: textEquals(entry.supporting, entry.trailing) ? nil : entry.supporting,
      trailingText: entry.trailing, coverImageUrlProvider: provider,
      covers: .init(width: LoopReadingLayout.stripWidth, imageVariant: variant, showSupportingText: !pane),
      shelfCount: count, progressFraction: pane ? try? entry.progress?.tileBarFraction : nil,
      isDownloaded: context.isDownloaded(item: entry.item),
      isRead: entry.progress.map { $0.isFinished || $0.fraction >= 0.999 } == true,
      outOfReach: context.isOutOfReach(item: entry.item), contextActions: menu, onClick: action)
  }
}
