package com.example.unifiedreader

import android.net.Uri
import androidx.compose.runtime.derivedStateOf
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.setValue
import androidx.compose.runtime.snapshotFlow
import androidx.compose.runtime.structuralEqualityPolicy
import androidx.lifecycle.ViewModel
import androidx.lifecycle.viewModelScope
import androidx.paging.PagingData
import kotlinx.coroutines.flow.Flow
import kotlinx.coroutines.flow.SharingStarted
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.distinctUntilChanged
import kotlinx.coroutines.flow.first
import kotlinx.coroutines.flow.stateIn
import com.example.unifiedreader.core.model.LibraryFilterState
import com.example.unifiedreader.core.model.LibraryFilterPanel
import com.example.unifiedreader.core.model.LibrarySortMode
import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.core.model.SourceConnectivityState
import com.example.unifiedreader.core.model.SourceType
import com.example.unifiedreader.core.model.displayName
import com.example.unifiedreader.data.repository.JournalEntrySaveUseCase
import com.example.unifiedreader.feature.downloads.DownloadEntriesSnapshot
import com.example.unifiedreader.feature.downloads.DownloadQueueActionResult
import com.example.unifiedreader.journal.JournalItemRef
import com.example.unifiedreader.journal.JournalRepository
import com.example.unifiedreader.feature.library.LibraryCoverImageVariant
import com.example.unifiedreader.feature.library.LibraryScrollPosition
import com.example.unifiedreader.feature.navigation.SourceOrderMoveDirection
import com.example.unifiedreader.feature.reader.comics.ComicPageSource
import com.example.unifiedreader.feature.reader.comics.ComicReaderPreferencesStore
import com.example.unifiedreader.feature.reader.comics.ComicReaderProgressStore
import com.example.unifiedreader.feature.reader.core.ReaderScreenFactory
import com.example.unifiedreader.feature.reader.preferences.ComicReaderMode
import com.example.unifiedreader.feature.reader.preferences.ComicReadingDirection
import com.example.unifiedreader.feature.reader.core.ReaderSessionStore
import com.example.unifiedreader.feature.reader.core.ReaderWorkCoordinator
import com.example.unifiedreader.feature.settings.ThemeMode
import com.example.unifiedreader.ui.components.AppToastIcon
import com.example.unifiedreader.ui.components.AppToastState
import dagger.hilt.android.lifecycle.HiltViewModel
import javax.inject.Inject
import kotlin.jvm.JvmSuppressWildcards
import kotlinx.coroutines.CoroutineStart
import kotlinx.coroutines.Job
import kotlinx.coroutines.launch

