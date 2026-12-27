import AppCore
import CoreModel
import DataRepository
import FeatureLibrary
import FeatureSettings
import SwiftUI
import YabaiUI

extension AppPendingRemoteSyncSummary {
  func toSyncSettingsUiState(_ order: [SourceType]) -> SyncSettingsUiState {
    func row(_ item: AppPendingRemoteSyncItem) -> SyncRow {
      let artifact: SyncArtifact =
        switch item.artifact {
        case .PROGRESS: .progress
        case .JOURNAL_ENTRY: .entry
        case .READING_SESSION: .session
        }
      return (
        item.itemId, item.itemTitle, item.itemSubtitle, item.sourceType, artifact,
        item.state == .FAILED, item.updatedAtEpochMillis
      )
    }
    return FeatureSettings.toSyncSettingsUiState(
      groups: groups.map {
        (
          $0.sourceType, $0.connectivityState, $0.items.map(row),
          $0.lastAttempt?.attemptedAtEpochMillis, $0.lastAttempt?.errorMessage
        )
      }, goneItems: goneItems.map(row), sourceOrder: order, now: currentEpochMillis(),
      zone: .current, locale: .current)
  }
}

extension PhoneFrame {
  func servers(settings: Bool) -> [SourceSettingsEntry] {
    let ui = graph.owner.uiState
    return SourceType.allCases.inRailOrder(ui.sourceOrder).filter { $0 != .LOCAL }.map { source in
      let connection = ui.connection(source)
      let comics = settings && source.profile.capabilities.contains(.COMIC_PAGE_STREAMING)
      return SourceSettingsEntry(
        sourceType: source, connection: connection, actions: actions(source),
        connectivity: ui.sourceConnectivityBySource[source] ?? .Unknown,
        readingDirectionLibraries: comics
          ? buildComicReadingDirectionLibraryRows(
            availableLibraries: connection.availableLibraries,
            preferences: ui.comicReadingDirectionPreferences, sourceType: source) : [],
        readerModeLibraries: comics
          ? buildComicReaderModeLibraryRows(
            availableLibraries: connection.availableLibraries,
            preferences: ui.comicReaderModePreferences,
            sourceType: source) : [], lastSyncedAtEpochMillis: syncTimes[source])
    }
  }

  // The form's Sendable callbacks can arrive outside the actor. Submit edits
  // and Connect to the same serial queue, preserving their order.
  private func actions(_ source: SourceType) -> RemoteSourceSettingsActions {
    let run: @Sendable (@escaping @MainActor @Sendable (AppViewModel) throws -> Void) -> Void = {
      [weak self] action in
      DispatchQueue.main.async {
        guard let self else { return }
        do { try action(self.graph.owner) } catch { self.showFailure(error) }
      }
    }
    var actions = RemoteSourceSettingsActions(
      onDisplayNameChanged: { value in
        run { try $0.onServerDisplayNameChanged(source, displayName: value) }
      },
      onBaseUrlChanged: { value in run { try $0.onServerBaseUrlChanged(source, baseUrl: value) } },
      onBackupBaseUrlChanged: { value in
        run { try $0.onServerBackupBaseUrlChanged(source, backupBaseUrl: value) }
      },
      onUsernameChanged: { value in run { try $0.onServerUsernameChanged(source, username: value) }
      },
      onPasswordChanged: { value in run { try $0.onServerPasswordChanged(source, password: value) }
      },
      onConnect: { completion in
        run {
          do { try $0.connectServer(source, completion: completion) }
          catch { completion(false); throw error }
        }
      },
      onSync: { run { try $0.refreshServerLibrary(source) } },
      onPreloadCovers: { run { try $0.preloadCovers(source) } },
      onRetryFailedCovers: { run { $0.retryFailedCovers(source) } },
      onCancelCoverPreload: { run { $0.cancelCoverPreload(source) } },
      onClearCoverCache: { run { $0.clearCachedCovers(source) } })
    actions.onCancelConnect = { run { try $0.cancelConnect(source) } }
    if source.profile.showsSettingsFastSyncAction {
      actions.onFastSync = { run { try $0.fastSyncServerLibrary(source) } }
    }
    return actions
  }
}

struct SettingsHost: View {
  let frame: PhoneFrame
  @Environment(\.libraryTagSorting) private var sorting
  @State private var summary = "Where Filters shows each tag"
  @State private var summarized: SummaryKey?

  var body: some View {
    let owner = frame.graph.owner
    let ui = owner.uiState
    SettingsScreen(
      page: frame.page,
      onPageChanged: {
        if $0 == .tags && frame.page != .tags { frame.tagSource = ui.selectedSource }
        frame.page = $0
      }, currentPage: { frame.page }, themeMode: ui.themeMode, onThemeModeSelected: owner.onThemeModeSelected,
      sources: frame.servers(settings: true), sourceOrder: ui.sourceOrder,
      onSourceOrderChanged: owner.reorderSources,
      libraryFilterPanelsBySource: Dictionary(
        uniqueKeysWithValues: SourceType.allCases.map {
          (
            $0,
            resolveLibraryFilterPanels(
              sourceType: $0, preferredPanels: ui.libraryFilterPanelsBySource[$0])
          )
        }), onLibraryFilterPanelsChanged: owner.onLibraryFilterPanelsChanged,
      syncSettings: ui.pendingRemoteSyncSummary.toSyncSettingsUiState(ui.sourceOrder),
      onRetrySync: owner.retryPendingRemoteSync,
      onKeepUploadsOnDevice: owner.keepGoneUploadsOnDevice,
      onLibraryDirectionSelected: owner.onLibraryDirectionSelected,
      onLibraryReaderModeSelected: owner.onLibraryReaderModeSelected,
      versionName: Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String
        ?? "",
      catalog: ui.items, cover: frame.library.lists.cover,
      tagsPage: SettingsTagsPage(summary: summary) { TagsHost(frame: frame) },
      translationService: frame.graph.translation
    ).task(latest: SummaryKey(items: sorting.items, sortings: sorting.sortingBySource)) {
      // The task starts again on every visit; the tags are counted again only for another library or other choices.
      let key = SummaryKey(items: sorting.items, sortings: sorting.sortingBySource)
      guard summarized != key else { return }
      let result = await settingsTagsSummary(context: sorting)
      if !Task.isCancelled { summary = result; summarized = key }
    }
  }

  private struct SummaryKey: Equatable {
    let items: [ReadableItem]
    let sortings: ModelOrderedMap<SourceType, LibraryTagSorting>?
  }
}

private struct TagsHost: View {
  let frame: PhoneFrame
  @State var tags: LibraryTagsSettingsState
  init(frame: PhoneFrame) {
    self.frame = frame
    let ui = frame.graph.owner.uiState
    _tags = State(
      initialValue: LibraryTagsSettingsState(
        source: frame.tagSource, sourceOrder: ui.sourceOrder, items: ui.items,
        sortingBySource: frame.graph.tags.sortings, onSourceChanged: { frame.tagSource = $0 },
        onSort: frame.graph.tags.sort))
  }

  var body: some View {
    let owner = frame.graph.owner
    LibraryTagsSettingsContent(state: tags, coverImageUrlProvider: owner.coverImageUrlFor)
      .onLatest(of: owner.uiState.items) { tags.setItems(owner.uiState.items) }
      .onLatest(of: owner.uiState.sourceOrder) { tags.sourceOrder = owner.uiState.sourceOrder }
      .onLatest(of: frame.graph.tags.sortings) { tags.updateSortings(frame.graph.tags.sortings) }
  }
}
