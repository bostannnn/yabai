package com.example.unifiedreader

import com.example.unifiedreader.core.model.Library

class BookOrbitLibraryManagement internal constructor(
    private val store: BookOrbitCredentialStore,
    private val syncer: BookOrbitCatalogSyncer,
) : RemoteLibraryManagement {
    override val refreshOnOpen = true

    override suspend fun loadLibraries(): List<Library> {
        val session = checkNotNull(store.sessionFlow.value)
        val result = syncer.connect(session)
        store.rememberAccess(session, result.session, result.writable)
        store.updateIfCurrent(session) { it.copy(finishThresholds = result.session.finishThresholds) }
        check(store.sessionFlow.value?.sameAccountAndServer(session) == true)
        return result.libraries.map { it.withContent(session.librarySync) }
    }

    override suspend fun showSeries(libraryId: String, grouped: Boolean) = syncer.showSeries(libraryId, grouped)

    override suspend fun select(ids: Set<String>) {
        require(ids.isNotEmpty())
        val expected = checkNotNull(store.sessionFlow.value)
        store.updateSession { saved ->
            val current = checkNotNull(saved)
            check(current.sameAccountAndServer(expected))
            current.copy(requestedLibraries = ids.toSet())
        }
    }
}
