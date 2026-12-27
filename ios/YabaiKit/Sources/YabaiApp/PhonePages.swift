import AppCore
import CoreModel
import FeatureLibrary
import FeatureReaderCore
import FeatureSettings
import SwiftUI
import YabaiUI

/// A page over a tab's first one. Each tab's stack takes one list of them. A page that declares the next one with
/// `navigationDestination(isPresented:)` can redraw for a minute: each redraw declares it again, and declaring it redraws.
enum PhonePage: Hashable {
  case series, listEditor, settings(SettingsStep), reader
}

extension PhoneFrame {
  func path(_ tab: AppTab) -> Binding<NavigationPath> {
    Binding(
      get: {
        var path = NavigationPath()
        for page in self.pages(tab) {
          if case .settings(let step) = page { path.append(step) } else { path.append(page) }
        }
        return path
      },
      set: { self.keep($0.count, in: tab) })
  }
}

/// What each page of the list shows. `SettingsScreen` says it for its own.
struct PhonePages: ViewModifier {
  let frame: PhoneFrame

  func body(content: Content) -> some View {
    content.navigationDestination(for: PhonePage.self) { page in
      switch page {
      case .series: LibrarySeriesHost(frame: frame)
      case .listEditor: ListEditorHost(host: frame.library.lists)
      case .reader: ReaderPage(frame: frame)
      case .settings: EmptyView()
      }
    }
  }
}

/// A page keeps what it showed while it slides away: by then the app has already let go of it.
@MainActor final class HeldPage<Value> {
  private var value: Value?
  func latest(_ next: Value?) -> Value? {
    if let next { value = next }
    return value
  }
}

private struct ReaderPage: View {
  let frame: PhoneFrame
  @State private var held = HeldPage<ReadableItem>()

  var body: some View {
    let ui = frame.graph.owner.routeState
    if let item = held.latest(ui.isReading ? ui.selectedItem : nil) { reader(item) }
  }

  private func reader(_ item: ReadableItem) -> some View {
    let graph = frame.graph
    let owner = graph.owner
    return ReaderHost(
      item: item, factories: graph.readerFactories, onBack: frame.closeReader,
      navigationActions: .init(
        onRequestNextInSeries: owner.onReaderNextRequested,
        onRequestCompletion: owner.onReaderCompletionRequested,
        onChooseFile: { frame.files.present() },
        onReconnect: {
          frame.closeReader()
          frame.start.request = .init(mode: .reconnect, server: item.sourceType)
        },
        currentOpenMode: owner.routeState.selectedReaderOpenMode),
      readerWorkCoordinator: owner.readerWorkCoordinator,
      cover: { book in
        AnyView(
          VisibleResolvedLibraryCover(
            item: book, coverImageUrlProvider: owner.coverImageUrlFor,
            onCoverVisible: owner.ensureCoverCached))
      },
      downloadAgain: .init(
        isDownloaded: { owner.routeState.downloadedRemoteItemIds.contains($0.id) },
        start: owner.replaceReaderCopy))
  }
}

/// Reuse the reader error surface when preparation fails before a reader session begins.
struct ReaderRecoveryPage: View {
  let frame: PhoneFrame
  let issue: RemoteReaderIssue
  @State private var checking = false

  var body: some View {
    let owner = frame.graph.owner
    let state = ReaderOpeningState(initialStatus: .Failed(issue.failure))
    if case .ServerUnreachable = issue.failure {
      state.retry = { checking = true }
    }
    return ReaderOpeningLayer(
      state: state, item: issue.item, retrying: checking,
      cover: { book in
        AnyView(VisibleResolvedLibraryCover(
          item: book, coverImageUrlProvider: owner.coverImageUrlFor,
          onCoverVisible: owner.ensureCoverCached))
      },
      onReconnect: {
        owner.dismissReaderIssue(issue)
        frame.start.request = .init(mode: .reconnect, server: issue.item.sourceType)
      },
      onBack: { owner.dismissReaderIssue(issue) }
    ).task(latest: checking) {
      guard checking else { return }
      defer { checking = false }
      do { try await owner.retryReaderIssue(issue) }
      catch { frame.showFailure(error) }
    }
  }
}
