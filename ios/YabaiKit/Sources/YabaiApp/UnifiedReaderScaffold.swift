import AppCore
import CoreModel
import FeatureLibrary
import FeatureLists
import FeatureLibraryShelves
import FeatureNavigation
import FeatureSettings
import OSLog
import SwiftUI
import YabaiUI

extension TopLevelDestination {
  var tab: AppTab {
    switch self {
    case .Library: .library
    case .Lists: .lists
    case .Journal: .journal
    case .Settings: .settings
    }
  }

  init?(tab: AppTab) {
    switch tab {
    case .library: self = .Library
    case .lists: self = .Lists
    case .journal: self = .Journal
    case .settings: self = .Settings
    case .search: return nil
    }
  }
}

@MainActor @Observable final class PhoneFrame {
  let graph: YabaiAppGraph
  let start: SourceStartRoute
  let files = FilesImportState()
  let library: LibraryRoute
  let journal = AppJournalWarmup()
  let finished = FinishedPresentation()
  var page: SettingsPage?
  var tagSource: SourceType
  var syncTimes: ModelOrderedMap<SourceType, Int64>
  var generation: Int64
  var snackbar: AppSnackbarMessage?
  @ObservationIgnored var sourceSearch: SourceSearch?
  @ObservationIgnored var searchOrigin: TopLevelDestination?
  @ObservationIgnored private(set) var searchSession = 0
  var search: LibrarySearchPanelState?
  var searchingShelves = false
  var searchingLists: Bool { library.lists.searching }
  private var closingReader = false
  private var shownNotice: Int64?

  init(graph: YabaiAppGraph, start: SourceStartRoute = .init()) {
    self.graph = graph
    self.start = start
    let ui = graph.owner.routeState
    tagSource = ui.selectedSource
    syncTimes = graph.stores.preferences.syncTimes.syncTimes.value
    generation = graph.owner.coverResetGeneration.value
    library = LibraryRoute(graph: graph, files: files, start: start)
    start.resolve(ui)
  }

  var tab: AppTab {
    search != nil || (searchingShelves && library.browser != nil) || searchingLists
      ? .search : graph.owner.routeState.topLevel.tab
  }

  var showAddSource: Bool {
    let ui = graph.owner.routeState
    let servers = ui.navigationConnectedServers
    return canAddNavigationSource(connectedServers: servers)
      || servers.contains { ui.connection($0).needsFirstSync(lastSyncedAt: syncTimes[$0]) }
  }

  var libraryPage: LibraryScreenState? {
    library.browser == nil ? (library.series?.screen ?? library.pendingSeries ?? library.home) : nil
  }

  var libraryMarqueesEnabled: Bool {
    tab == .library && library.shelves.zone.deleteImportedItem == nil && libraryContentVisible
  }

  var shelfSearchMarqueesEnabled: Bool {
    tab == .search && searchingShelves && search == nil && library.browser != nil && libraryContentVisible
  }

  private var libraryContentVisible: Bool {
    !graph.owner.routeState.isReading
      && graph.owner.routeState.readerCompletionState == nil && start.request == nil
      && !files.isPresented && !graph.owner.isDownloadsSheetVisible
      && !library.book.isPresented && library.lists.add == nil && library.lists.save == nil
  }

  func reselectLibrary() {
    guard tab == .library else { return }
    Logger(subsystem: "com.example.unifiedreader", category: "library").debug("Library reselect detected")
    if let browser = library.browser {
      browser.resetScroll()
    } else {
      libraryPage?.requestScrollToTop()
    }
  }

  func select(_ tab: AppTab) {
    if tab == .search {
      guard self.tab != .search else { return }
      searchSession &+= 1
      switch self.tab {
      case .lists:
        guard !library.lists.state.isEditing else { return }
        library.lists.searching = true
      case .library where library.browser != nil: searchingShelves = true
      default: openSearch()
      }
      return
    }
    guard let destination = TopLevelDestination(tab: tab) else { return }
    cancelSearch()
    if tab == .settings { page = nil }
    graph.owner.onTopLevelSelected(destination)
  }

