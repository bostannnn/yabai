import CoreModel
import FeatureLibrary
import SwiftUI
import YabaiUI

/// The pile's quick sheet uses the list's Read and Select routes. Destructive
/// actions stay in the native menu with the grid's confirmation dialog.
struct ListPileActions: ViewModifier {
  let state: UserListPageState
  @Binding var book: UserListBook?
  let context: LibraryItemActionContext?
  let art: ListFolderArt
  @State private var pending: (() -> Void)?

  func body(content: Content) -> some View {
    content.modifier(AppSideSheet(
      isPresented: Binding(get: { book != nil }, set: { if !$0 { book = nil } }),
      title: "Book actions", height: .content, onDismiss: {
        let action = pending
        pending = nil
        action?()
      }, loop: true
    ) {
      if let book, let item = book.item {
        VStack(spacing: .zero) {
          AppBookRow(item.libraryPrimaryText(), titleStyle: LoopType.compactTitle, titleLineLimit: nil) {
            art.cover(item)
          } supporting: {
            let status = book.isFinished ? "Finished" : try? book.progress?.tileLabel
            let line = [item.librarySecondaryText(), status].compactMap { $0 }.joined(separator: " · ")
            if !line.isEmpty { AppBookRowLine(line, maxLines: 2) }
          }
          .padding(.horizontal, AppLayout.inset)
          if let context {
            row("Book details", key: "pageY") { context.onOpenItemPage(item) }
          }
          row(item.isSeriesContainer() ? "Show issues" : "Read", key: "book") { state.onOpenBook(book) }
          if let context {
            ForEach(state.bookActions(item, book: book, context: context), id: \.action.id) { pair in
              if let key = key(pair.kind) {
                row(pair.action.title, key: key, enabled: pair.action.enabled, action: pair.action.action)
              }
            }
          }
        }.appDynamicType()
      }
    })
  }

  private func key(_ kind: LibraryItemMenuAction) -> String? {
    switch kind {
    case .addToList: "addlist"
    case .download, .downloading: "download"
    case .markRead(let read): read ? "finish" : "redo"
    case .select: "finish"
    default: nil
    }
  }

  private func row(_ title: String, key: String, enabled: Bool = true, action: @escaping () -> Void) -> some View {
    VStack(spacing: .zero) {
      AppSheetDivider()
      LoopMenuLink(title, key: key, enabled: enabled) {
        pending = action
        book = nil
      }.padding(.horizontal, LoopControlType.inset)
    }
  }
}