@HiltViewModel
class AppViewModel @Inject constructor(
    private val navigationController: AppNavigationController,
    private val activeRouteStore: AppActiveRouteStore,
    private val initialUiStateFactory: AppInitialUiStateFactory,
    private val libraryBrowseController: AppLibraryBrowseController,
    private val settingsController: AppSettingsController,
    private val remoteDownloadController: AppRemoteDownloadController,
    private val catalogStateCoordinator: AppCatalogStateCoordinator,
    private val libraryActionsCoordinator: AppLibraryActionsCoordinator,
    private val libraryReadStatusController: AppLibraryReadStatusController,
    private val comicReadingDirectionController: AppComicReadingDirectionController,
    private val comicReaderModeController: AppComicReaderModeController,
    private val readerCoordinator: AppReaderCoordinator,
    private val remoteSourcesCoordinator: AppRemoteSourcesCoordinator,
    private val remoteSourceConnectivityStartupCoordinator: RemoteSourceConnectivityStartupCoordinator,
    private val remoteSourceConnectivityPolicy: RemoteSourceConnectivityPolicy,
    private val appNetworkChangeCoordinator: AppNetworkChangeCoordinator,
    private val progressSyncNoticeController: AppProgressSyncNoticeController,
    journalEntrySaveUseCase: JournalEntrySaveUseCase,
    private val keepUploadsOnDeviceUseCase: KeepUploadsOnDeviceUseCase,
    private val journalRepository: JournalRepository,
    private val progressSyncStartupRetryCoordinator: AppProgressSyncStartupRetryCoordinator,
    private val coverPreloadController: AppCoverPreloadController,
    private val comicPageSourceCacheController: ComicPageSourceCacheController,
    val comicPageSource: ComicPageSource,
    val comicReaderProgressStore: ComicReaderProgressStore,
    val comicReaderPreferencesStore: ComicReaderPreferencesStore,
    val readerSessionStore: ReaderSessionStore,
    val readerFactories: List<@JvmSuppressWildcards ReaderScreenFactory>,
    val readerWorkCoordinator: ReaderWorkCoordinator,
    private val libraryStateRecomputeCoordinator: AppLibraryStateRecomputeCoordinator,
    private val coldStartLibraryViewCoordinator: AppColdStartLibraryViewCoordinator,
    private val libraryGridPager: LibraryGridPager,
    private val pagedWindowBadgeResolver: AppPagedWindowBadgeResolver,
    seriesStackResolver: AppSeriesStackResolver? = null,
    seriesDownloadSize: AppSeriesDownloadSize? = null,
    private val libraryAutoRefreshCoordinator: AppLibraryAutoRefreshCoordinator,
) : ViewModel() {
    internal val seriesStacks: SeriesStackResolver? = seriesStackResolver?.let { it::resolve }
    internal val seriesSizeOf: suspend (List<ReadableItem>) -> Long? = { seriesDownloadSize?.of(it) }
    var uiState by mutableStateOf(initialUiStateFactory.create())
        private set
    // The cover folders are listed while the library is read, so the first grid finds its covers in memory.
    // Nothing waits for it: a cover the list has not reached yet arrives through the usual request.
    internal val initialCoverWarmup = libraryActionsCoordinator.prepareCoverSource(uiState.selectedSource)
    var downloadsSnapshot by mutableStateOf(DownloadEntriesSnapshot(emptyList()))
        private set
    var isDownloadsSheetVisible by mutableStateOf(false)
        private set
    /** The app's toasts; every screen and sheet shows them through `LocalAppToastState`. */
    val toasts = AppToastState()
    private val journalActions = AppJournalActions(journalRepository, journalEntrySaveUseCase, viewModelScope, toasts::show)
    private var downloadNotice: DownloadNotice? = null
    private var lastDownloadedAvailabilitySignature: Set<String>? = null

    init {
        viewModelScope.launch { remoteSourceConnectivityStartupCoordinator.checkConfiguredSources() }
        remoteSourcesCoordinator.initialize(::updateUiState)
        settingsController.restoreState(updateState = ::updateUiState)
        libraryBrowseController.restoreState(updateState = ::updateUiState)
        coldStartLibraryViewCoordinator.restore(viewModelScope, uiState.selectedSource, ::updateUiState)
        // Show shelves from the DB as soon as reading progress is loaded, instead of waiting for the
        // whole catalog to hydrate into memory. (No reading progress -> no shelves anyway.)
        viewModelScope.launch {
            readerSessionStore.progressByItemIdFlow.first { progress -> progress.isNotEmpty() }
            if (!uiState.isSelectedSourceHydrated) {
                libraryStateRecomputeCoordinator.seedColdStartShelves(viewModelScope) { nextState ->
                    uiState = nextState
                    activeRouteStore.save(nextState.toActiveRouteSnapshot())
                }
            }
        }
        observeAppState()
        coldStartLibraryViewCoordinator.startCapture(viewModelScope, snapshotFlow { uiState })
        viewModelScope.launch { refreshAfterSyncs(snapshotFlow { uiState }, ::refreshProgress) }
        viewModelScope.launch { initialUiStateFactory.hydrateAfterInitialState() }
        viewModelScope.launch { libraryGridPager.rebuildGridRootsIfEmpty() }
    }

    private val libraryGridPagingCache = LibraryGridPagingCache(viewModelScope, libraryGridPager)

    /** Paged library grid for [source] in [sortMode]; consumed while [LibraryPagingFeature.isPageable] holds. */
    fun libraryGridPagingData(
        source: SourceType,
        sortMode: LibrarySortMode,
        filters: LibraryFilterState,
    ): Flow<PagingData<ReadableItem>> = libraryGridPagingCache.pagingData(source, sortMode, filters)

    /**
     * Resolves the paged grid's per-card badges (read/progress, rating, download status) for the roots
     * currently on screen, from bounded sources, so they paint with the grid instead of ~1s after.
     * Reads [uiState] fresh (not a captured composition snapshot) for the current source, ratings, and
     * in-flight downloads. Only invoked on the paged path; see [AppPagedWindowBadgeResolver].
     */
    suspend fun resolvePagedWindowBadges(
        rootItems: List<ReadableItem>,
    ): com.example.unifiedreader.feature.library.LibraryWindowBadges {
        val state = uiState
        return pagedWindowBadgeResolver.resolve(
            source = state.selectedSource,
            rootItems = rootItems,
            ratingByItemId = state.journalRatingByItemId(),
            downloadingItemIds = state.downloadingRemoteItemIds,
        )
    }

    /**
     * The SQL-computed alphabet rail (present letters + their grid offsets) for a paged rail sort, so
     * the paged grid can render + jump the A–Z rail without the in-memory ordered list. Empty for the
     * rail-less sorts. Reads the current source from [uiState].
     */
    fun pagedAlphabetSections(
        sortMode: com.example.unifiedreader.core.model.LibrarySortMode,
    ): kotlinx.coroutines.flow.Flow<List<com.example.unifiedreader.core.model.LibraryAlphabetSection>> =
        libraryGridPager.alphabetSections(uiState.selectedSource, sortMode)

    internal fun onFirstDraw() = libraryStateRecomputeCoordinator.warmup.start(viewModelScope)

    fun onTopLevelSelected(destination: TopLevelDestination) {
        pendingBookOpen?.cancel()
        readerCoordinator.onTopLevelSelected(
            destination = destination,
            updateState = ::updateUiState,
        )
    }

    fun openLibrarySource(sourceType: SourceType) {
        pendingBookOpen?.cancel()
        readerCoordinator.onLibrarySourceSelected(
            sourceType = sourceType,
            updateState = ::updateUiState,
        )
    }

    fun onSourceSelected(sourceType: SourceType) {
        openLibrarySource(sourceType)
    }

    fun moveSourceUp(sourceType: SourceType) {
        navigationController.moveSource(
            currentState = uiState,
            updateState = ::updateUiState,
            scope = viewModelScope,
            sourceType = sourceType,
            direction = SourceOrderMoveDirection.Up,
        )
    }

    fun reorderSources(sourceOrder: List<SourceType>) {
        navigationController.reorderSources(
            currentState = uiState,
            updateState = ::updateUiState,
            scope = viewModelScope,
            sourceOrder = sourceOrder,
        )
    }

    fun recordConnectedSources(connectedSources: Set<SourceType>) {
        navigationController.recordConnectedSources(uiState, ::updateUiState, connectedSources)
    }

    fun moveSourceDown(sourceType: SourceType) {
        navigationController.moveSource(
            currentState = uiState,
            updateState = ::updateUiState,
            scope = viewModelScope,
            sourceType = sourceType,
            direction = SourceOrderMoveDirection.Down,
        )
    }

    fun onLibraryFiltersChanged(
        filters: LibraryFilterState,
        sourceType: SourceType? = null,
        persist: Boolean = true,
    ) {
        libraryBrowseController.onLibraryFiltersChanged(
            currentState = uiState,
            updateState = ::updateUiState,
            filters = filters,
            ofLibrary = sourceType,
            saveIn = viewModelScope.takeIf { persist },
        )
    }

    fun onLibrarySearchQueryChanged(query: String) {
        libraryBrowseController.onLibrarySearchQueryChanged(
            currentState = uiState,
            updateState = ::updateUiState,
            query = query,
        )
    }

    fun clearLibraryFilters() {
        if (uiState.selectedLibraryFilters.isEmpty) return
        libraryBrowseController.clearLibraryFilters(
            currentState = uiState,
            updateState = ::updateUiState,
            scope = viewModelScope,
        )
    }

    fun onLibrarySortModeChanged(sortMode: LibrarySortMode) {
        libraryBrowseController.onLibrarySortModeChanged(
            currentState = uiState,
            updateState = ::updateUiState,
            scope = viewModelScope,
            sortMode = sortMode,
        )
        readerCoordinator.clearLibraryScrollPosition(uiState.libraryScrollContextKey)
        updateUiState { state ->
            state.copy(libraryScrollToTopRequest = state.libraryScrollToTopRequest + 1L)
        }
    }

    fun onLibraryGridCellSizeChanged(gridCellSizeDp: Int) {
        libraryBrowseController.onLibraryGridCellSizeChanged(
            updateState = ::updateUiState,
            scope = viewModelScope,
            gridCellSizeDp = gridCellSizeDp,
        )
    }

    fun onLibraryFadeReadItemsChanged(fadeReadItems: Boolean) {
        libraryBrowseController.onLibraryFadeReadItemsChanged(
            updateState = ::updateUiState,
            scope = viewModelScope,
            fadeReadItems = fadeReadItems,
        )
    }

    fun onLibraryCoverAsPrintedChanged(coverAsPrinted: Boolean) {
        libraryBrowseController.onLibraryCoverAsPrintedChanged(::updateUiState, viewModelScope, coverAsPrinted)
    }

    fun onLibraryFilterPanelsChanged(
        sourceType: SourceType,
        panels: List<LibraryFilterPanel>,
    ) {
        libraryBrowseController.onLibraryFilterPanelsChanged(
            currentState = uiState,
            updateState = ::updateUiState,
            scope = viewModelScope,
            sourceType = sourceType,
            panels = panels,
        )
    }

    private var pendingBookOpen: Job? = null

    fun onItemSelected(item: ReadableItem) {
        onListItemSelected(item, listContext = null)
    }

    fun openListSeries(series: ReadableItem) {
        updateUiState { state -> state.openedFromList(series) }
        onItemSelected(series)
    }

    /** A book opened from a list: with a [listContext], Read next follows the list instead of the series. */
    fun onListItemSelected(item: ReadableItem, listContext: AppReaderListContext?) {
        pendingBookOpen?.cancel()
        pendingBookOpen = viewModelScope.launch(start = CoroutineStart.UNDISPATCHED) {
            remoteDownloadController.removals.await(item.id)
            updateUiState { state -> state.copy(readerListContext = listContext) }
            readerCoordinator.onItemSelected(
                item = item,
                updateState = ::updateUiState,
                scope = viewModelScope,
                refreshProgress = ::refreshProgress,
                onSyncFailures = ::reportProgressSyncFailures,
                selectedReaderItem = null,
            )
        }
    }

    /** The list a book was opened from, put back after the app was stopped while that book was open. */
    fun restoreReaderListContext(listContext: AppReaderListContext) {
        updateUiState { state ->
            if (state.readerListContext == null && state.selectedItemId in listContext.itemIds) state.copy(readerListContext = listContext) else state
        }
    }

    fun onLibraryDirectionSelected(
        libraryId: String,
        direction: ComicReadingDirection,
    ) {
        comicReadingDirectionController.onLibraryDirectionSelected(
            scope = viewModelScope,
            libraryId = libraryId,
            direction = direction,
        )
    }

    fun onSeriesDirectionSelected(
        item: ReadableItem,
        direction: ComicReadingDirection,
    ) {
        comicReadingDirectionController.onSeriesDirectionSelected(
            scope = viewModelScope,
            item = item,
            direction = direction,
        )
    }

    private val directionPreferences by derivedStateOf(structuralEqualityPolicy()) { uiState.comicReadingDirectionPreferences }

    fun seriesReadingDirectionFor(item: ReadableItem): ComicReadingDirection? =
        comicReadingDirectionController.effectiveSeriesDirection(item, directionPreferences)

    fun onLibraryReaderModeSelected(
        libraryId: String,
        mode: ComicReaderMode,
    ) {
        comicReaderModeController.onLibraryModeSelected(
            scope = viewModelScope,
            libraryId = libraryId,
            mode = mode,
        )
    }

    fun onSeriesReaderModeSelected(
        item: ReadableItem,
        mode: ComicReaderMode,
    ) {
        comicReaderModeController.onSeriesModeSelected(
            scope = viewModelScope,
            item = item,
            mode = mode,
        )
    }

    fun seriesReaderModeFor(
        item: ReadableItem,
    ): ComicReaderMode? = comicReaderModeController.effectiveSeriesMode(
        item = item,
        currentPreferences = uiState.comicReaderModePreferences,
    )

    fun libraryScrollPositionFor(contextKey: String): LibraryScrollPosition {
        return readerCoordinator.libraryScrollPositionFor(contextKey)
    }

    fun onLibraryScrollPositionChanged(
        contextKey: String,
        position: LibraryScrollPosition,
    ) {
        readerCoordinator.onLibraryScrollPositionChanged(
            contextKey = contextKey,
            position = position,
        )
    }

    fun coverImageUrlFor(
        item: ReadableItem,
        variant: LibraryCoverImageVariant,
    ): String? {
        return libraryActionsCoordinator.coverImageUrlFor(item, variant)
    }

    fun prepareCoverSource(
        sourceType: SourceType,
    ) {
        libraryActionsCoordinator.prepareCoverSource(sourceType)
    }

    fun coverPrefetchKeyFor(
        item: ReadableItem,
        variant: LibraryCoverImageVariant,
    ): String? {
        return libraryActionsCoordinator.coverPrefetchKeyFor(item, variant)
    }

    /** Ticks when covers are reset or refreshed; the library asks again for the covers on screen. */
    val coverResetGeneration: StateFlow<Long>
        get() = libraryActionsCoordinator.coverResetGeneration

    fun ensureCoverCached(
        item: ReadableItem,
        variant: LibraryCoverImageVariant,
    ) {
        libraryActionsCoordinator.ensureCoverCached(
            item = item,
            variant = variant,
            scope = viewModelScope,
            onError = {},
        )
    }

    fun onLibraryViewportScrollingChanged(
        isScrolling: Boolean,
    ) {
        libraryActionsCoordinator.onLibraryViewportScrollingChanged(isScrolling)
    }

    fun retryReaderOpen() = readerCoordinator.retryOpen(
        issue = uiState.readerOpenIssue,
        updateState = ::updateUiState,
        scope = viewModelScope,
        probe = remoteSourceConnectivityStartupCoordinator::retrySource,
    ) { request ->
        readerCoordinator.onItemSelected(
            item = request.item,
            selectedReaderItem = request.retainedItem,
            openMode = request.openMode,
            skipProgressSyncBeforeOpen = request.skipProgressSync,
            updateState = ::updateUiState,
            scope = viewModelScope,
            refreshProgress = ::refreshProgress,
            onSyncFailures = ::reportProgressSyncFailures,
        )
    }

    fun onBackPressed() {
        pendingBookOpen?.cancel()
        if (uiState.readerOpenIssue == null) trimReaderCachesBeforeLeavingReader()
        readerCoordinator.onBackPressed(
            stateProvider = { uiState },
            updateState = ::updateUiState,
            scope = viewModelScope,
            catalogItemsProvider = catalogStateCoordinator::catalogItems,
            refreshProgress = ::refreshProgress,
            onSyncFailures = ::reportProgressSyncFailures,
        )
    }

    fun onReaderNextRequested() {
        readerCoordinator.onReaderNextRequested(
            stateProvider = { uiState },
            updateState = ::updateUiState,
            scope = viewModelScope,
            refreshProgress = ::refreshProgress,
            onSyncFailures = ::reportProgressSyncFailures,
        )
    }

    fun onReaderCompletionRequested() {
        readerCoordinator.onReaderCompletionRequested(
            stateProvider = { uiState },
            updateState = ::updateUiState,
            scope = viewModelScope,
            refreshProgress = ::refreshProgress,
        )
    }

    fun dismissReaderCompletion() {
        readerCoordinator.dismissReaderCompletion(updateState = ::updateUiState)
    }

    fun startReaderCompletionNextItem() {
        readerCoordinator.startReaderCompletionNextItem(
            stateProvider = { uiState },
            updateState = ::updateUiState,
            scope = viewModelScope,
            refreshProgress = ::refreshProgress,
            onSyncFailures = ::reportProgressSyncFailures,
        )
    }

    fun refreshProgress() {
        readerCoordinator.refreshProgress(
            scope = viewModelScope,
            stateProvider = { uiState },
            updateState = ::updateUiState,
            refreshDownloadedRemoteItemIds = { items ->
                catalogStateCoordinator.refreshDownloadedRemoteItemIdsAsync(
                    scope = viewModelScope,
                    stateProvider = { uiState },
                    updateState = ::updateUiState,
                    items = items,
                )
            },
        )
    }

    fun flushPendingRemoteProgress() {
        readerCoordinator.flushPendingProgress(
            catalogItems = catalogStateCoordinator.catalogItems(),
            selectedItem = uiState.selectedItem,
            scope = viewModelScope,
            onSyncFailures = ::reportProgressSyncFailures,
        )
    }

    fun onAppStopped() {
        activeRouteStore.save(uiState.toActiveRouteSnapshot())
        flushPendingRemoteProgress()
        // Writes already run on the store's own scope, which outlives this stop; this only makes sure
        // they are drained, without holding the main thread on Room I/O.
        readerSessionStore.requestFlushPendingWrites()
        comicPageSourceCacheController.clearReaderMemoryCaches()
    }

    fun onTrimMemory(
        level: Int,
    ) {
        val request = readerMemoryTrimRequestForAndroid(
            level = level,
            retention = activeReaderPageCacheRetention(),
        ) ?: return
        comicPageSourceCacheController.trimReaderMemoryCaches(request)
    }

    private fun activeReaderPageCacheRetention(): ReaderPageCacheRetention? {
        val item = uiState.selectedItem?.takeIf { uiState.activeReader != null } ?: return null
        val pages = comicPageSource.getPages(item)
        return readerPageCacheRetentionFor(
            item = item,
            pages = pages,
            currentPageIndex = comicReaderProgressStore.loadPage(item),
        )
    }

    private fun trimReaderCachesBeforeLeavingReader() {
        if (uiState.activeReader == null || uiState.selectedItem == null) return
        val request = ReaderMemoryTrimRequest.dropPreviewsAndDistantPages(
            retention = activeReaderPageCacheRetention(),
        )
        comicPageSourceCacheController.trimReaderMemoryCaches(request)
    }

    internal val additionalUploads = settingsController.uploads(viewModelScope, toasts)

    fun retryPendingRemoteSync() { retryPendingRemoteSync(uiState.pendingRemoteSyncSummary) }

    /** Settings › Reading progress sync: Keep on this device, for the books no longer in the library. */
    fun keepGoneUploadsOnDevice() {
        val itemIds = uiState.pendingRemoteSyncSummary.goneItemIds
        if (itemIds.isEmpty()) return
        viewModelScope.launch { keepUploadsOnDeviceUseCase(itemIds) }
    }

    private fun retryPendingRemoteSync(
        pendingRemoteSyncSummary: AppPendingRemoteSyncSummary,
        extraSourceTypes: Set<SourceType> = emptySet(),
        flushAfterProbe: Boolean = true,
    ) {
        val pendingSourceTypes = pendingRemoteSyncSummary.groups
            .mapTo(linkedSetOf(), AppPendingRemoteSyncSourceGroup::sourceType)
            .also { sourceTypes -> sourceTypes += extraSourceTypes }
            .filter { sourceType -> sourceType != SourceType.LOCAL }
            .toSet()
        if (pendingSourceTypes.isEmpty()) return
        viewModelScope.launch {
            val probeFailures = pendingSourceTypes.mapNotNull { sourceType ->
                when (val result = remoteSourceConnectivityStartupCoordinator.retrySource(sourceType)) {
                    RemoteSourceConnectivityProbeResult.NoHealthCheck,
                    RemoteSourceConnectivityProbeResult.NotConfigured,
                    RemoteSourceConnectivityProbeResult.Online -> null
                    is RemoteSourceConnectivityProbeResult.Offline -> SourceProgressSyncFailure(
                        sourceType = sourceType,
                        throwable = result.throwable,
                    )
                    is RemoteSourceConnectivityProbeResult.Failed -> SourceProgressSyncFailure(
                        sourceType = sourceType,
                        throwable = result.throwable,
                    )
                }
            }
            if (probeFailures.isNotEmpty()) {
                readerCoordinator.recordRemoteSyncAttempt(
                    attemptedSourceTypes = probeFailures.mapTo(mutableSetOf(), SourceProgressSyncFailure::sourceType),
                    failures = probeFailures,
                )
            }
            if (flushAfterProbe) {
                readerCoordinator.flushPendingProgress(
                    catalogItems = catalogStateCoordinator.catalogItems(),
                    selectedItem = uiState.selectedItem,
                    scope = viewModelScope,
                    onSyncFailures = ::reportProgressSyncFailures,
                )
            }
        }
    }

    fun onDeleteImportedItem(item: ReadableItem) {
        viewModelScope.launch {
            if (deleteImportedItem(item)) toasts.show(AppToasts.removedFromLibrary(item))
        }
    }

    val bookImport = LocalBookImport()

    fun onDocumentImported(uri: Uri) {
        viewModelScope.launch { bookImport.read(uri, toasts, ::importDocument) }
    }

    fun onDownloadRemoteItem(item: ReadableItem) = remoteDownloadController.onDownloadRemoteItem(
        stateProvider = { uiState },
        updateState = ::updateUiState,
        scope = viewModelScope,
        item = item,
        canScheduleSource = remoteSourceConnectivityPolicy::canScheduleDownload,
        onResult = ::showDownloadResult,
    )

    fun onDownloadRemoteItems(items: List<ReadableItem>) = remoteDownloadController.onDownloadRemoteItems(
        stateProvider = { uiState },
        updateState = ::updateUiState,
        scope = viewModelScope,
        items = items,
        canScheduleSource = remoteSourceConnectivityPolicy::canScheduleDownload,
        onResult = ::showDownloadResult,
    )

    /** Downloads queued by a list that keeps its next books downloaded: no toast, it happens on its own. */
    fun onKeepDownloaded(items: List<ReadableItem>) = remoteDownloadController.onDownloadRemoteItems(
        stateProvider = { uiState },
        updateState = ::updateUiState,
        scope = viewModelScope,
        items = items,
        canScheduleSource = remoteSourceConnectivityPolicy::canScheduleDownload,
    )

    /** "Download again" from a reader whose downloaded file is gone or broken. */
    suspend fun onDownloadAgain(item: ReadableItem) = remoteDownloadController.onDownloadAgain(
        stateProvider = { uiState },
        updateState = ::updateUiState,
        scope = viewModelScope,
        item = item,
        canScheduleSource = remoteSourceConnectivityPolicy::canScheduleDownload,
        onResult = ::showDownloadResult,
    )

    private fun showDownloadResult(result: DownloadQueueActionResult) {
        val notice = AppToasts.download(result, onView = ::showDownloadsSheet)
        if (notice.icon == AppToastIcon.Download) {
            if (isDownloadsSheetVisible) return
            val shortcut = DownloadNotice(notice, result.entryId)
            if (shortcut.hasEnded(downloadsSnapshot)) return
            downloadNotice = shortcut
        }
        toasts.show(notice)
    }

    fun onDeleteRemoteLocalFile(item: ReadableItem) {
        remoteDownloadController.onDeleteRemoteLocalFile(
            stateProvider = { uiState },
            updateState = ::updateUiState,
            scope = viewModelScope,
            item = item,
            callbacks = AppRemoteDownloadController.RemovalCallbacks(appNetworkChangeCoordinator::isNetworkAvailable, toasts::show),
        )
    }

    fun onSetReadStatus(item: ReadableItem, markAsRead: Boolean) = onSetReadStatus(listOf(item), markAsRead)
    fun onReadAgain(item: ReadableItem) = libraryReadStatusController.readAgain(item, viewModelScope, toasts::show)
    fun onSetReadStatus(items: List<ReadableItem>, markAsRead: Boolean) {
        libraryReadStatusController.setReadStatus(items, markAsRead, journalActions.writes, viewModelScope) { message ->
            refreshProgress()
            toasts.show(message)
        }
    }

    fun dismissProgressSyncNotice(noticeId: Long) {
        progressSyncNoticeController.dismissNotice(
            noticeId = noticeId,
            stateProvider = { uiState },
            updateState = ::updateUiState,
        )
    }

    fun showDownloadsSheet() {
        // The queue is visible. Its View shortcut would cover Stop or Retry.
        downloadNotice?.let { toasts.dismiss(it.message) }
        downloadNotice = null
        isDownloadsSheetVisible = true
    }

    fun hideDownloadsSheet() {
        isDownloadsSheetVisible = false
    }

    fun cancelDownload(entryId: String) {
        remoteDownloadController.cancelDownload(
            scope = viewModelScope,
            entryId = entryId,
        )
    }

    fun retryDownload(entryId: String) = remoteDownloadController.retryDownload(
        scope = viewModelScope,
        entryId = entryId,
        canScheduleSource = remoteSourceConnectivityPolicy::canScheduleDownload,
    )

    fun removeDownload(entryId: String) = remoteDownloadController.removeDownload(scope = viewModelScope, entryId = entryId)

    fun clearCompletedDownloads() = remoteDownloadController.clearCompletedDownloads(viewModelScope)

    val downloadDeletionGeneration get() = remoteDownloadController.deletionGeneration
    suspend fun queuedFiles(snapshot: DownloadEntriesSnapshot) = remoteDownloadController.queuedFiles(snapshot)

    fun openDownloadedEntry(entryId: String) {
        pendingBookOpen?.cancel()
        pendingBookOpen = viewModelScope.launch {
            val item = remoteDownloadController.resolveOpenItem(entryId) ?: return@launch
            val catalogItem = uiState.items.firstOrNull { catalogEntry -> catalogEntry.id == item.id }
            hideDownloadsSheet()
            readerCoordinator.onItemSelected(
                item = catalogItem ?: item,
                updateState = ::updateUiState,
                scope = viewModelScope,
                refreshProgress = ::refreshProgress,
                onSyncFailures = ::reportProgressSyncFailures,
                selectedReaderItem = item.takeIf { catalogItem == null },
            )
        }
    }

    fun onThemeModeSelected(themeMode: ThemeMode) {
        settingsController.onThemeModeSelected(
            currentState = uiState,
            updateState = ::updateUiState,
            scope = viewModelScope,
            themeMode = themeMode,
        )
    }

    fun saveJournalEntry(
        item: JournalItemRef,
        rating: Int?,
        reviewText: String,
    ) = journalActions.save(item, rating, reviewText)

    fun deleteItemJournal(itemId: String) = journalActions.delete(itemId)

    fun onServerDisplayNameChanged(source: SourceType, displayName: String) {
        remoteSourcesCoordinator.onServerDisplayNameChanged(source, displayName, ::updateUiState)
    }

    fun onServerBaseUrlChanged(source: SourceType, baseUrl: String) {
        remoteSourcesCoordinator.onServerBaseUrlChanged(
            source = source,
            baseUrl = baseUrl,
            updateState = ::updateUiState,
        )
    }

    fun onServerBackupBaseUrlChanged(source: SourceType, backupBaseUrl: String) {
        remoteSourcesCoordinator.onServerBackupBaseUrlChanged(
            source = source,
            backupBaseUrl = backupBaseUrl,
            updateState = ::updateUiState,
        )
    }

    fun onServerUsernameChanged(source: SourceType, username: String) {
        remoteSourcesCoordinator.onServerUsernameChanged(
            source = source,
            username = username,
            updateState = ::updateUiState,
        )
    }

    fun onServerPasswordChanged(source: SourceType, password: String) {
        remoteSourcesCoordinator.onServerPasswordChanged(
            source = source,
            password = password,
            updateState = ::updateUiState,
        )
    }

    internal fun serverLibraryActions(source: SourceType) =
        remoteSourcesCoordinator.libraryActions(source, { uiState }, ::updateUiState, viewModelScope)

    fun cancelConnect(source: SourceType) = remoteSourcesCoordinator.cancelConnect(source, ::updateUiState)

    fun connectServer(source: SourceType) {
        remoteSourcesCoordinator.connectServer(
            source = source,
            stateProvider = { uiState },
            updateState = ::updateUiState,
            scope = viewModelScope,
        )
    }

    fun retrySelectedSourceConnection() {
        val sourceType = uiState.selectedSource
        if (!remoteSourceConnectivityPolicy.canRunExplicitProbe(sourceType)) return
        viewModelScope.launch {
            remoteSourceConnectivityStartupCoordinator.retrySource(sourceType, askedByUser = true)
        }
    }

    fun refreshSelectedRemoteLibrary() {
        remoteSourcesCoordinator.refreshSelectedRemoteLibrary(
            stateProvider = { uiState },
            updateState = ::updateUiState,
            scope = viewModelScope,
        )
    }

    /** The library is on screen: it refreshes by itself when its server last synced a while ago. */
    fun onLibraryShown() {
        libraryAutoRefreshCoordinator.refreshIfDue(uiState, ::refreshSelectedRemoteLibrary)
    }

    fun refreshServerLibrary(source: SourceType) {
        remoteSourcesCoordinator.refreshServerLibrary(
            source = source,
            stateProvider = { uiState },
            updateState = ::updateUiState,
            scope = viewModelScope,
        )
    }

    fun fastSyncServerLibrary(source: SourceType) {
        remoteSourcesCoordinator.fastSyncServerLibrary(
            source = source,
            stateProvider = { uiState },
            updateState = ::updateUiState,
            scope = viewModelScope,
        )
    }

    fun preloadCovers(sourceType: SourceType) {
        coverPreloadController.preloadCovers(
            sourceType = sourceType,
            stateProvider = { uiState },
            updateState = ::updateUiState,
            scope = viewModelScope,
        )
    }

    fun retryFailedCovers(sourceType: SourceType) {
        coverPreloadController.retryFailedCovers(
            sourceType = sourceType,
            stateProvider = { uiState },
            updateState = ::updateUiState,
            scope = viewModelScope,
        )
    }

    fun cancelCoverPreload(sourceType: SourceType) {
        coverPreloadController.cancelPreload(
            sourceType = sourceType,
            updateState = ::updateUiState,
        )
    }

    fun clearCachedCovers(sourceType: SourceType) {
        coverPreloadController.clearCachedCovers(
            sourceType = sourceType,
            updateState = ::updateUiState,
            scope = viewModelScope,
        )
    }

    internal suspend fun importDocument(uri: Uri): ReadableItem? {
        val result = libraryActionsCoordinator.importDocument(uri)
        val importedItem = result.importedItem
        catalogStateCoordinator.updateLibraryState(
            currentState = uiState.copy(topLevel = if (importedItem != null) TopLevelDestination.Library else uiState.topLevel),
            updateState = ::updateUiState,
            selectedSource = importedItem?.sourceType ?: uiState.selectedSource,
            selectedItemId = importedItem?.id,
            activeReader = importedItem?.format,
        )
        return importedItem
    }

    internal suspend fun deleteImportedItem(item: ReadableItem): Boolean {
        val result = libraryActionsCoordinator.deleteImportedItem(item)
        val removed = result.removed
        val isDeletedSelection = removed && uiState.selectedItemId == item.id
        catalogStateCoordinator.updateLibraryState(
            currentState = uiState,
            updateState = ::updateUiState,
            selectedSource = uiState.selectedSource,
            selectedItemId = if (isDeletedSelection) null else uiState.selectedItemId,
            activeReader = if (isDeletedSelection) null else uiState.activeReader,
        )
        return removed
    }

    private fun observeAppState() {
        comicReadingDirectionController.observePreferences(
            scope = viewModelScope,
            updateState = ::updateUiState,
        )
        comicReaderModeController.observePreferences(
            scope = viewModelScope,
            updateState = ::updateUiState,
        )
        remoteSourcesCoordinator.observeStoredSessions(
            scope = viewModelScope,
            stateProvider = { uiState },
            updateState = ::updateUiState,
        )
        viewModelScope.launch {
            remoteSourceConnectivityPolicy.reachabilityFlow.collect { connectivityBySource ->
                updateUiState { it.copy(sourceConnectivityBySource = connectivityBySource) }
                libraryActionsCoordinator.onCoverConnectivityChanged()
                remoteDownloadController.scheduleQueuedDownloads(
                    scope = viewModelScope,
                    canScheduleSource = remoteSourceConnectivityPolicy::canScheduleDownload,
                )
            }
        }
        viewModelScope.launch {
            remoteSourceConnectivityStartupCoordinator.sourceErrorsFlow.collect { errorsBySource ->
                if (errorsBySource.isEmpty()) return@collect
                updateUiState { state ->
                    state.withStartupSourceErrors(errorsBySource)
                }
            }
        }
        readerCoordinator.observeDirtyProgress(
            scope = viewModelScope,
            catalogItemsProvider = catalogStateCoordinator::catalogItems,
            stateProvider = { uiState },
            onSyncFailures = ::reportProgressSyncFailures,
            onPendingRemoteSyncSummaryChanged = { summary ->
                updateUiState { state ->
                    state.copy(pendingRemoteSyncSummary = summary)
                }
            },
        )
        viewModelScope.launch {
            appNetworkChangeCoordinator.observeNewConnections {
                val unavailableSourceTypes = remoteSourceConnectivityPolicy.reachabilityFlow.value
                    .unavailableRemoteSourceTypes()
                if (unavailableSourceTypes.isEmpty()) return@observeNewConnections
                retryPendingRemoteSync(
                    pendingRemoteSyncSummary = uiState.pendingRemoteSyncSummary,
                    extraSourceTypes = unavailableSourceTypes,
                    flushAfterProbe = true,
                )
            }
        }
        progressSyncStartupRetryCoordinator.retryAfterHydration(
            scope = viewModelScope,
            onSyncFailures = ::reportProgressSyncFailures,
            onSyncAttempt = readerCoordinator::recordRemoteSyncAttempt,
        )
        catalogStateCoordinator.observeCatalog(
            scope = viewModelScope,
            stateProvider = { uiState },
            updateState = ::updateUiState,
        )
        viewModelScope.launch {
            remoteDownloadController.observeEntries().collect { snapshot ->
                downloadsSnapshot = snapshot
                downloadNotice?.takeIf { it.hasEnded(snapshot) }?.let {
                    toasts.dismiss(it.message)
                    downloadNotice = null
                }
                updateUiState { state ->
                    state.copy(
                        downloadingRemoteItemIds = snapshot.activeTrackedItemIds,
                    )
                }
                val previous = lastDownloadedAvailabilitySignature
                val signature = snapshot.completionSignature
                if (previous != signature) {
                    lastDownloadedAvailabilitySignature = signature
                    catalogStateCoordinator.refreshDownloadedRemoteItemIdsAsync(
                        viewModelScope, { uiState }, ::updateUiState, uiState.items,
                        completedItemIds = snapshot.newlyCompletedItemIds(previous, signature),
                    )
                }
            }
        }
        viewModelScope.launch {
            journalRepository.observeWriteState().collect { snapshot ->
                updateUiState { state ->
                    state.copy(journalSnapshot = snapshot)
                }
            }
        }
    }

    /**
     * The full journal snapshot (stats/timelines/summaries + catalog join), null until the first
     * one is built. This is expensive, so the shell only wires the lightweight
     * [JournalRepository.observeWriteState] into [uiState]; the shell collects this while it is on
     * screen once the library has loaded (so the Journal tab opens on a finished snapshot), and the
     * last snapshot is kept for [JournalSnapshotKeepAliveMillis] after, which a reader outlasts. The
     * books are matched to the catalog already in [uiState], not to a fresh read of the stored one.
     */
    val journalFullSnapshotFlow: StateFlow<com.example.unifiedreader.journal.JournalSnapshot?> =
        journalRepository.observeSnapshotForCatalog(
            catalogItems = androidx.compose.runtime.snapshotFlow { uiState.items }.distinctUntilChanged(),
        ).stateIn(viewModelScope, SharingStarted.WhileSubscribed(JournalSnapshotKeepAliveMillis), null)

    private fun updateUiState(
        transform: (AppUiState) -> AppUiState,
    ) {
        libraryStateRecomputeCoordinator.updateState(
            currentState = uiState,
            transform = { state -> transform(state).withSeriesFiltersApart() },
            scope = viewModelScope,
            publishState = { nextState ->
                uiState = nextState
                activeRouteStore.save(nextState.toActiveRouteSnapshot())
            },
        )
    }

    private fun reportProgressSyncFailures(
        failures: List<SourceProgressSyncFailure>,
    ) {
        progressSyncNoticeController.reportFailures(
            failures = failures,
            updateState = ::updateUiState,
        )
    }
}

private fun Map<SourceType, SourceConnectivityState>.unavailableRemoteSourceTypes(): Set<SourceType> {
    return entries.mapNotNullTo(linkedSetOf()) { (sourceType, state) ->
        sourceType.takeIf {
            sourceType != SourceType.LOCAL && state == SourceConnectivityState.Offline
        }
    }
}

private fun AppUiState.withStartupSourceErrors(
    errorsBySource: Map<SourceType, Throwable>,
): AppUiState {
    return orderedRemoteConnections().fold(this) { state, connection ->
        val source = connection.source
        val throwable = errorsBySource[source] ?: return@fold state
        state.withConnection(
            source,
            connection.copy(message = "Unable to check ${source.displayName()}: ${throwable.userFacingMessage()}", isError = true),
        )
    }
}

/** How long the journal tab's full snapshot is kept after the tab is left. */
private const val JournalSnapshotKeepAliveMillis = 2 * 60_000L
