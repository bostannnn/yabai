import FeatureLibrary
import SwiftUI
import YabaiUI

struct JournalCoverShelfPanel: View {
  let title: String; let summary: String; let items: [JournalItemSummary]; let onOpen: (String) -> Void; let onSeeAll: () -> Void
  var body: some View {
    if !items.isEmpty {
      JournalPanel(title, summary: summary, onSeeAll: items.count > 12 ? onSeeAll : nil) {
        ScrollView(.horizontal) {
          JournalCoverShelfRow(items: items, onOpen: onOpen, onSeeAll: onSeeAll)
        }.scrollIndicators(.hidden)
      }
    }
  }
}

/// The shelf's actual content, separate from the native horizontal scroll container.
struct JournalCoverShelfRow: View {
  let items: [JournalItemSummary]; let onOpen: (String) -> Void; let onSeeAll: () -> Void
  private let coverWidth: CGFloat = 92 // CoverShelfWidth in JournalFinishedShelves.kt.
  var body: some View {
          HStack(alignment: .top, spacing: AppLayout.sheetLabelTop) {
            ForEach(Array(items.prefix(12)).map { (key: textKey($0.item.itemId), value: $0) }, id: \.key) { _, item in
              AppCoverButton(item.item.displayTitle, action: { onOpen(item.item.itemId) }) {
                VStack(alignment: .leading, spacing: AppLayout.countGap) {
                  JournalCoverArt(item: item.item, catalogItem: item.catalogItem).frame(width: coverWidth, height: coverWidth * 1.5)
                    .overlay(alignment: .bottomLeading) {
                      if let rating = item.entry?.rating { RatingBadge(state: ratingBadgeState(rating)).padding(AppLayout.countGap) }
                    }
                  Text(item.item.displayTitle).appTextStyle(AppJournalTypography.caption).lineLimit(2)
                  if let subtitle = item.item.displaySubtitle { AppBookRowLine(subtitle) }
                }.frame(width: coverWidth, alignment: .leading)
              }
            }
            if items.count > 12 {
              AppCoverButton("See all", action: onSeeAll) {
                AppBadge(color: .surfaceContainerHigh, contentColor: .onSurface) {
                  Text("\(items.count - 12) more").appTextStyle(DesignTokens.Typography.button).fontWeight(.semibold)
                    .padding(.horizontal, AppLayout.controlInset).padding(.vertical, AppLayout.countGap)
                }.frame(width: coverWidth, height: coverWidth * 1.5)
              }
            }
          }.padding(.trailing, AppLayout.smallGap)
  }
}
