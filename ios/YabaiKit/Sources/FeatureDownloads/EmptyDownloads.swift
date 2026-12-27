import CoreModel
import FeatureLibrary
import SwiftUI
import YabaiUI

struct EmptyDownloads: View {
  let books: [ReadableItem]
  let context: DownloadRowContext
  let actions: DownloadActions
  let browse: () -> Void
  @State private var expanded = false
  @Environment(\.loopColors) private var colors

  var body: some View {
    LazyVStack(spacing: AppLayout.gridGap) {
      HStack(spacing: -AppLayout.actionGap) {
        if books.isEmpty {
          AppIcon(.MenuBook, size: AppLayout.rowHeight).foregroundStyle(colors.action)
        }
        ForEach(books.prefix(3), id: \.id) { book in cover(book) }
      }.accessibilityHidden(true)
      Text("Nothing in the queue").loopText(LoopType.compactTitle, naturalHeight: true)
        .foregroundStyle(colors.onBackground).accessibilityAddTraits(.isHeader)
      Text("Download a book from its details to read it offline.")
        .loopText(LoopType.action).foregroundStyle(colors.muted)
      LoopPrimaryAction("Browse library", icon: .MenuBook, action: browse)
      if !books.isEmpty {
        AppTextButton(expanded ? "Hide downloaded books" : "Show downloaded books") { expanded.toggle() }
        if expanded {
          ForEach(books, id: \.id) { book in
            AppBookRow(book.libraryPrimaryText(), titleStyle: LoopType.openingTitle,
              onClick: { actions.onOpenBookPage(book.id, book.sourceType) }) {
              cover(book)
            } supporting: {
              AppBookRowLine("Available offline", color: colors.positive)
            } trailing: {
              AppIcon(.NavigateNext)
            }.multilineTextAlignment(.leading)
          }
        }
      }
    }.padding(AppLayout.inset).multilineTextAlignment(.center)
  }

  private func cover(_ book: ReadableItem) -> some View {
    ResolvedLibraryCover(item: book, coverImageUrlProvider: context.coverImageUrlProvider,
      imageVariant: .ShelfRow, showReadBadge: false)
      .frame(width: AppLayout.rowHeight, height: AppLayout.rowHeight * 1.5)
      .task(latest: textKey(book.id)) {
        if !Task.isCancelled { context.onCoverVisible(book, .ShelfRow) }
      }
  }
}
