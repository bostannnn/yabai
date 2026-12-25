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
      DownloadsButton(state: owner.downloadsSnapshot.liveButtonState, open: owner.showDownloadsSheet))
  }

  var clearSearch: (() -> Void)? {
    guard !trimmed(ui.selectedLibrarySearchQuery).isEmpty else { return nil }
    return { [owner = graph.owner] in owner.onLibrarySearchQueryChanged("") }
  }
}

struct LibraryConnectionBadge: View {
  let name: String
  let retry: (() -> Void)?
  @Environment(\.loopOverReadingArt) private var overArt
  @Environment(\.loopColors) private var colors

  var word: String { retry == nil ? "Checking" : "Offline" }
  var announcement: String {
    retry == nil ? "\(name) connection is checking"
      : "\(name) connection is offline. Downloaded and cached content only. Retry connection."
  }

  private var label: some View {
    AppStatusPill(word, tone: .neutral, collapsible: true, ink: overArt ? LoopLight.ink : colors.action)
      .frame(minWidth: AppLayout.iconTouchSize, minHeight: AppLayout.iconTouchSize)
  }

  var body: some View {
    if let retry {
      AppCoverButton(announcement, action: retry) { label }
    } else {
      label.accessibilityElement(children: .ignore).accessibilityLabel(announcement)
    }
  }
}

struct LibrarySourceHeading: View {
  let badge: LibraryConnectionBadge?
  let menu: SourceNavigationMenu
  let screen: LibraryScreenState

  var body: some View {
    // Keep an open source menu mounted when a background connection check finishes.
    let showStatus = badge != nil && (badge?.retry == nil || !screen.showsInlineConnectionRetry)
    LibraryHeadingLayout {
      menu
      if showStatus { badge }
    }
  }
}

struct LibraryTopBar: ViewModifier {
  let route: LibraryRoute
  let screen: LibraryScreenState
  let showAddSource: Bool
  let onSourceOrder: () -> Void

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
        LibrarySourceHeading(
          badge: route.connectionBadge,
          menu: SourceNavigationMenu(
            sourceOrder: navigationSources(sourceOrder: ui.sourceOrder, connectedServers: servers),
            currentSource: ui.selectedSource,
            showAddSource: showAddSource, allowsCompression: true,
            items: ui.items, cover: route.lists.cover, onOrder: onSourceOrder
          ) { destination in
            switch destination {
            case .source(let source): owner.openLibrarySource(source)
            case .addSource: route.start.request = .init(mode: .addSource)
            case .settings, .journal, .lists: break
            }
          }, screen: screen)
      })
  }
}

struct DownloadsButton: View {
  let state: DownloadsButtonState
  let open: () -> Void
  private var button: LoopDownloadsButton {
    LoopDownloadsButton(
      activeCount: state.activeCount, progress: state.progress, hasFailed: state.hasFailed,
      action: open)
  }
  var label: String { button.label }
  var body: some View { button }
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
      .navigationBarBackButtonHidden(screen.selectionMode || clearSearch != nil)
      .appInternalBackAction(enabled: screen.selectionMode || clearSearch != nil) {
        if screen.selectionMode { route.cancelAdding(screen) } else { clearSearch?() }
      }
    #endif
  }
}
