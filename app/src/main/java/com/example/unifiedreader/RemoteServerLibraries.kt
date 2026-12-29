package com.example.unifiedreader

import com.example.unifiedreader.core.model.Library
import com.example.unifiedreader.core.model.runSuspendCatching
import com.example.unifiedreader.feature.settings.RemoteSourceConnectionUiState
import java.util.logging.Logger
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.launch

/** The full list stays available even when only some libraries are synced. */
internal class RemoteServerLibraries(
    remote: RemoteSource,
    lists: RemoteSourceLibraryLists,
    private val covers: RemoteCoverController,
    private val times: SourceSyncTimeStore,
) {
    private val remoteSession = remote.sessionFlow
    private val source = remote.sourceType
    private val libraryLists = lists.takeIf { SourceCapability.LIBRARY_LIST in remote.capabilities }
    val management = remote.libraryManagement.takeIf { libraryLists != null }
    private var revision = 0L
    var saved: List<Library> = emptyList()
        private set

    suspend fun restore(session: StoredSourceSession?, form: RemoteSourceConnectionForm, update: AppUiStateUpdater) {
        val lists = libraryLists ?: return
        if (session == null) {
            saved = emptyList()
            return
        }
        val before = revision
        val cached = lists.libraryCacheStore.getCachedLibraries(source, session.baseUrl, session.username)
        if (before != revision) return
        saved = cached
        if (cached.isEmpty()) return
        form.update(update) { connection ->
            val same = connection.hasStoredSession && connection.baseUrl == session.baseUrl && connection.username == session.username
            if (same) connection.copy(availableLibraries = cached) else connection
        }
    }

    suspend fun select(ids: Set<String>) = runSuspendCatching { checkNotNull(management).select(ids) }.isSuccess

    fun remove(form: RemoteSourceConnectionForm, provider: AppUiStateProvider, update: AppUiStateUpdater, scope: CoroutineScope) {
        val current = form.connection(provider())
        if (!current.hasStoredSession || current.isConnecting || current.isRemoving || !current.coverPreload.canClearCache) return
        form.update(update) { it.copy(isRemoving = true, message = null, isError = false, password = "") }
        scope.launch {
            val result = runSuspendCatching { clearServer() }
            form.update(update) { connection ->
                if (result.isSuccess) RemoteSourceConnectionUiState(source, isSessionKnown = true)
                else connection.copy(isRemoving = false, message = "Couldn’t remove the server. Try again.", isError = true)
            }
        }
    }

    private suspend fun clearServer() {
        val session = checkNotNull(remoteSession.value)
        val lists = checkNotNull(libraryLists)
        revision++
        covers.resetSource(source)
        lists.libraryCacheStore.replaceCachedLibraries(source, session.baseUrl, session.username, emptyList())
        lists.pageCacheController.clearSourcePageCache(source)
        checkNotNull(management).removeServer()
        saved = emptyList()
        times.clear(source)
    }

    /** Saves the library list a sign-in or sync returned, and drops cached pages that may be stale. */
    suspend fun remember(
        request: SourceSyncRequest,
        libraries: List<Library>,
        clearPages: Boolean,
    ) {
        val lists = libraryLists ?: return
        revision++
        saved = libraries
        runSuspendCatching {
            lists.libraryCacheStore.replaceCachedLibraries(
                sourceType = source,
                baseUrl = request.baseUrl,
                username = request.username,
                libraries = libraries,
            )
        }.onFailure { error ->
            Logger.getLogger("RemoteSourceConnection").warning("Could not cache $source libraries (${error.javaClass.simpleName})")
        }
        if (clearPages) lists.pageCacheController.clearSourcePageCache(source)
    }
}
