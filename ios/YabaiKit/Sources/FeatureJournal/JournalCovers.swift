import SwiftUI
import YabaiUI

struct JournalCover: View {
    let summary: JournalItemSummary
    let width: CGFloat
    var body: some View {
        JournalCoverArt(item: summary.item, catalogItem: summary.catalogItem)
            .frame(width: width, height: width * 1.5)
            .clipShape(RoundedRectangle(cornerRadius: DesignTokens.Radius.radiusCover))
    }
}

struct JournalCoverRow: View {
    @Environment(\.journalColors) private var colors
    @ScaledMetric private var scale: CGFloat = 1
    @Environment(\.dynamicTypeSize) private var type
    let items: [JournalReadItem]
    let timeZone: TimeZone
    /// nil for the Finished row.
    let longest: Int64?
    let open: (String) -> Void

    var body: some View {
        let width = AppJournalMetrics.coverWidth(for: type)
        HStack(alignment: .top, spacing: AppLayout.gridGap) {
            ForEach(items.prefix(12).enumerated().map { (key: textKey($0.element.summary.item.itemId), index: $0.offset, item: $0.element) },
                    id: \.key) { _, index, item in
                let summary = item.summary
                AppCoverButton(label(item), action: { open(summary.item.itemId) }) {
                    VStack(alignment: .leading, spacing: .zero) {
                        JournalCover(summary: summary, width: width)
                        Text(summary.item.displayTitle).journalText(AppJournalTypography.tile).lineLimit(type.isAccessibilitySize ? nil : 1)
                            .padding(.top, AppLayout.headingGap)
                        Text(summary.item.displaySubtitle ?? " ").journalText(AppMaterialTypography.labelMedium)
                            .foregroundStyle(colors.muted).lineLimit(type.isAccessibilitySize ? nil : 1)
                        details(item, index)
                    }.frame(width: width, alignment: .leading)
                }
            }
        }
    }

    private func label(_ item: JournalReadItem) -> String {
        [item.summary.item.displayTitle, item.summary.item.displaySubtitle, item.amount,
         item.browserLine(withTime: false, timeZone: timeZone), item.summary.entry?.rating.map(journalRatingLabel)]
            .compactMap { $0 }.filter { !$0.isEmpty }.joined(separator: ", ")
    }

    @ViewBuilder private func details(_ item: JournalReadItem, _ index: Int) -> some View {
        let stacked = type.isAccessibilitySize || scale > 1.25
        let layout = stacked ? AnyLayout(VStackLayout(alignment: .leading, spacing: .zero))
            : AnyLayout(HStackLayout(spacing: AppLayout.smallGap))
        if let longest {
            let color = colors.highContrast ? colors.action : LoopLight.Panel.bookLine(index)
            if longest > 0 && item.readingMillis > 0 {
                Capsule().fill(colors.onBackground.opacity(0.16)).frame(height: AppLayout.progressHeight)
                    .overlay(alignment: .leading) {
                        GeometryReader { proxy in
                            Capsule().fill(color).frame(width: proxy.size.width * Double(item.readingMillis) / Double(longest))
                        }
                    }.padding(.vertical, AppLayout.headingGap)
            }
            layout {
                Text(item.amount ?? "").journalText(AppJournalTypography.caption.adjusted(weight: AppWeight.heavy))
                    .foregroundStyle(color).frame(maxWidth: .infinity, alignment: .leading)
                if item.readingDays > 0 {
                    Text(counted(item.readingDays, "day")).journalText(AppMaterialTypography.labelMedium).foregroundStyle(colors.muted)
                }
            }
        } else {
            layout {
                Text(item.finishedAtEpochMillis.map { formatShortDate($0, timeZone: timeZone) } ?? "")
                    .journalText(AppMaterialTypography.labelMedium).foregroundStyle(colors.muted)
                    .frame(maxWidth: .infinity, alignment: .leading)
                Text(item.summary.entry?.rating.map { "\(journalRatingValueLabel($0)) ★" } ?? "Rate")
                    .journalText(AppJournalTypography.caption.adjusted(weight: AppWeight.heavy)).foregroundStyle(colors.action)
            }
        }
    }
}

struct JournalCoverScroll<Content: View>: View {
    @ViewBuilder var content: () -> Content
    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            content().padding(.horizontal, AppLayout.inset)
        }.padding(.horizontal, -AppLayout.inset).padding(.top, AppLayout.gridGap)
    }
}
