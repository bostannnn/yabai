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
    case .Checking: return ui.isSeriesBrowseActive ? nil : .init(name: name, retry: nil)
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
    AppStatusPill(word, tone: .neutral, collapsible: true, ink: overArt ? colors.coverInk : colors.action)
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
    if screen.input.foldPage != nil {
      content
        #if os(iOS)
        .toolbar(.hidden, for: .navigationBar)
        #endif
    } else {
      content.modifier(LibraryPhoneTopBar(state: screen, downloads: route.downloadsButton) { heading })
    }
  }

  @ViewBuilder func homeBar(pane: Bool) -> some View {
    if screen.input.foldPage != nil {
      tools(pane: pane)
    } else {
      LibraryPhoneTopBar(state: screen, downloads: route.downloadsButton) { heading }.bar
    }
  }

  func tools(pane: Bool) -> AnyView {
    if let series = route.series, series.screen === screen {
      let clear = route.clearSearch
      let back = AppIconButton(clear == nil ? .ArrowBack : .Close,
        label: clear == nil ? "Back to source library" : "Clear search") {
          if let clear { clear() } else { route.leaveSeries() }
        }
      let details = series.series.map { item in
        LibraryMenuAction("Series details", icon: "pageY") { screen.effectiveContext.onOpenItemPage(item) }
      }
      let owner = route.graph.owner
      let command = series.downloads.hasCommand ? AnyView(LibrarySeriesDownloadCommand(
        state: series.downloads, offline: screen.input.sourceUnreachable,
        sizeOf: route.graph.stores.contributions.seriesSizes[screen.input.source],
        download: owner.onDownloadRemoteItems, openQueue: owner.showDownloadsSheet)) : nil
      return AnyView(LibraryFoldTools(state: screen, pane: pane, downloads: route.downloadsButton,
        leading: AnyView(back), command: command, firstOption: details) { route.connectionBadge })
    }
    let reading = libraryInProgress(source: screen.input.source, filters: screen.input.filters,
      viewCounts: screen.input.filterFacets.counts.views, onPile: screen.input.foldPage?.books.count ?? 0,
      pileReturn: route.pileReturn)
    let command = reading.map { value in
      AnyView(LibraryPileCommand(icon: .PileN, label: value.label, count: value.count,
        description: "In progress", selected: value.shown) {
          screen.backToPile = value.shown && value.filters != screen.input.filters ? value.filters : nil
          if !value.shown { route.pileReturn.opened(source: screen.input.source, from: screen.input.filters) }
          screen.callbacks.onFilterStateChanged(value.filters)
        }.accessibilityIdentifier("library-in-progress"))
    }
    return AnyView(LibraryFoldTools(state: screen, pane: pane, downloads: route.downloadsButton,
      command: command) { heading })
  }

  @ViewBuilder private var heading: some View {
    let owner = route.graph.owner
    let ui = route.ui
    let servers = ui.navigationConnectedServers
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
  }
}

struct SelectionBar: ViewModifier {
  let route: LibraryRoute
  let screen: LibraryScreenState
  var clearSearch: (() -> Void)?
  var back: (() -> Void)?
  func body(content: Content) -> some View {
    content.safeAreaInset(edge: .bottom, spacing: .zero) {
      if screen.selectionMode {
        if screen.input.addingToList != nil { AddingBooksBar(route: route, screen: screen) }
        else { LibrarySelectionBottomBar(state: screen) }
      }
    }
    #if os(iOS)
      .navigationBarBackButtonHidden(screen.selectionMode || clearSearch != nil || back != nil)
      .appInternalBackAction(enabled: screen.selectionMode || clearSearch != nil || back != nil) {
        if screen.selectionMode { route.cancelAdding(screen) }
        else if let clearSearch { clearSearch() }
        else { back?() }
      }
    #endif
  }
}