  func closeReader() {
    guard !closingReader, graph.owner.routeState.isReading else { return }
    closingReader = true
    graph.applicationScope.launch { @MainActor [weak self] in
      guard let self else { return }
      defer { self.closingReader = false }
      try await self.graph.owner.onBackPressed()
    }
  }

  func showFailure(_ error: Error) {
    guard !isCancellation(error) else { return }
    snackbar = .init(text: error.localizedDescription, actionLabel: "Dismiss") { [weak self] in
      self?.snackbar = nil
    }
  }

  func update(_ ui: AppUiState, savedReview: Binding<Data?> = .constant(nil)) {
    start.resolve(ui)
    updateFinished(ui, saved: savedReview)
    if !ui.isReaderProgressUpdate(from: library.ui) { library.update(ui) }
    library.lists.update()
    updateSearch(ui)
    if let notice = ui.progressSyncNotice, shownNotice != notice.id {
      shownNotice = notice.id
      graph.toasts.show(AppToasts.syncFailure(notice, onRetry: graph.owner.retryPendingRemoteSync))
      graph.owner.dismissProgressSyncNotice(notice.id)
    } else if ui.progressSyncNotice == nil {
      shownNotice = nil
    }
  }

  var sorting: LibraryTagSortingContext {
    rememberLibraryTagSortingContext(
      tagsViewModel: graph.tags, items: graph.owner.routeState.items,
      coverImageUrlProvider: graph.owner.coverImageUrlFor,
      onOpenTagSettings: { [weak self] source in
        DispatchQueue.main.async {
          guard let self else { return }
          self.tagSource = source
          self.page = .tags
          self.graph.owner.onTopLevelSelected(.Settings)
        }
      })
  }
}

struct UnifiedReaderScaffold: View {
  let frame: PhoneFrame
  @SceneStorage("settings_page") private var pageKey: String?
  @SceneStorage("tags_source") private var tagKey: String?

  private var railSources: [AppRailSource] {
    let owner = frame.graph.owner
    let ui = owner.routeState
    let servers = ui.navigationConnectedServers
    return sourceNavigationMenuItems(
      sourceOrder: navigationSources(sourceOrder: ui.sourceOrder, connectedServers: servers),
      currentSource: ui.selectedSource, showAddSource: frame.showAddSource
    ).map { item in
      AppRailSource(item.label, icon: item.icon, selected: item.selected) {
        switch item.destination {
        case .source(let source):
          if frame.tab == .library && item.selected {
            frame.reselectLibrary()
          } else {
            frame.select(.library)
            if !item.selected { owner.openLibrarySource(source) }
          }
        case .addSource: frame.start.request = .init(mode: .addSource)
        case .settings, .lists, .journal: break
        }
      }
    }
  }

