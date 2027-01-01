package com.example.unifiedreader

import android.util.Log
import com.example.unifiedreader.core.model.FormatType
import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.core.model.SourceType
import com.example.unifiedreader.core.model.isSeriesContainer
import com.example.unifiedreader.feature.library.LibraryScrollPosition
import com.example.unifiedreader.feature.reader.core.ReaderOpenFailure
import com.example.unifiedreader.feature.reader.core.ReaderOpenMode
import com.example.unifiedreader.feature.reader.core.ReaderWorkCoordinator
import javax.inject.Inject
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.currentCoroutineContext
import kotlinx.coroutines.ensureActive
import kotlinx.coroutines.launch
import kotlinx.coroutines.withTimeoutOrNull

class AppReaderCoordinator @Inject constructor(
    private val libraryProgressRefreshCoordinator: AppLibraryProgressRefreshCoordinator,
    private val catalogStateCoordinator: AppCatalogStateCoordinator,
    private val syncItemProgressUseCase: SyncItemProgressUseCase,
    private val pendingProgressFlushCoordinator: AppPendingProgressFlushCoordinator,
    private val nextItemResolver: AppReaderNextItemResolver,
    private val readableItemLookup: ReadableItemLookup,
    private val readableAccessResolver: ReadableAccessResolver,
    private val remoteSourceConnectivityPolicy: RemoteSourceConnectivityPolicy,
    private val remoteReaderContentPreparer: RemoteReaderContentPreparer,
    private val readerWorkCoordinator: ReaderWorkCoordinator = ReaderWorkCoordinator(),
) {
    private var readerSelectionRequestId = 0
    private val libraryScrollPositionByContext =
        object : LinkedHashMap<String, LibraryScrollPosition>(LIBRARY_SCROLL_POSITION_CACHE_LIMIT, 0.75f, true) {
            override fun removeEldestEntry(
                eldest: MutableMap.MutableEntry<String, LibraryScrollPosition>,
            ): Boolean = size > LIBRARY_SCROLL_POSITION_CACHE_LIMIT
        }

    fun onTopLevelSelected(
        destination: TopLevelDestination,
        updateState: AppUiStateUpdater,
    ) {
        readerSelectionRequestId++
        updateState { state ->
            state.copy(
                readerOpenIssue = null,
                topLevel = destination,
                selectedReaderOpenMode = ReaderOpenMode.Default,
                selectedReaderItem = state.selectedReaderItem.takeIf { state.selectedItemId != null },
            )
        }
    }

    fun onLibrarySourceSelected(
        sourceType: SourceType,
        updateState: AppUiStateUpdater,
    ) {
        readerSelectionRequestId++
        updateState { state ->
            state.copy(
                readerOpenIssue = null,
                topLevel = TopLevelDestination.Library,
                selectedSource = sourceType,
                selectedItemId = null,
                activeReader = null,
                selectedReaderOpenMode = ReaderOpenMode.Default,
                selectedReaderItem = null,
                selectedSeriesKeys = emptyMap(),
            )
        }
    }

    fun onItemSelected(
        item: ReadableItem,
        updateState: AppUiStateUpdater,
        scope: CoroutineScope,
        refreshProgress: () -> Unit,
        onSyncFailures: (List<SourceProgressSyncFailure>) -> Unit,
        selectedReaderItem: ReadableItem? = null,
        openMode: ReaderOpenMode = ReaderOpenMode.Default,
        skipProgressSyncBeforeOpen: Boolean = false,
    ) {
        val requestId = ++readerSelectionRequestId
        updateState { state ->
            val issue = state.readerOpenIssue
            if (issue == null || (issue.retrying && issue.request.item.id == item.id)) state else state.copy(readerOpenIssue = null)
        }
        if (item.isSeriesContainer()) {
            updateState { state ->
                state.copy(
                    selectedSeriesKeys = item.remoteId?.let { mapOf(item.sourceType to it) }.orEmpty(),
                    selectedItemId = null,
                    activeReader = null,
                    selectedReaderOpenMode = ReaderOpenMode.Default,
                    selectedReaderItem = null,
                    readerCompletionState = null,
                )
            }
            refreshProgress()
            return
        }
        val request = ReaderOpenRequest(item, selectedReaderItem, openMode, skipProgressSyncBeforeOpen)
        val accessDecision = readableAccessResolver.resolve(item)
        val hasProgressSync = !skipProgressSyncBeforeOpen && syncItemProgressUseCase.hasSyncFor(item)
        selectedReaderItem?.let { retainedItem ->
            pendingProgressFlushCoordinator.retainProgressItem(retainedItem)
        }
        refreshProgress()
        when (accessDecision) {
            ReadableAccessDecision.LocalFile -> {
                openReader(
                    item = item,
                    selectedReaderItem = selectedReaderItem,
                    openMode = openMode,
                    updateState = updateState,
                )
                return
            }

            ReadableAccessDecision.DownloadedRemoteFile -> {
                val open = { openReader(item, selectedReaderItem, openMode, updateState) }
                if (!hasProgressSync || !remoteSourceConnectivityPolicy.canAttemptDownloadedProgressSync(item.sourceType)) {
                    open()
                    return
                }
                // The EPUB and PDF readers restore their position once and ignore a later pull, so they
                // open after it (bounded); comics follow a pull that lands after they open.
                val pullFirst = item.format == FormatType.EPUB || item.format == FormatType.PDF
                if (!pullFirst) open()
                scope.launch {
                    withTimeoutOrNull(DOWNLOADED_PROGRESS_PULL_BEFORE_OPEN_MILLIS) {
                        syncProgressForDownloadedItem(item, requestId, refreshProgress, onSyncFailures)
                    }
                    if (pullFirst && readerSelectionRequestId == requestId) open()
                }
                return
            }

            ReadableAccessDecision.PrepareRemoteFile -> {
                scope.launch {
                    if (!hasProgressSync || syncForRemoteOpen(request, requestId, updateState, refreshProgress, onSyncFailures)) {
                        prepareRemoteFileAndOpen(request, requestId, updateState, refreshProgress, scope)
                    }
                }
                return
            }

            is ReadableAccessDecision.BlockedRemoteUnavailable -> {
                val error = RemoteSourceUnavailableException(accessDecision.sourceType)
                onSyncFailures(listOf(SourceProgressSyncFailure(accessDecision.sourceType, error)))
                showOpenIssue(request, error, updateState, reportedSync = true)
                return
            }

            ReadableAccessDecision.RemoteStream -> Unit
        }
        if (hasProgressSync) {
            scope.launch {
                if (!syncForRemoteOpen(request, requestId, updateState, refreshProgress, onSyncFailures)) return@launch
                openReader(
                    item = item,
                    selectedReaderItem = selectedReaderItem,
                    openMode = openMode,
                    updateState = updateState,
                )
            }
        } else {
            openReader(
                item = item,
                selectedReaderItem = selectedReaderItem,
                openMode = openMode,
                updateState = updateState,
            )
        }
    }

    private suspend fun prepareRemoteFileAndOpen(
        request: ReaderOpenRequest,
        requestId: Int,
        updateState: AppUiStateUpdater,
        refreshProgress: () -> Unit,
        scope: CoroutineScope,
    ) {
        val result = remoteReaderContentPreparer.prepare(request.item)
        if (result == RemoteReaderContentPreparationResult.Ready) {
            catalogStateCoordinator.refreshDownloads(scope, updateState, setOf(request.item.id))
        }
        if (readerSelectionRequestId != requestId) return
        when (result) {
            RemoteReaderContentPreparationResult.Ready -> {
                refreshProgress()
                openReader(request.item, request.retainedItem, request.openMode, updateState)
            }
            is RemoteReaderContentPreparationResult.Failure ->
                showOpenIssue(request, result.failure.throwable, updateState)
        }
    }

    private suspend fun syncForRemoteOpen(
        request: ReaderOpenRequest,
        requestId: Int,
        updateState: AppUiStateUpdater,
        refreshProgress: () -> Unit,
        onSyncFailures: (List<SourceProgressSyncFailure>) -> Unit,
    ): Boolean {
        val failures = syncProgressBeforeOpen(request.item)
        if (readerSelectionRequestId != requestId) return false
        val error = failures.firstOrNull()?.throwable
        val failure = error?.readerOpenFailure(request.item.sourceType)
        val rejected = failure is ReaderOpenFailure.ServerNotConnected
        if (!rejected) onSyncFailures(failures)
        refreshProgress()
        val blocked = rejected || failure is ReaderOpenFailure.ServerUnreachable
        if (blocked && error != null) showOpenIssue(request, error, updateState, reportedSync = !rejected)
        return !blocked
    }

    private fun showOpenIssue(
        request: ReaderOpenRequest,
        error: Throwable,
        updateState: AppUiStateUpdater,
        reportedSync: Boolean = false,
    ) {
        val failure = error.readerOpenFailure(request.item.sourceType)
        updateState { state ->
            val noticeId = state.progressSyncNotice?.id.takeIf { reportedSync }
            state.copy(readerOpenIssue = ReaderOpenIssue(request, failure, noticeId))
        }
    }

    fun retryOpen(
        issue: ReaderOpenIssue?,
        updateState: AppUiStateUpdater,
        scope: CoroutineScope,
        probe: suspend (SourceType) -> RemoteSourceConnectivityProbeResult,
        resume: (ReaderOpenRequest) -> Unit,
    ) {
        if (issue == null || issue.retrying) return
        val requestId = ++readerSelectionRequestId
        updateState { it.copy(readerOpenIssue = issue.copy(retrying = true)) }
        scope.launch {
            val source = issue.request.item.sourceType
            val blocked = readableAccessResolver.resolve(issue.request.item) is ReadableAccessDecision.BlockedRemoteUnavailable
            val failure = if (blocked) probe(source).openFailure(source) else null
            if (readerSelectionRequestId != requestId) return@launch
            if (failure == null) {
                resume(issue.request)
            } else {
                updateState { it.copy(readerOpenIssue = issue.copy(failure = failure, retrying = false)) }
            }
        }
    }

    private suspend fun syncProgressForDownloadedItem(
        item: ReadableItem,
        requestId: Int,
        refreshProgress: () -> Unit,
        onSyncFailures: (List<SourceProgressSyncFailure>) -> Unit,
    ) {
        val failure = syncProgressBeforeOpen(item).firstOrNull()
        if (readerSelectionRequestId != requestId) return
        when {
            failure == null -> refreshProgress()
            !failure.throwable.isRemoteServerAddressRetryableFailure() -> onSyncFailures(listOf(failure))
        }
    }

    private suspend fun syncProgressBeforeOpen(
        item: ReadableItem,
    ): List<SourceProgressSyncFailure> = syncItemProgressUseCase(item).fold(
        onSuccess = {
            remoteSourceConnectivityPolicy.recordProgressSyncSuccess(item.sourceType)
            emptyList()
        },
        onFailure = { throwable ->
            if (throwable.isRemoteServerAddressRetryableFailure()) {
                Log.w(LOG_TAG, "Unable to reach ${item.sourceType} before opening ${item.id}.", throwable)
            }
            remoteSourceConnectivityPolicy.recordProgressSyncFailure(item.sourceType, throwable)
            listOf(
                SourceProgressSyncFailure(
                    sourceType = item.sourceType,
                    throwable = throwable,
                ),
            )
        },
    )

    fun libraryScrollPositionFor(
        contextKey: String,
    ): LibraryScrollPosition = libraryScrollPositionByContext[contextKey] ?: LibraryScrollPosition()

    fun onLibraryScrollPositionChanged(
        contextKey: String,
        position: LibraryScrollPosition,
    ) {
        if (libraryScrollPositionByContext[contextKey] == position) return
        libraryScrollPositionByContext[contextKey] = position
    }

    fun clearLibraryScrollPosition(
        contextKey: String,
    ) {
        libraryScrollPositionByContext.remove(contextKey)
    }

    fun onBackPressed(
        stateProvider: AppUiStateProvider,
        updateState: AppUiStateUpdater,
        scope: CoroutineScope,
        catalogItemsProvider: () -> List<ReadableItem>,
        refreshProgress: () -> Unit,
        onSyncFailures: (List<SourceProgressSyncFailure>) -> Unit,
    ) {
        readerSelectionRequestId++
        val state = stateProvider()
        if (state.readerOpenIssue != null) {
            updateState { it.copy(readerOpenIssue = null) }
            return
        }
        val wasReaderOpen = state.activeReader != null && state.selectedItem != null
        updateState {
            when {
                it.activeReader != null -> it.copy(
                    activeReader = null,
                    selectedItemId = null,
                    selectedReaderOpenMode = ReaderOpenMode.Default,
                    selectedReaderItem = null,
                    readerCompletionState = null,
                )
                it.selectedSeriesKeys.isNotEmpty() -> it.copy(
                    selectedSeriesKeys = it.selectedSeriesKeys - SourceType.entries.first { source ->
                        source in it.selectedSeriesKeys
                    },
                )
                it.selectedItemId != null -> it.copy(selectedItemId = null)
                else -> it
            }
        }
        if (wasReaderOpen) {
            pendingProgressFlushCoordinator.flushPendingProgress(
                catalogItems = catalogItemsProvider(),
                selectedItem = state.selectedItem,
                scope = scope,
                onSyncFailures = onSyncFailures,
                isLeavingReader = true,
            )
        }
        refreshProgress()
    }

    fun onReaderNextRequested(
        stateProvider: AppUiStateProvider,
        updateState: AppUiStateUpdater,
        scope: CoroutineScope,
        refreshProgress: () -> Unit,
        onSyncFailures: (List<SourceProgressSyncFailure>) -> Unit,
    ) {
        refreshProgress()
        val state = stateProvider()
        val currentItem = state.selectedItem ?: return
        val requestId = ++readerSelectionRequestId
        scope.launch {
            val nextItem = nextUnread(state, currentItem) ?: return@launch
            if (!stillReading(requestId, currentItem.id, stateProvider())) return@launch
            onItemSelected(
                item = nextItem,
                updateState = updateState,
                scope = scope,
                refreshProgress = refreshProgress,
                onSyncFailures = onSyncFailures,
                openMode = ReaderOpenMode.StartFromBeginning,
            )
        }
    }

    fun onReaderCompletionRequested(
        stateProvider: AppUiStateProvider,
        updateState: AppUiStateUpdater,
        scope: CoroutineScope,
        refreshProgress: () -> Unit,
    ) {
        refreshProgress()
        val state = stateProvider()
        if (state.readerCompletionState != null) return
        val currentItem = state.selectedItem ?: return
        val requestId = ++readerSelectionRequestId
        scope.launch {
            val nextItem = nextUnread(state, currentItem)
            if (!stillReading(requestId, currentItem.id, stateProvider())) return@launch
            updateState {
                if (it.readerCompletionState != null) it
                else it.copy(readerCompletionState = AppReaderCompletionState(currentItem.id, nextItem?.id))
            }
        }
    }

    private suspend fun stillReading(requestId: Int, itemId: String, state: AppUiState): Boolean {
        currentCoroutineContext().ensureActive()
        return requestId == readerSelectionRequestId && state.activeReader != null && state.selectedItemId == itemId
    }

    /** Bound the lookup to the list or series. Imported list entries only exist in the fallback catalog. */
    private suspend fun nextUnread(state: AppUiState, current: ReadableItem): ReadableItem? {
        val order = state.readerCompletionOrder(current.id)
        val candidates = if (order.isNotEmpty()) {
            listCompletionCandidates(readableItemLookup.getItemsByIds(order), state.items, order)
        } else {
            readableItemLookup.getSeriesMemberItems(current)
        }
        return nextItemResolver.nextUnreadAfter(current, candidates, order)
    }

    fun dismissReaderCompletion(
        updateState: AppUiStateUpdater,
    ) {
        readerSelectionRequestId++
        updateState { it.copy(readerCompletionState = null) }
    }

    fun startReaderCompletionNextItem(
        stateProvider: AppUiStateProvider,
        updateState: AppUiStateUpdater,
        scope: CoroutineScope,
        refreshProgress: () -> Unit,
        onSyncFailures: (List<SourceProgressSyncFailure>) -> Unit,
    ) {
        val state = stateProvider()
        val completion = state.readerCompletionState ?: return
        val nextItemId = completion.nextItemId ?: return
        val requestId = ++readerSelectionRequestId
        scope.launch {
            val nextItem = readableItemLookup.getItemById(nextItemId)
                ?: state.items.firstOrNull { item -> item.id == nextItemId }
                ?: return@launch
            val latest = stateProvider()
            if (!stillReading(requestId, completion.itemId, latest) || latest.readerCompletionState != completion) return@launch
            updateState { it.copy(readerCompletionState = null) }
            onItemSelected(
                item = nextItem,
                updateState = updateState,
                scope = scope,
                refreshProgress = refreshProgress,
                onSyncFailures = onSyncFailures,
                openMode = ReaderOpenMode.StartFromBeginning,
            )
        }
    }

    fun refreshProgress(
        scope: CoroutineScope,
        stateProvider: AppUiStateProvider,
        updateState: AppUiStateUpdater,
        refreshDownloadedRemoteItemIds: (List<ReadableItem>) -> Unit,
    ) = libraryProgressRefreshCoordinator.refresh(scope, stateProvider, updateState, refreshDownloadedRemoteItemIds)

    fun observeDirtyProgress(
        scope: CoroutineScope,
        catalogItemsProvider: () -> List<ReadableItem>,
        stateProvider: AppUiStateProvider,
        onSyncFailures: (List<SourceProgressSyncFailure>) -> Unit,
        onPendingRemoteSyncSummaryChanged: (AppPendingRemoteSyncSummary) -> Unit,
    ) = pendingProgressFlushCoordinator.observeDirtyProgress(
        scope = scope,
        catalogItemsProvider = catalogItemsProvider,
        stateProvider = stateProvider,
        onSyncFailures = onSyncFailures,
        onPendingRemoteSyncSummaryChanged = onPendingRemoteSyncSummaryChanged,
    )

    fun flushPendingProgress(
        catalogItems: List<ReadableItem>,
        selectedItem: ReadableItem?,
        scope: CoroutineScope,
        onSyncFailures: (List<SourceProgressSyncFailure>) -> Unit,
    ) = pendingProgressFlushCoordinator.flushPendingProgress(
        catalogItems = catalogItems,
        selectedItem = selectedItem,
        scope = scope,
        onSyncFailures = onSyncFailures,
    )

    suspend fun recordRemoteSyncAttempt(
        attemptedSourceTypes: Set<SourceType>,
        failures: List<SourceProgressSyncFailure>,
        attemptedItems: List<ReadableItem> = emptyList(),
    ) = pendingProgressFlushCoordinator.recordRemoteSyncAttempt(
        attemptedSourceTypes = attemptedSourceTypes,
        failures = failures,
        attemptedItems = attemptedItems,
    )

    private fun openReader(
        item: ReadableItem,
        selectedReaderItem: ReadableItem?,
        openMode: ReaderOpenMode,
        updateState: AppUiStateUpdater,
    ) {
        readerWorkCoordinator.notifyReaderOpening(item.id)
        updateState { state ->
            state.copy(
                readerOpenIssue = null,
                selectedItemId = item.id,
                activeReader = item.format,
                selectedReaderOpenMode = openMode,
                selectedReaderItem = selectedReaderItem,
                readerCompletionState = null,
            )
        }
    }
}

private const val LIBRARY_SCROLL_POSITION_CACHE_LIMIT = 64
private const val DOWNLOADED_PROGRESS_PULL_BEFORE_OPEN_MILLIS = 2_000L
private const val LOG_TAG = "UnifiedReader"
