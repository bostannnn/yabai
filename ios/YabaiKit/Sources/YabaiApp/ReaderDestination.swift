import AppCore
import CoreModel
import FeatureLibrary
import FeatureReaderCore
import SwiftUI
import YabaiUI

struct ReaderDestination: ViewModifier {
  let frame: PhoneFrame
  let tab: AppTab
  var inSeries = false

  // Only the visible parent can push or dismiss the reader. A sibling push
  // from the library root would try to replace the still-active series page.
  var ownsReader: Bool {
    let route = frame.graph.owner.routeState
    return route.topLevel.tab == tab && (tab != .library || route.isSeriesBrowseActive == inSeries)
  }

  func body(content: Content) -> some View {
    let owner = frame.graph.owner
    content.navigationDestination(
      isPresented: Binding(
        get: { ownsReader && owner.routeState.isReading },
        set: { if !$0 && ownsReader { frame.closeReader() } }
      )
    ) {
      if let item = owner.routeState.selectedItem {
        ReaderPage(frame: frame, item: item)
      }
    }
  }
}

private struct ReaderPage: View {
  let frame: PhoneFrame
  let item: ReadableItem

  var body: some View {
    let graph = frame.graph
    let owner = graph.owner
    ReaderHost(
      item: item, factories: graph.readerFactories, onBack: frame.closeReader,
      navigationActions: .init(
        onRequestNextInSeries: owner.onReaderNextRequested,
        onRequestCompletion: owner.onReaderCompletionRequested,
        onChooseFile: { frame.files.present() },
        onReconnect: {
          frame.closeReader()
          frame.start.request = .init(mode: .addSource, server: item.sourceType)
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
        frame.start.request = .init(mode: .addSource, server: issue.item.sourceType)
      },
      onBack: { owner.dismissReaderIssue(issue) }
    ).task(id: checking) {
      guard checking else { return }
      defer { checking = false }
      do { try await owner.retryReaderIssue(issue) }
      catch { frame.showFailure(error) }
    }
  }
}
