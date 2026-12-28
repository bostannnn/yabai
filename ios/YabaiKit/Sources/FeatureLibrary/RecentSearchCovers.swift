import CoreModel
import SwiftUI
import YabaiUI

/// The books you read last, or the issues of the open series until something is typed. The last line keeps the
/// columns of the first.
struct RecentSearchCovers: View {
    @Environment(\.loopColors) private var colors
    let state: LibrarySearchPanelState
    let displayed: String
    let width: CGFloat

    /// On a tablet on its side the line under a cover still has to end above the keyboard.
    static func columns(_ width: CGFloat) -> Int { width >= 1000 ? 8 : width >= wideWindow ? 6 : 3 }

    var body: some View {
        let columns = Self.columns(width)
        // Two lines on a phone, one on a tablet. A series shows all its issues.
        let books = state.preferIssueLabels ? state.shown : Array(state.shown.prefix(max(6, columns)))
        ForEach(Array(stride(from: 0, to: books.count, by: columns)), id: \.self) { start in
            HStack(alignment: .top, spacing: AppLayout.controlInset) {
                ForEach(0..<columns, id: \.self) { column in
                    if books.indices.contains(start + column) {
                        card(books[start + column]).frame(minWidth: .zero, maxWidth: .infinity)
                    } else {
                        Spacer(minLength: .zero).frame(minWidth: .zero, maxWidth: .infinity)
                    }
                }
            }.padding(.horizontal, appGutter()).padding(.top, AppLayout.headingGap).padding(.bottom, AppLayout.headingGap)
        }
    }

    private func card(_ book: ReadableItem) -> some View {
        let progress = state.progress[book.id]
        let title = state.preferIssueLabels ? itemSeriesBrowsePrimaryText(item: book) : itemPrimaryText(item: book)
        let fact = (try? librarySearchReadState(progress: progress))
            ?? (state.preferIssueLabels ? nil : itemSecondaryText(item: book))
        let downloaded = state.localIDs.contains(book.id)
        return AppCoverButton(title, feedback: .jacket, action: { state.choose(.Open(book), forQuery: displayed) }) {
            VStack(alignment: .leading, spacing: .zero) {
                VisibleResolvedLibraryCover(item: book, coverImageUrlProvider: state.coverURL,
                    onCoverVisible: state.onCoverVisible, isDownloaded: downloaded, isRead: progress?.isComplete == true)
                    .aspectRatio(CGFloat(LibraryCoverAspectRatio), contentMode: .fit)
                Text(title).loopText(AppSearchPanelDefaults.recentTitle).lineLimit(2)
                    .foregroundStyle(colors.onBackground).padding(.top, AppLayout.headingGap)
                if let fact {
                    Text(fact).loopText(AppSearchPanelDefaults.recentLine).foregroundStyle(colors.muted).lineLimit(1)
                }
            }.multilineTextAlignment(.leading)
        }.accessibilityValue([fact, downloaded ? "Downloaded" : nil].compactMap { $0 }.joined(separator: ", "))
    }
}
