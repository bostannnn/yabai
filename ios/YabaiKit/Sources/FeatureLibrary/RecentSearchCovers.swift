import CoreModel
import SwiftUI
import YabaiUI

/// The Compact phone keeps the last partial row aligned with the first.
struct RecentSearchCovers: View {
    @Environment(\.loopColors) private var colors
    let state: LibrarySearchPanelState
    let displayed: String
    private let columns = 3

    var body: some View {
        let books = state.shown
        VStack(spacing: AppLayout.gridGap) {
            ForEach(Array(stride(from: 0, to: books.count, by: columns)), id: \.self) { start in
                HStack(alignment: .top, spacing: AppLayout.controlInset) {
                    ForEach(0..<columns, id: \.self) { column in
                        if books.indices.contains(start + column) {
                            card(books[start + column]).frame(minWidth: .zero, maxWidth: .infinity)
                        } else {
                            Spacer(minLength: .zero).frame(minWidth: .zero, maxWidth: .infinity)
                        }
                    }
                }
            }
        }.padding(.horizontal, AppLayout.inset).padding(.bottom, AppLayout.gridGap)
    }

    private func card(_ book: ReadableItem) -> some View {
        let progress = state.progress[book.id]
        let title = itemPrimaryText(item: book)
        let author = itemSecondaryText(item: book)
        let read = try? librarySearchReadState(progress: progress)
        let downloaded = state.localIDs.contains(book.id)
        return AppCoverButton(title, feedback: .jacket, action: { state.choose(.Open(book), forQuery: displayed) }) {
            VStack(alignment: .leading, spacing: .zero) {
                VisibleResolvedLibraryCover(item: book, coverImageUrlProvider: state.coverURL,
                    onCoverVisible: state.onCoverVisible, isDownloaded: downloaded, isRead: progress?.isComplete == true)
                    .aspectRatio(CGFloat(LibraryCoverAspectRatio), contentMode: .fit)
                Text(title).loopText(AppSearchPanelDefaults.recentTitle).lineLimit(2)
                    .foregroundStyle(colors.onBackground).padding(.top, AppLayout.headingGap)
                if let author { line(author) }
                if let read { line(read) }
            }.multilineTextAlignment(.leading)
        }.accessibilityValue([author, read, downloaded ? "Downloaded" : nil].compactMap { $0 }.joined(separator: ", "))
    }

    private func line(_ value: String) -> some View {
        Text(value).loopText(AppSearchPanelDefaults.recentLine).foregroundStyle(colors.muted).lineLimit(1)
    }
}
