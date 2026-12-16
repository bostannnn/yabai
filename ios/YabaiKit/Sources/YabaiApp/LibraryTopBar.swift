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
  @Environment(\.appContentColor) private var ink
  @Environment(\.dynamicTypeSize) private var type

  private var label: some View {
    Text(retry == nil ? "Checking…" : "Offline · Retry")
      .appTextStyle(DesignTokens.Typography.button)
      .foregroundStyle(ink)
      .fixedSize(horizontal: type <= .large, vertical: true)
      .padding(.horizontal, AppLayout.actionGap)
      .padding(.vertical, AppLayout.smallGap)
      .frame(minHeight: AppLayout.statusHeight)
      .background(LoopLight.controlHighlight, in: Capsule())
      .frame(minHeight: AppLayout.iconTouchSize)
  }

  var body: some View {
    if let retry {
      AppCoverButton(
        "\(name) connection is offline. Downloaded and cached content only. Retry connection.",
        action: retry
      ) {
        label
      }
    } else {
      label.accessibilityLabel("\(name) connection is checking")
    }
  }
}

struct LibrarySourceHeading: View {
  let badge: LibraryConnectionBadge?
  let menu: SourceNavigationMenu

  var body: some View {
    VStack(alignment: .leading, spacing: .zero) {
      menu.alignmentGuide(VerticalAlignment.center) { $0[VerticalAlignment.center] }
      badge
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
            showAddSource: showAddSource,
            items: ui.items, cover: route.lists.cover, onOrder: onSourceOrder
          ) { destination in
            switch destination {
            case .source(let source): owner.openLibrarySource(source)
            case .addSource: route.start.request = .init(mode: .addSource)
            case .settings, .journal, .lists: break
            }
          })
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
        .accessibilityValue(state.progress?.formatted(.percent.precision(.fractionLength(0))) ?? "In progress")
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
      .navigationBarBackButtonHidden(screen.selectionMode || clearSearch != nil)
      .appInternalBackAction(enabled: screen.selectionMode || clearSearch != nil) {
        if screen.selectionMode { route.cancelAdding(screen) } else { clearSearch?() }
      }
    #endif
  }
}
