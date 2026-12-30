package com.example.unifiedreader

import com.example.unifiedreader.core.model.Library
import com.example.unifiedreader.core.model.runSuspendCatching
import com.example.unifiedreader.feature.settings.LibraryPickerRequest
import com.example.unifiedreader.feature.settings.ServerLibraryActions
import java.util.logging.Logger
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Job
import kotlinx.coroutines.launch

/** The full list stays available even when only some libraries are synced. */
internal class RemoteServerLibraries(
    remote: RemoteSource,
    lists: RemoteSourceLibraryLists,
) {
    private val remoteSession = remote.sessionFlow
    private val source = remote.sourceType
    private val libraryLists = lists.takeIf { SourceCapability.LIBRARY_LIST in remote.capabilities }
    val management = remote.libraryManagement.takeIf { libraryLists != null }
    private var revision = 0L
    private var owner: Pair<String, String>? = null
    private var pickerOwner: Pair<String, String>? = null
    private var known: List<Library> = emptyList()
    val saved: List<Library>
        get() {
            val current = remoteSession.value ?: return emptyList()
            return if (owner == current.listOwner()) known else emptyList()
        }

    private fun keep(session: StoredSourceSession?, libraries: List<Library>) {
        owner = session?.listOwner()
        known = libraries
    }

    suspend fun restore(session: StoredSourceSession?, form: RemoteSourceConnectionForm, update: AppUiStateUpdater) {
        val lists = libraryLists ?: return
        if (session == null) {
            keep(null, emptyList())
            return
        }
        val before = revision
        val cached = runSuspendCatching {
            lists.libraryCacheStore.getCachedLibraries(source, session.baseUrl, session.cacheKey())
        }.getOrNull().orEmpty()
        if (before == revision && cached.isNotEmpty()) {
            keep(session, cached)
            form.update(update) { connection ->
                val same = connection.hasStoredSession && connection.baseUrl == session.baseUrl && connection.username == session.username
                if (same) connection.copy(availableLibraries = cached) else connection
            }
        }
    }

    suspend fun select(ids: Set<String>) = runSuspendCatching { checkNotNull(management).select(ids) }.isSuccess

    fun actions(
        form: RemoteSourceConnectionForm,
        state: AppUiStateProvider,
        update: AppUiStateUpdater,
        scope: CoroutineScope,
        sync: (Set<String>, Boolean) -> Unit,
    ): ServerLibraryActions? = management?.let { manager ->
        ServerLibraryActions(
            open = { open(form, update, scope, refresh = manager.refreshOnOpen) },
            showSeries = { id, grouped ->
                val expected = remoteSession.value
                scope.launch {
                    if (expected == null || remoteSession.value?.sameAccountAndServer(expected) != true) return@launch
                    val result = runSuspendCatching { manager.showSeries(id, grouped) }
                    val current = remoteSession.value as? LibrarySyncSession ?: return@launch
                    if (!current.sameAccountAndServer(expected)) return@launch
                    form.update(update) { connection ->
                        if (result.isSuccess) connection.copy(librarySync = current.librarySync)
                        else connection.copy(message = "Couldn’t save the library setting. Try again.", isError = true)
                    }
                }
            },
            cancel = {
                loading?.cancel()
                form.update(update) { it.copy(libraryPicker = null) }
            },
            sync = { ids ->
                val request = form.connection(state()).libraryPicker
                if (request != null && request.accepts(ids)) {
                    form.update(update) { it.copy(libraryPicker = null) }
                    sync(ids, request.inPlace)
                }
            },
        )
    }

    private fun LibraryPickerRequest.accepts(ids: Set<String>) =
        ids.isNotEmpty() && pickerOwner == remoteSession.value?.listOwner() &&
            libraries.mapTo(hashSetOf(), Library::id).containsAll(ids)

    private var loading: Job? = null

    fun open(
        form: RemoteSourceConnectionForm, update: AppUiStateUpdater, scope: CoroutineScope,
        inPlace: Boolean = false, refresh: Boolean = false,
    ) {
        if (management == null) return
        val session = remoteSession.value ?: return
        pickerOwner = session.listOwner()
        val request = LibraryPickerRequest(if (refresh) emptyList() else saved, inPlace)
        form.update(update) { it.copy(libraryPicker = request) }
        if (request.libraries.isEmpty()) load(session, request, form, update, scope)
    }

    private fun load(
        session: StoredSourceSession,
        request: LibraryPickerRequest,
        form: RemoteSourceConnectionForm,
        update: AppUiStateUpdater,
        scope: CoroutineScope,
    ) {
        val manager = checkNotNull(management)
        loading?.cancel()
        loading = scope.launch {
            val available = runSuspendCatching { manager.loadLibraries() }.getOrNull().orEmpty().ifEmpty { saved }
            if (remoteSession.value?.sameAccountAndServer(session) != true) return@launch
            if (available.isNotEmpty()) {
                revision++
                keep(session, available)
            }
            form.update(update) { current ->
                if (current.libraryPicker !== request) current else current.copy(
                    availableLibraries = available,
                    libraryPicker = request.copy(libraries = available, failed = available.isEmpty()),
                )
            }
        }
    }

    /** Saves the library list a sign-in or sync returned, and drops cached pages that may be stale. */
    suspend fun remember(
        request: SourceSyncRequest,
        libraries: List<Library>,
        clearPages: Boolean,
    ) {
        val lists = libraryLists ?: return
        revision++
        keep(remoteSession.value, libraries)
        runSuspendCatching {
            lists.libraryCacheStore.replaceCachedLibraries(
                sourceType = source,
                baseUrl = request.baseUrl,
                username = (remoteSession.value as? LibrarySyncSession)?.libraryCacheKey ?: request.username,
                libraries = libraries,
            )
        }.onFailure { error ->
            Logger.getLogger("RemoteSourceConnection").warning("Could not cache $source libraries (${error.javaClass.simpleName})")
        }
        if (clearPages) lists.pageCacheController.clearSourcePageCache(source)
    }
}

private fun StoredSourceSession.listOwner() = baseUrl to cacheKey()

private fun StoredSourceSession.cacheKey() = (this as? LibrarySyncSession)?.libraryCacheKey ?: username
