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
  var searchingLists: Bool { library.lists.searching }
  private var closingReader: Task<Void, any Error>?
  /// The page that slid off under a finger, until the app has closed it as well.
  private var slidOff: PhonePage?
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
    search != nil || searchingLists
      ? .search : graph.owner.routeState.topLevel.tab
  }

  var showAddSource: Bool {
    let ui = graph.owner.routeState
    let servers = ui.navigationConnectedServers
    return canAddNavigationSource(connectedServers: servers)
      || servers.contains { ui.connection($0).needsFirstSync(lastSyncedAt: syncTimes[$0]) }
  }

  var libraryPage: LibraryScreenState? {
    library.series?.screen ?? library.home
  }

  var libraryMarqueesEnabled: Bool {
    tab == .library && libraryPage?.deleteImportedItem == nil && libraryContentVisible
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
    libraryPage?.requestScrollToTop()
  }

  func select(_ tab: AppTab) {
    if tab == .search {
      guard self.tab != .search else { return }
      searchSession &+= 1
      switch self.tab {
      case .lists:
        guard !library.lists.state.isEditing else { return }
        library.lists.searching = true
      default: openSearch()
      }
      return
    }
    guard let destination = TopLevelDestination(tab: tab) else { return }
    cancelSearch()
    if tab == .settings { page = nil }
    graph.owner.onTopLevelSelected(destination)
  }

  func closeReader() { leaveReader() }

  @discardableResult private func leaveReader() -> Task<Void, any Error>? {
    if let closingReader { return closingReader }
    guard graph.owner.routeState.isReading else { return nil }
    closingReader = graph.applicationScope.launch { @MainActor [weak self] in
      guard let self else { return }
      defer { self.closingReader = nil }
      try await self.graph.owner.onBackPressed()
    }
    return closingReader
  }

  func openSourceOrder() {
    select(.settings)
    page = .drawerOrder
  }

  /// From the bottom up. A new series waits for its page to be made.
  func pages(_ tab: AppTab) -> [PhonePage] {
    let ui = graph.owner.routeState
    var pages: [PhonePage] = []
    switch tab {
    case .library: if ui.isSeriesBrowseActive && library.ui.isSeriesBrowseActive { pages = [.series] }
    case .lists: if library.lists.editing { pages = [.listEditor] }
    case .settings: pages = SettingsStep.open(for: page).map(PhonePage.settings)
    case .journal, .search: break
    }
    if ui.isReading && ui.topLevel.tab == tab { pages.append(.reader) }
    if let slidOff, pages.last == slidOff { pages.removeLast() }
    return pages
  }

  /// The stack has taken a page away. The app closes it too, and until then the list goes without it: a page still
  /// in the list would come back.
  func keep(_ count: Int, in tab: AppTab) {
    let open = pages(tab)
    guard count < open.count, let top = open.last else { return }
    switch top {
    case .settings: page = count == 0 ? nil : page?.parent
    case .listEditor: library.lists.route.bar.cancelEditing()
    case .series, .reader:
      slidOff = top
      let closing = top == .series ? library.leaveSeries() : leaveReader()
      graph.applicationScope.launch { @MainActor [weak self] in
        defer { self?.slidOff = nil }
        try await closing?.value
      }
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
  @SceneStorage("library_shelves_hidden") private var shelvesHidden = false
  @SceneStorage("settings_page") private var pageKey: String?
  @State private var restoredShelves = false
  @SceneStorage("tags_source") private var tagKey: String?

  // One marker behind the navigation stack survives the push from the Library to a series.
  private var libraryBackground: AnyView? {
    #if os(iOS)
    if frame.libraryMarqueesEnabled && frame.libraryPage?.input.foldPage != nil {
      return AnyView(LibraryStatusBar())
    }
    #endif
    return nil
  }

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
      searchPrompt: lists.searching ? "Search lists" : "Search library",
      usesNativeSearchField: lists.searching,
      dockVisible: !library.ui.isReading && frame.search == nil && !(frame.tab == .library && frame.libraryPage?.hideTabBar == true)
        && !(frame.tab == .lists && (lists.editing || lists.state.selection != nil || lists.state.bookSelection != nil)),
      // Choosing books of a list happens in the row over them, so the covers keep their places beside the rail.
      railStays: frame.tab == .lists && lists.state.bookSelection != nil && !lists.editing
        && !library.ui.isReading && frame.search == nil,
      railSources: railSources, onLibraryReselected: frame.reselectLibrary, libraryBackground: libraryBackground,
      path: frame.path
    ) {
      LibraryHost(frame: frame)
        // The native tab bar owns this transition. Do not animate the
        // returning Library's safe-area and lazy grid layout a second time.
        .transaction(value: frame.tab) { $0.disablesAnimations = true }
        .environment(\.libraryMarqueesEnabled, frame.libraryMarqueesEnabled)
        .environment(\.libraryFrontScreen, frame.libraryPage.map(ObjectIdentifier.init))
        .modifier(PhonePages(frame: frame))
    } lists: {
      ListsTab(library: library, isFront: frame.tab == .lists).modifier(PhonePages(frame: frame))
    } journal: {
      JournalHost(frame: frame).modifier(PhonePages(frame: frame))
    } settings: {
      SettingsHost(frame: frame).modifier(PhonePages(frame: frame))
    } search: { _ in
      if let panel = frame.search {
        LibrarySearchPanel(state: panel)
          #if os(iOS)
            .toolbar(.hidden, for: .tabBar)
          #endif
      } else if lists.searching, let screen = lists.screen {
        ListsSearchResults(state: screen, contentTopInset: .zero, cover: lists.cover)
      }
    }
    .onLatest(of: library.shelves.hidden, initial: true) { _, value in
      if !restoredShelves {
        restoredShelves = true
        library.shelves.hidden = shelvesHidden
      } else {
        shelvesHidden = value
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
    .task(latest: shelfItems) {
      do { try await library.resolveShelfBadges(shelfItems) } catch { frame.showFailure(error) }
    }
    .onLatest(of: frame.graph.tags.sortings) { frame.updateSearch(frame.graph.owner.routeState) }
    .onAppear {
      if frame.page == nil { frame.page = SettingsPage.fromKey(pageKey) }
      if let tagKey, let source = SourceType(rawValue: tagKey) { frame.tagSource = source }
    }
    .onLatest(of: frame.page) { pageKey = frame.page?.key }
    .modifier(RestoreAccountOnLeave(page: frame.page, inSettings: frame.tab == .settings) {
      frame.servers(settings: false)
    })
    .onLatest(of: frame.tagSource) { tagKey = frame.tagSource.rawValue }
    .environment(\.libraryTagSorting, frame.sorting)
    .environment(\.libraryCoverAsPrinted, frame.graph.owner.routeState.libraryCoverAsPrinted)
    .environment(\.libraryCoverGeneration, frame.generation)
  }
}
