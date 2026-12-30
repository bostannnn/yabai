package com.example.unifiedreader

import com.example.unifiedreader.core.model.Library
import com.example.unifiedreader.core.model.LibrarySyncState
import com.example.unifiedreader.core.model.SourceType
import com.example.unifiedreader.core.model.profile
import com.example.unifiedreader.feature.settings.RemoteSourceConnectionUiState
import com.example.unifiedreader.feature.settings.ServerConnectionAction
import com.example.unifiedreader.feature.settings.syncProgressFillAfter
import kotlinx.coroutines.flow.StateFlow

/** Server-owned connection and sync policy, usable in a Map<SourceType, RemoteSource>. */
interface RemoteSource {
    val sourceType: SourceType
    val capabilities: Set<SourceCapability> get() = sourceType.profile.capabilities
    val sessionFlow: StateFlow<StoredSourceSession?>
    val libraryManagement: RemoteLibraryManagement? get() = null
    val syncStartProgress: SourceSyncProgress
    val name: String get() = RemoteSourceConnectionUiState(sourceType).displayName

    /** The library's in-place refresh can be lighter than Settings' full sync. */
    val libraryRefreshAction: ServerConnectionAction get() = ServerConnectionAction.Sync

    /** Series selections to close when a successful sync opens this source's library. */
    val seriesToCloseOnSync: Set<SourceType> get() = emptySet()

    fun prepareConnect(connection: RemoteSourceConnectionUiState): RemoteSourcePreparation
    fun prepareRefresh(connection: RemoteSourceConnectionUiState): RemoteSourcePreparation
    fun refreshedConnectionState(connection: RemoteSourceConnectionUiState): RemoteSourceConnectionUiState

    suspend fun executeConnect(preparation: RemoteSourcePreparation.Ready): SourceConnectExecutionResult =
        preparation.executeConnect()

    suspend fun executeSync(
        preparation: RemoteSourcePreparation.Ready,
        action: ServerConnectionAction,
        clearCoverState: suspend () -> Unit,
        onProgress: (SourceSyncProgress) -> Unit,
    ): SourceSyncExecutionResult = preparation.executeSync(action, clearCoverState, onProgress)

    fun progressAfter(current: Float?, reported: Float?): Float? = syncProgressFillAfter(current, reported)
    fun syncingMessage(action: ServerConnectionAction): String = "Syncing $name library."
    fun missingSessionMessage(action: ServerConnectionAction): String = "Connect to $name before syncing the library."
}

/** Listing libraries alone does not mean the syncer can restrict its writes to a selection. */
interface RemoteLibraryManagement {
    val refreshOnOpen: Boolean get() = false
    suspend fun loadLibraries(): List<Library>
    suspend fun select(ids: Set<String>)
    suspend fun showSeries(libraryId: String, grouped: Boolean) = Unit
}

/** Choice and sync time belong to this particular server, even when its address changes. */
interface LibrarySyncSession : StoredSourceSession {
    val librarySync: LibrarySyncState
    val lastFullSyncAt: Long? get() = null
    val libraryCacheKey: String get() = username
}
