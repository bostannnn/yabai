import SwiftUI
import YabaiUI

struct JournalMostReadPanel: View {
    @Environment(\.dynamicTypeSize) private var type
    let state: JournalScreenState
    var body: some View {
        if let first = state.mostRead.first {
            AppJournalPanel(.mostRead) { colors in
                JournalHeading(title: "Most read", line: "From the \(state.overview.finishedItems.count) you finished") {
                    JournalLink(text: "All", label: "All categories") { state.pages = [.allNames(first)] }
                }
                VStack(alignment: .leading, spacing: AppLayout.inset) {
                    ForEach(state.mostRead, id: \.title) { group in
                        let peak = max(1, group.rows.map(\.row.count).max() ?? 1)
                        VStack(alignment: .leading, spacing: AppLayout.headingGap) {
                            Text(group.title).journalText(AppJournalTypography.tile)
                            ForEach(Array(group.rows.prefix(4).enumerated()), id: \.offset) { _, row in
                                AppCoverButton("\(row.row.label), \(row.countLabel)", action: { state.pages = [.name(group, row.row)] }) {
                                    HStack(spacing: AppLayout.headingGap) {
                                        Text(row.row.label).journalText(AppJournalTypography.tile).lineLimit(type.isAccessibilitySize ? nil : 1)
                                        Spacer(minLength: .zero)
                                        Text(String(row.row.count)).journalText(AppJournalTypography.tile).layoutPriority(1)
                                    }.padding(.horizontal, AppLayout.headingGap).frame(minHeight: AppLayout.buttonHeight)
                                        .background {
                                            GeometryReader { proxy in
                                                RoundedRectangle(cornerRadius: DesignTokens.Radius.radiusCover)
                                                    .fill(colors.onBackground.opacity(0.14))
                                                    .frame(width: proxy.size.width * CGFloat(row.row.count) / CGFloat(peak))
                                            }
                                        }
                                }
                            }
                        }
                    }
                }.padding(.top, AppLayout.gridGap)
            }
        }
    }
}

struct JournalMostReadRowItem: View {
    let row: JournalMostReadRow
    let maxCount: Int
    let onClick: () -> Void
    var body: some View {
        AppCoverButton(row.row.label + " · " + row.countLabel, action: onClick) {
            VStack(alignment: .leading, spacing: AppLayout.headingGap) {
                HStack(alignment: .bottom, spacing: AppLayout.headingGap) {
                    Text(row.row.label).appTextStyle(AppBookRowDefaults.titleStyle).lineLimit(1)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    Text(row.countLabel).journalText(AppJournalTypography.caption)
                }
                AppProgressBar(fraction: Double(row.row.count) / Double(max(1, maxCount)),
                               height: AppLayout.progressHeight, trackColor: .surfaceContainerHigh).accessibilityHidden(true)
            }.padding(.vertical, AppLayout.headingGap)
        }
    }
}
