import AppCore
import CoreModel
import FeatureDownloads
import FeatureLibrary
import FeatureNavigation
import FeatureSettings
import SwiftUI
import YabaiUI

extension LibraryRoute {
  var connectionBadge: LibraryConnectionBadge? {
    guard ui.selectedSource != .LOCAL, ui.selectedLibrarySearchQuery.isEmpty else { return nil }
    let name = ui.selectedSource.displayName()
    switch ui.selectedSourceConnectivity {
    case .Offline: return .init(name: name, retry: graph.owner.retrySelectedSourceConnection)
    case .Checking: return .init(name: name, retry: nil)
    case .Online, .Unknown: return nil
    }
  }

  var downloadsButton: AnyView {
    let owner = graph.owner
    return AnyView(
      DownloadsButton(state: owner.downloadsSnapshot.buttonState, open: owner.showDownloadsSheet))
  }

  var clearSearch: (() -> Void)? {
    guard !trimmed(ui.selectedLibrarySearchQuery).isEmpty else { return nil }
    return { [owner = graph.owner] in owner.onLibrarySearchQueryChanged("") }
  }
}

struct LibraryConnectionBadge: View {
  let name: String
  let retry: (() -> Void)?

  var body: some View {
    if let retry {
      AppCoverButton(
        "\(name) connection is offline. Downloaded and cached content only. Retry connection.",
        action: retry
      ) {
        AppStatusPill("Offline", tone: .neutral)
      }
    } else {
      AppStatusPill("Checking", tone: .neutral).accessibilityLabel("\(name) connection is checking")
    }
  }
}

struct LibraryTopBar: ViewModifier {
  let route: LibraryRoute
  let screen: LibraryScreenState

  func body(content: Content) -> some View {
    let owner = route.graph.owner
    let ui = owner.routeState
    let servers = ui.navigationConnectedServers
    content.modifier(
      LibraryPhoneTopBar(
        state: screen, downloads: route.downloadsButton
      ) {
        if let clear = route.clearSearch {
          AppIconButton(.Close, label: "Clear search", action: clear)
        }
        SourceNavigationMenu(
          sourceOrder: navigationSources(sourceOrder: ui.sourceOrder, connectedServers: servers),
          currentSource: ui.selectedSource,
          showAddSource: canAddNavigationSource(connectedServers: servers)
        ) { destination in
          switch destination {
          case .source(let source): owner.openLibrarySource(source)
          case .addSource: route.start.request = .init(mode: .addSource)
          case .settings, .journal, .lists: break
          }
        }
        route.connectionBadge
      })
  }
}

struct DownloadsButton: View {
  let state: DownloadsButtonState
  let open: () -> Void
  var label: String {
    if state.activeCount > 0 { return "Downloads, \(state.activeCount) downloading" }
    return state.hasFailed ? "Downloads, a download failed" : "Downloads"
  }
  var body: some View {
    let button = AppIconButton(.Download, label: label, action: open)
    if state.activeCount > 0 {
      button.appProgressRing(progress: state.progress.map(Double.init))
    } else {
      button.overlay(alignment: .topTrailing) {
        if state.hasFailed { AppStatusDot(tone: .problem).allowsHitTesting(false) }
      }
    }
  }
}

struct SelectionBar: ViewModifier {
  let route: LibraryRoute
  let screen: LibraryScreenState
  var clearSearch: (() -> Void)?
  func body(content: Content) -> some View {
    content.safeAreaInset(edge: .bottom, spacing: .zero) {
      if screen.selectionMode {
        if screen.input.addingToList != nil { AddingBooksBar(route: route, screen: screen) }
        else { LibrarySelectionBottomBar(state: screen) }
      }
    }
    #if os(iOS)
      .toolbar(screen.hideTabBar ? .hidden : .automatic, for: .tabBar)
      .navigationBarBackButtonHidden(screen.selectionMode || clearSearch != nil)
      .appInternalBackAction(enabled: screen.selectionMode || clearSearch != nil) {
        if screen.selectionMode { route.cancelAdding(screen) } else { clearSearch?() }
      }
    #endif
  }
}
