import CoreModel
import FeatureNavigation
import FeatureReaderPreferences
import FeatureTranslation
import SwiftUI
import YabaiUI

/// Mount inside the Settings tab's existing NavigationStack, with `SettingsStep.open(for:)` in its path.
public struct SettingsScreen: View {
  @State private var state: SettingsScreenState
  @State private var live = LiveServers()
  private let route: SettingsRoute
  private let themeMode: ThemeMode
  private let onThemeModeSelected: (ThemeMode) -> Void
  private let sources: [SourceSettingsEntry]
  private let sourceOrder: [SourceType]
  private let onSourceOrderChanged: ([SourceType]) -> Void
  private let panels: [SourceType: [LibraryFilterPanel]]
  private let onLibraryFilterPanelsChanged: (SourceType, [LibraryFilterPanel]) -> Void
  private let syncSettings: SyncSettingsUiState
  private let onRetrySync: () -> Void
  private let onKeepUploadsOnDevice: () -> Void
  private let onLibraryDirectionSelected: (String, ComicReadingDirection) -> Void
  private let onLibraryReaderModeSelected: (String, ComicReaderMode) -> Void
  private let versionName: String
  private let contentTopInset: CGFloat
  private let onScrolledChanged: (Bool) -> Void
  private let catalog: [ReadableItem]
  private let cover: (@MainActor (ReadableItem) -> AnyView)?
  private let tagsPage: SettingsTagsPage?
  private let translationService: TranslationService?

  public init(
    page: SettingsPage?, onPageChanged: @escaping (SettingsPage?) -> Void,
    currentPage: (() -> SettingsPage?)? = nil,
    themeMode: ThemeMode, onThemeModeSelected: @escaping (ThemeMode) -> Void,
    sources: [SourceSettingsEntry], sourceOrder: [SourceType],
    onSourceOrderChanged: @escaping ([SourceType]) -> Void,
    libraryFilterPanelsBySource: [SourceType: [LibraryFilterPanel]],
    onLibraryFilterPanelsChanged: @escaping (SourceType, [LibraryFilterPanel]) -> Void,
    syncSettings: SyncSettingsUiState, onRetrySync: @escaping () -> Void,
    onKeepUploadsOnDevice: @escaping () -> Void,
    onLibraryDirectionSelected: @escaping (String, ComicReadingDirection) -> Void,
    onLibraryReaderModeSelected: @escaping (String, ComicReaderMode) -> Void,
    versionName: String, contentTopInset: CGFloat = 0,
    onScrolledChanged: @escaping (Bool) -> Void = { _ in },
    catalog: [ReadableItem] = [], cover: (@MainActor (ReadableItem) -> AnyView)? = nil,
    tagsPage: SettingsTagsPage? = nil, translationService: TranslationService? = nil,
    state: SettingsScreenState = SettingsScreenState()
  ) {
    _state = State(initialValue: state)
    route = SettingsRoute(page: page, onPageChanged: onPageChanged, current: currentPage)
    self.themeMode = themeMode
    self.onThemeModeSelected = onThemeModeSelected
    // Only the hub needs rail order. Page lookup uses the latest entry and its actions.
    self.sources = sources
    self.sourceOrder = sourceOrder
    self.onSourceOrderChanged = onSourceOrderChanged
    panels = libraryFilterPanelsBySource
    self.onLibraryFilterPanelsChanged = onLibraryFilterPanelsChanged
    self.syncSettings = syncSettings
    self.onRetrySync = onRetrySync
    self.onKeepUploadsOnDevice = onKeepUploadsOnDevice
    self.onLibraryDirectionSelected = onLibraryDirectionSelected
    self.onLibraryReaderModeSelected = onLibraryReaderModeSelected
    self.versionName = versionName
    self.contentTopInset = contentTopInset
    self.onScrolledChanged = onScrolledChanged
    self.catalog = catalog
    self.cover = cover
    self.tagsPage = tagsPage
    self.translationService = translationService
  }

  public var body: some View {
    SettingsPageContainer(page: nil, state: state, contentTopInset: contentTopInset) {
      SettingsHub(
        themeMode: themeMode, sources: servers, sourceOrder: sourceOrder, panels: panels,
        sync: syncSettings, tags: tagsPage?.summary, version: versionName,
        service: translationService, open: route.open)
    }
    .navigationDestination(for: SettingsStep.self) { step in
      switch step {
      case .page: destination(route.first)
      case .child: destination(route.child)
      }
    }
    .feeds(live, sources)
    .onChange(of: route.page, initial: true) { previous, current in
      if let previous, previous != current, previous != current?.parent { state.remove(previous) }
      state.report(current, to: onScrolledChanged)
    }
    .onChange(of: state.scrolled(route.page)) { _, _ in
      state.report(route.page, to: onScrolledChanged)
    }
  }

  private func destination(_ page: SettingsPage?) -> some View {
    SettingsDestination(page: page) { shown in
      SettingsPageContainer(page: shown, state: state, contentTopInset: contentTopInset) {
        content(shown)
      }
    }
  }

  private var sourceSummaries: [SourceType: String] {
    var labels: [SourceType: String] = [:]
    for source in sourceOrder {
      if source == .LOCAL || servers.contains(where: { $0.sourceType == source && $0.connection.hasStoredSession }) {
        labels[source] = SourceBookPreview(source: source, items: catalog).label
      } else {
        labels[source] = "Not connected"
      }
    }
    return labels
  }

  /// The hub too: the Settings tab uncovers it from any page below.
  private var servers: [SourceSettingsEntry] { live.all(sources) }
  private func entry(_ source: SourceType) -> SourceSettingsEntry? { live.entry(source, handed: sources) }

  @ViewBuilder private func detail(_ entry: SourceSettingsEntry, _ topic: SourceTopic) -> some View {
    switch topic {
    case .account:
      SourceAccountPage(entry: entry) {
        guard route.current() == .sourceDetail(entry.sourceType, .account) else { return }
        route.open(.source(entry.sourceType))
      }
    case .covers:
      CoverCachePage(entry: entry, catalog: catalog, cover: cover)
    case .readingDefaults:
      ReadingDefaultsPage(entry: entry, onDirection: onLibraryDirectionSelected, onMode: onLibraryReaderModeSelected)
    }
  }

  @ViewBuilder private func content(_ page: SettingsPage) -> some View {
    switch page {
    case .theme:
      ThemeSettingsPage(mode: themeMode, onSelected: onThemeModeSelected)
    case .source(let source):
      if let entry = entry(source) {
        SourceSettingsPage(entry: entry, catalog: catalog, cover: cover) { route.open(.sourceDetail(source, $0)) }
      }
    case .sourceDetail(let source, let topic):
      if let entry = entry(source) { detail(entry, topic) }
    case .filterChips:
      FilterChipsSettingsPage(
        sourceOrder: sourceOrder, panels: panels,
        onChange: onLibraryFilterPanelsChanged)
    case .tags: tagsPage?.content()
    case .drawerOrder:
      SourceOrderSettingsGroup(
        sourceOrder: sourceOrder, summaries: sourceSummaries, onSourceOrderChanged: onSourceOrderChanged)
    case .syncStatus:
      SyncStatusSettingsPage(
        state: syncSettings, catalog: catalog, cover: cover, retry: onRetrySync, keep: onKeepUploadsOnDevice)
    case .translation:
      if let translationService { TranslationSettingsContent(service: translationService) }
    case .licenses:
      LicensesSettingsPage { route.open(.license($0)) }
    case .license(let name):
      LicenseNoticePage(name: name)
    }
  }
}
