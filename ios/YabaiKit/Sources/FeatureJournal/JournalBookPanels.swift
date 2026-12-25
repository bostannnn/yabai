import SwiftUI
import YabaiUI

extension JournalReadItem {
    var amount: String? { readingMillis > 0 ? formatJournalMinutes(readingMillis) : pages > 0 ? counted(pages, "page") : nil }
}

extension JournalWhatYouRead {
    var coverItems: [JournalReadItem] { read.isEmpty ? opened : read }
}

struct JournalWhatYouReadPanel: View {
    let state: JournalScreenState
    var body: some View {
        let loading = state.snapshot.booksLoading
        let reading = state.reading
        AppJournalPanel(.books) { _ in
            JournalHeading(title: "What you read", count: loading ? nil : reading.coverItems.count) {
                if !loading {
                    JournalLink(text: "See all", label: "See all What you read") { state.pages = [.readingTime] }
                }
            }
            JournalCoverScroll {
                if loading { AppJournalReadPlaceholders() }
                else {
                    JournalCoverRow(items: reading.coverItems, timeZone: state.time.timeZone,
                                    longest: reading.read.first?.readingMillis ?? 0, open: state.openItem)
                }
            }
        }
    }
}

struct JournalFinishedPanel: View {
    @Environment(\.dynamicTypeSize) private var type
    let state: JournalScreenState
    var body: some View {
        let titles = state.finishedTitles
        AppJournalPanel(.finished) { colors in
            JournalHeading(title: "finished", value: String(titles.count)) {
                JournalLink(text: "See all", label: "See all, Finished") { state.pages = [.finished(waitingOnly: false)] }
            }
            if titles.count == 1, let item = titles.first {
                single(item, colors)
            } else {
                JournalCoverScroll {
                    JournalCoverRow(items: titles, timeZone: state.time.timeZone, longest: nil, open: state.openItem)
                }
            }
        }
    }

    private func single(_ item: JournalReadItem, _ colors: LoopColors) -> some View {
        let book = item.summary
        let line = item.browserLine(timeZone: state.time.timeZone)
        let score = book.entry?.rating.map { "\(journalRatingValueLabel($0)) ★" }
        let layout = type.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading, spacing: AppLayout.gridGap))
            : AnyLayout(HStackLayout(spacing: AppLayout.inset))
        return AppCoverButton([book.item.displayTitle, line, score ?? "Rate"].joined(separator: ", "),
                              action: { state.openItem(book.item.itemId) }) {
            layout {
                JournalCover(summary: book, width: AppJournalMetrics.single)
                VStack(alignment: .leading, spacing: AppLayout.smallGap) {
                    Text(book.item.displayTitle).journalText(LoopType.section).lineLimit(type.isAccessibilitySize ? nil : 3)
                    if let author = book.item.displaySubtitle { Text(author).journalText(AppMaterialTypography.bodyMedium).lineLimit(type.isAccessibilitySize ? nil : 1) }
                    Text(line).journalText(AppMaterialTypography.bodyMedium).foregroundStyle(colors.muted)
                    if let score {
                        Text(score).journalText(LoopType.action).foregroundStyle(colors.action)
                    } else {
                        Text("Rate").journalText(AppJournalTypography.tile).foregroundStyle(colors.onAction)
                            .padding(.horizontal, AppLayout.inset).frame(minHeight: AppLayout.buttonHeight)
                            .background(colors.action, in: Capsule()).padding(.top, AppLayout.headingGap)
                    }
                }.frame(maxWidth: .infinity, alignment: .leading)
            }
        }.padding(.top, AppLayout.gridGap)
    }
}
