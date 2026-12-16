import AppCore
import CoreModel
import FeatureJournal
import FeatureLists
import SwiftUI
import YabaiUI

extension ListHosts {
  func updateReader(_ ui: AppUiState) {
    reader.update(ui, restoreReaderListContext: graph.owner.restoreReaderListContext)
    downloads.update(ui, onQueue: graph.owner.onKeepDownloaded)
    updateFinished(ui)
  }

  func updateFinished(_ ui: AppUiState) {
    guard let book = FinishedBook(ui: ui), book.fromList else {
      finished = nil
      return
    }
    if finished == nil { finished = .init(model: graph.lists) }
    finished?.update(ui, finishedItem: book.item)
  }
}

struct FinishedListPresenter: View {
  let lists: ListHosts
  private func deletion(_ host: ListFinishedOverFinished) -> (() -> Void)? {
    guard host.canDelete else { return nil }
    return { host.deleteList() }
  }

  var body: some View {
    if let host = lists.finished {
      EmptyPresenter().modifier(AppSideSheet(
        isPresented: Binding(
          get: { host.shown != nil }, set: { if !$0 { host.done() } }),
        title: "List finished", height: .content, onBack: host.done, loop: true
      ) {
        if let card = host.shown {
          JournalListFinishedDialog(
            list: card, cover: lists.journalCover, now: CoreModel.currentEpochMillis(),
            onDeleteList: deletion(host),
            onDone: host.done)
        }
      })
    }
  }
}
