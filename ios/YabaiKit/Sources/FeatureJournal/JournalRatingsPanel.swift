import SwiftUI
import YabaiUI

struct JournalRatingsPanel: View {
    @Environment(\.dynamicTypeSize) private var type
    let state: JournalScreenState
    let model: JournalRatingsModel

    var body: some View {
        AppJournalPanel(.ratings) { colors in
            JournalHeading(title: "Ratings") {
                if model.count > 0 {
                    JournalLink(text: "\(model.count) rated", label: "See all, Ratings") { state.pages = [.ratings] }
                }
            }
            if let only = model.only, let rating = only.entry?.rating {
                single(only, rating, colors)
            } else if model.count > 1 {
                score(formatJournalAverage(model.average), "★ Average", colors)
                histogram(colors)
            }
            if let first = model.waiting.first {
                Rectangle().fill(colors.hair).frame(height: AppLayout.hairline).padding(.top, AppLayout.gridGap)
                let one = model.waiting.count == 1
                let label = one ? "Rate \(first.item.displayTitle)" : "\(model.waiting.count) waiting for a rating"
                AppCoverButton(label, action: {
                    if one { state.openItem(first.item.itemId) }
                    else { state.pages = [.finished(waitingOnly: true)] }
                }) {
                    HStack(spacing: AppLayout.gridGap) {
                        HStack(spacing: -AppJournalMetrics.overlap) {
                            ForEach(Array(model.waiting.prefix(3).enumerated()), id: \.offset) { _, book in
                                JournalCover(summary: book, width: AppJournalMetrics.waiting)
                            }
                        }
                        Text(label).journalText(AppJournalTypography.tile).lineLimit(one && !type.isAccessibilitySize ? 2 : nil)
                            .frame(maxWidth: .infinity, alignment: .leading)
                        AppIcon(.KeyboardArrowRight, size: AppLayout.fieldIcon)
                    }.padding(.top, AppLayout.gridGap)
                }
            }
        }
    }

    private func score(_ value: String, _ label: String, _ colors: LoopColors) -> some View {
        let layout = type.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading, spacing: AppLayout.smallGap))
            : AnyLayout(HStackLayout(alignment: .firstTextBaseline, spacing: AppLayout.headingGap))
        return layout {
            Text(value).journalText(AppJournalTypography.rating).foregroundStyle(colors.action)
                .lineLimit(1).minimumScaleFactor(0.35)
            Text(label).journalText(model.only == nil ? AppJournalTypography.label : AppJournalTypography.pageTitle)
        }.accessibilityElement(children: .combine)
    }

    private func single(_ book: JournalItemSummary, _ rating: Int, _ colors: LoopColors) -> some View {
        let layout = type.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading, spacing: AppLayout.gridGap))
            : AnyLayout(HStackLayout(spacing: AppLayout.gridGap))
        return AppCoverButton("\(book.item.displayTitle), \(journalRatingLabel(rating))", action: { state.openItem(book.item.itemId) }) {
            layout {
                VStack(alignment: .leading, spacing: .zero) {
                    score(journalRatingValueLabel(rating), "/ 5", colors)
                    HStack(spacing: AppJournalMetrics.meterGap) {
                        ForEach(1...10, id: \.self) { half in
                            RoundedRectangle(cornerRadius: AppJournalMetrics.meterGap)
                                .fill(colors.ratingBlock(half, rating: rating))
                        }
                    }.frame(height: AppLayout.sheetLabelTop).padding(.vertical, AppLayout.headingGap)
                    Text(book.item.displayTitle).journalText(AppJournalTypography.label).lineLimit(type.isAccessibilitySize ? nil : 2)
                    if let author = book.item.displaySubtitle {
                        Text(author).journalText(AppMaterialTypography.bodyMedium).foregroundStyle(colors.muted).lineLimit(type.isAccessibilitySize ? nil : 1)
                    }
                }
                JournalCover(summary: book, width: AppJournalMetrics.single)
            }
        }
    }

    private func histogram(_ colors: LoopColors) -> some View {
        let peak = max(1, model.halves.max() ?? 1)
        return AppCoverButton("Titles by rating", action: { state.pages = [.stacks] }) {
            HStack(alignment: .bottom, spacing: type.isAccessibilitySize ? AppLayout.smallGap : AppLayout.headingGap) {
                ForEach(Array(model.halves.enumerated()), id: \.offset) { index, count in
                    let best = count == peak
                    let bar = colors.ratingBar(best: best)
                    VStack(spacing: .zero) {
                        if count > 0 {
                            Text(String(count)).font(AppJournalTypography.tile.font)
                                .lineLimit(1).minimumScaleFactor(0.35).fixedSize(horizontal: false, vertical: true)
                                .foregroundStyle(best || colors.highContrast ? bar : colors.onBackground)
                            Rectangle().fill(bar)
                                .frame(height: AppJournalMetrics.curve * CGFloat(count) / CGFloat(peak))
                        }
                        Rectangle().fill(colors.onBackground.opacity(0.4)).frame(height: AppLayout.hairline)
                        Text(halfStarLabel(index + 1)).font(AppMaterialTypography.labelSmall.font)
                            .lineLimit(1).minimumScaleFactor(0.75).fixedSize(horizontal: false, vertical: true)
                            .foregroundStyle(count > 0 ? colors.onBackground : colors.muted).padding(.top, AppLayout.smallGap)
                    }.frame(minWidth: .zero, maxWidth: .infinity)
                }
            }.frame(minHeight: AppJournalMetrics.histogram, alignment: .bottom)
        }.accessibilityValue(model.spokenCounts)
    }
}

extension LoopColors {
    func ratingBlock(_ half: Int, rating: Int) -> Color {
        if half > rating { return onBackground.opacity(0.18) }
        return !highContrast && half <= 6 ? LoopLight.Panel.ratingBar : action
    }

    func ratingBar(best: Bool) -> Color {
        if highContrast { return best ? highlight : action }
        return best ? action : LoopLight.Panel.ratingBar
    }
}