  var body: some View {
    let library = frame.library
    let lists = library.lists
    let shelfItems = library.ui.libraryShelvesState.allItems()
    AppTabBar(
      selection: Binding(get: { frame.tab }, set: frame.select),
      query: frame.nativeSearchQuery,
      searchPrompt: lists.searching ? "Search lists" : library.browser?.search.placeholder ?? "Search library",
      usesNativeSearchField: frame.searchingShelves || lists.searching,
      dockVisible: !library.ui.isReading && frame.search == nil && !(frame.tab == .library && frame.libraryPage?.hideTabBar == true)
        && !(frame.tab == .lists && (lists.editing || lists.state.selection != nil || lists.state.bookSelection != nil)),
      railSources: railSources, onLibraryReselected: frame.reselectLibrary
    ) {
      LibraryHost(frame: frame, showAddSource: frame.showAddSource) {
        frame.select(.settings)
        frame.page = .drawerOrder
      }
        // The native tab bar owns this transition. Do not animate the
        // returning Library's safe-area and lazy grid layout a second time.
        .transaction(value: frame.tab) { $0.disablesAnimations = true }
        .environment(\.libraryMarqueesEnabled, frame.libraryMarqueesEnabled)
        .environment(\.libraryFrontScreen,
          library.browser.map(ObjectIdentifier.init) ?? frame.libraryPage.map(ObjectIdentifier.init))
        .environment(\.loopAmbientActive, frame.libraryMarqueesEnabled && frame.tab == .library && !library.book.isPresented
          && !library.ui.isSeriesBrowseActive && library.browser == nil && !library.ui.isReading
          && library.home?.saved.isFilterSheetOpen != true)
        .modifier(ReaderDestination(frame: frame, tab: .library))
    } lists: {
      ListsTab(library: library).modifier(ReaderDestination(frame: frame, tab: .lists))
    } journal: {
      JournalHost(frame: frame).modifier(ReaderDestination(frame: frame, tab: .journal))
    } settings: {
      SettingsHost(frame: frame).modifier(ReaderDestination(frame: frame, tab: .settings))
    } search: { _ in
      if let panel = frame.search {
        LibrarySearchPanel(state: panel)
          #if os(iOS)
            .toolbar(.hidden, for: .tabBar)
          #endif
      } else if frame.searchingShelves, let browser = library.browser {
        LibraryShelfItemsBrowser(state: browser)
          .environment(\.libraryMarqueesEnabled, frame.shelfSearchMarqueesEnabled)
      } else if lists.searching, let screen = lists.screen {
        ListsSearchResults(state: screen, contentTopInset: .zero, cover: lists.cover)
      }
    }
    .accessibilityHidden(frame.graph.owner.remoteReaderIssue != nil)
    .overlay {
      if let issue = frame.graph.owner.remoteReaderIssue {
        ReaderRecoveryPage(frame: frame, issue: issue).id(issue.id)
      }
    }
    .background { AddToListPresenter(lists: lists) }
    .background { SaveFiltersDialog(lists: lists, inFilters: false) }
    .appDialog(isPresented: Binding(get: { lists.adding.askingToSave }, set: { _ in }),
               dismissOnOutside: false) {
      AppDialogCard(lists.adding.question, subtitle: lists.adding.summary) {
        EmptyView()
      } actions: {
        AppDialogDismissButton("Discard") { lists.adding.resolve(lists, save: false) }
        AppDialogConfirmButton("Save") { lists.adding.resolve(lists, save: true) }
      }
    }
    .modifier(LibrarySceneStorage(route: library))
    .background { LibraryBookPageHost(route: library, page: library.book) }
    .modifier(LibraryBookZoom())
    .modifier(DownloadsHost(route: library))
    .task(id: shelfItems) {
      do { try await library.resolveShelfBadges(shelfItems) } catch { frame.showFailure(error) }
    }
    .onChange(of: library.browser == nil) {
      if library.browser == nil { frame.searchingShelves = false }
    }
    .onChange(of: frame.graph.tags.sortings) { frame.updateSearch(frame.graph.owner.routeState) }
    .onAppear {
      if frame.page == nil { frame.page = SettingsPage.fromKey(pageKey) }
      if let tagKey, let source = SourceType(rawValue: tagKey) { frame.tagSource = source }
    }
    .onChange(of: frame.page) { pageKey = frame.page?.key }
    .modifier(RestoreAccountOnLeave(page: frame.page, inSettings: frame.tab == .settings) {
      frame.servers(settings: false)
    })
    .onChange(of: frame.tagSource) { tagKey = frame.tagSource.rawValue }
    .environment(\.libraryTagSorting, frame.sorting)
    .environment(\.libraryCoverAsPrinted, frame.graph.owner.routeState.libraryCoverAsPrinted)
    .environment(\.libraryCoverGeneration, frame.generation)
  }
}
