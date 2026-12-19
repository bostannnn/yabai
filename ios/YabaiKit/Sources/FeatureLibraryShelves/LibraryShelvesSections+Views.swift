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
  private var shelfTabs: some View {
    let layout = typeSize > .large ? AnyLayout(AppFlowRow()) : AnyLayout(HStackLayout(spacing: .zero))
    return layout {
      ForEach(state.tabs, id: \.0) { tab, count in
        let selected = state.selectedTab == tab
        let total = appCount(Int32(clamping: count))
        AppCoverButton("\(tab.label), \(total)", action: { state.select(tab.browserKind) }) {
          HStack(spacing: AppLayout.countGap) {
            Text(tab.label).loopText(LoopReadingLayout.shelfTab)
            Text(total).loopText(LoopReadingLayout.shelfCount).monospacedDigit().opacity(0.8)
          }.foregroundStyle(selected ? colors.onBackground : colors.muted)
            .padding(.horizontal, AppLayout.gridGap).frame(minHeight: AppLayout.chipHeight)
            .background(selected ? colors.onBackground.opacity(0.16) : .clear, in: RoundedRectangle(cornerRadius: LoopReadingLayout.segmentRadius))
            .frame(minHeight: AppLayout.menuItemHeight)
        }.accessibilityAddTraits(selected ? .isSelected : [])
      }
    }.padding(.horizontal, LoopReadingLayout.segmentInset)
      .background { RoundedRectangle(cornerRadius: DesignTokens.Radius.radiusControl)
        .fill(colors.raised).padding(.vertical, LoopReadingLayout.segmentInset) }
  }
  var body: some View {
    VStack(alignment: .leading, spacing: AppLayout.controlInset) {
      HStack(spacing: AppLayout.smallGap) {
        if typeSize > .large {
          shelfTabs
        } else {
          ScrollView(.horizontal) { shelfTabs }.scrollIndicators(.hidden)
        }
        AppCoverButton("See all", action: state.seeAll) {
          Text("See all").loopText(LoopReadingLayout.shelfTab)
            .foregroundStyle(colors.muted).frame(minHeight: AppLayout.menuItemHeight)
        }.layoutPriority(1)
      }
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
      contextActions: menu, onClick: action)
  }
}
