import AppCore
import CoreModel
import FeatureJournal
import SwiftUI
import YabaiUI

@MainActor @Observable final class AppJournalWarmup {
  var warm = false
  var snapshot: JournalSnapshot?

  func shouldCollect(_ ui: AppUiState, foreground: Bool) -> Bool {
    foreground && !ui.isReading && (warm || ui.topLevel == .Journal)
  }
}

struct JournalSubscription: ViewModifier {
  let frame: PhoneFrame
  let foreground: Bool

  func body(content: Content) -> some View {
    let owner = frame.graph.owner
    let journal = frame.journal
    let shell = !owner.routeState.isReading && frame.start.resolved && frame.start.request == nil
    let loaded = shell && !owner.routeState.hydratedSources.isEmpty
    let collect = shell && journal.shouldCollect(owner.routeState, foreground: foreground)
    content
      .onLatest(of: shell, initial: true) { _, visible in
        if !visible {
          journal.warm = false
          journal.snapshot = nil
        }
      }
      .task(latest: loaded) {
        guard loaded, !journal.warm else { return }
        do {
          try await Task.sleep(for: .milliseconds(1500))
          try Task.checkCancellation()
          journal.warm = true
        } catch { frame.showFailure(error) }
      }
      .task(latest: collect) {
        guard collect else { return }
        do {
          for try await snapshot in owner.journalFullSnapshotFlow {
            try Task.checkCancellation()
            journal.snapshot = snapshot
          }
        } catch { frame.showFailure(error) }
      }
  }
}

struct JournalHost: View {
  let frame: PhoneFrame
  @SceneStorage("journal_screen") private var saved: Data?
  @State private var state: JournalScreenState?

  var body: some View {
    let owner = frame.graph.owner
    let order = owner.uiState.sourceOrder
    let snapshot = frame.journal.snapshot ?? owner.uiState.journalSnapshot
    AppBackground {
      if let state {
        JournalScreen(
          state: state, finishedLists: frame.graph.lists.journalFinishedLists(owner.uiState),
          listCover: frame.library.lists.journalCover, onSaveJournalEntry: owner.saveJournalEntry,
          onDeleteItemJournal: owner.deleteItemJournal,
          onOpenInLibrary: { frame.library.requestBook($0.id, source: $0.sourceType) },
          onOpenLibrary: { owner.openLibrarySource(owner.uiState.selectedSource) }
        )
        .environment(\.journalCoverImageUrlProvider, owner.coverImageUrlFor)
        .environment(\.journalOnCoverVisible, owner.ensureCoverCached)
        .onLatest(of: state.saved) { saved = try? JSONEncoder().encode(state.saved) }
      } else {
        Rectangle().opacity(.zero)
      }
    }
    .onAppear {
      if state == nil {
        state = JournalScreenState(
          snapshot: snapshot, sourceOrder: order,
          saved: saved.flatMap { try? JSONDecoder().decode(JournalScreenSavedState.self, from: $0) }
        )
      }
    }
    .onLatest(of: snapshot) { state?.update(snapshot) }
    .onLatest(of: order) { state?.sourceOrder = order }
  }
}
