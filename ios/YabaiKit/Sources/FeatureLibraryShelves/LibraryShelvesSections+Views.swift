import CoreModel
import FeatureLibrary
import SwiftUI
import YabaiUI

struct LibraryShelfTabsBand: View {
  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  @Environment(\.loopReadingPane) private var pane
  let state: LibraryShelvesZoneState
  let provider: LibraryCoverURLProvider
  let variant: LibraryCoverImageVariant
  private var tiles: some View {
    ForEach(state.strip, id: \.id) { entry in
      ShelfStripCard(entry: entry, menu: state.contextActions(for: entry.item),
                     context: state.actionContext, provider: provider, variant: variant, pane: pane) {
        state.onItemSelected(entry.item)
      }.accessibilityIdentifier("library-shelf-card-\(entry.item.id)")
    }
  }
  var body: some View {
    VStack(alignment: .leading, spacing: AppLayout.sheetLabelTop) {
      HStack(spacing: AppLayout.smallGap) {
        ScrollView(.horizontal) {
          HStack(spacing: AppLayout.smallGap) {
            ForEach(state.tabs, id: \.0) { tab, count in
              AppTabPill(
                tab.label, selected: state.selectedTab == tab, count: Int32(clamping: count)
              ) { state.select(tab.browserKind) }
            }
          }
        }.scrollIndicators(.hidden)
        AppTextButton("See all", action: state.seeAll)
      }
      Group {
        if pane {
          LazyVGrid(columns: [GridItem(.adaptive(minimum: LoopReadingLayout.smallWidth), spacing: AppLayout.gridGap)],
                    spacing: AppLayout.gridGap) { tiles }
        } else {
          ScrollView(.horizontal) {
            HStack(alignment: .top, spacing: AppLayout.gridGap) { tiles }
          }.scrollIndicators(.hidden)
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
  let action: () -> Void
  var body: some View {
    ShelfPreviewCard(
      item: entry.item, title: entry.item.libraryPrimaryText(), supportingText: entry.supporting,
      trailingText: entry.trailing, coverImageUrlProvider: provider,
      covers: .init(width: pane ? LoopReadingLayout.smallWidth : LoopReadingLayout.stripWidth, imageVariant: variant, showSupportingText: !pane),
      progressFraction: try? entry.progress?.tileBarFraction,
      isDownloaded: context.isDownloaded(item: entry.item),
      isRead: entry.progress.map { $0.isFinished || $0.fraction >= 0.999 } == true,
      contextActions: menu, onClick: action)
  }
}
