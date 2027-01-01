package com.example.unifiedreader

import com.example.unifiedreader.core.common.AppDispatchers
import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.data.repository.CatalogBooks
import com.example.unifiedreader.data.repository.LibraryRepository
import com.example.unifiedreader.data.repository.ReadableItemRepository
import com.example.unifiedreader.feature.library.LibraryPerfLog
import com.example.unifiedreader.feature.reader.core.ReaderProgressSnapshot
import com.example.unifiedreader.feature.reader.core.ReaderSessionSnapshot
import com.example.unifiedreader.feature.reader.core.ReaderSessionStore
import com.example.unifiedreader.feature.settings.SettingsPreferencesStore
import com.example.unifiedreader.feature.settings.ThemeMode
import javax.inject.Inject
import kotlinx.coroutines.flow.Flow
import kotlinx.coroutines.flow.combine
import kotlinx.coroutines.flow.emitAll
import kotlinx.coroutines.flow.flow
import kotlinx.coroutines.withContext

class ObserveAppCatalogSnapshotsUseCase @Inject constructor(
    private val settingsPreferencesStore: SettingsPreferencesStore,
    private val libraryRepository: LibraryRepository,
    private val readableItemRepository: ReadableItemRepository,
    private val remoteCatalogReadiness: RemoteCatalogReadiness,
    private val localDocumentRepository: LocalDocumentDataSource,
    private val readerSessionStore: ReaderSessionStore,
    private val libraryStateAssembler: AppLibraryStateAssembler,
    private val appDispatchers: AppDispatchers = AppDispatchers(),
) {
    internal fun observe(): Flow<AppCatalogSnapshot> = flow {
        // Keep only this collector's last book and reader inputs. Settings and readiness still emit.
        emitAll(observe(LastCatalogSample()))
    }

    private fun observe(last: LastCatalogSample): Flow<AppCatalogSnapshot> = combine(
        settingsPreferencesStore.preferencesFlow,
        combine(
            libraryRepository.observeLibraries(),
            readableItemRepository.observeCatalog(),
            remoteCatalogReadiness.isHydratedFlow,
        ) { libraries, catalogItems, isRemoteCatalogHydrated ->
            RemoteCatalogObservation(
                libraries = libraries,
                catalog = catalogItems,
                isRemoteCatalogHydrated = isRemoteCatalogHydrated,
            )
        },
        combine(
            localDocumentRepository.isHydratedFlow,
            localDocumentRepository.importedItemsFlow,
        ) { isLocalCatalogHydrated, importedItems ->
            LocalCatalogObservation(
                isLocalCatalogHydrated = isLocalCatalogHydrated,
                importedItems = importedItems,
            )
        },
        // The catalog can arrive before persisted sessions. Resample once on hydration,
        // without rebuilding the catalog on every page turn.
        readerSessionStore.isHydratedFlow,
    ) { preferences, remoteObservation, localObservation, _ ->
        // A sync can finish while the result waits for the collector. Validate on return, before
        // synchronous delivery to the reducer. On a retry sample() reuses the books and cached files.
        val deliveredItems = last.snapshot?.items
        var snapshot: AppCatalogSnapshot
        var remote = remoteObservation
        do {
            snapshot = withContext(appDispatchers.default) {
                sample(last, remote, localObservation, preferences.themeMode, deliveredItems)
            }
            val current = readableItemRepository.getCatalog()
            if (remote.catalog == current && last.isCurrent(readerSessionStore)) break
            remote = remote.copy(catalog = current)
        } while (true)
        snapshot
    }

    private fun sample(
        last: LastCatalogSample,
        remoteObservation: RemoteCatalogObservation,
        localObservation: LocalCatalogObservation,
        themeMode: ThemeMode,
        deliveredItems: List<ReadableItem>?,
    ): AppCatalogSnapshot {
        val sampling = LibraryPerfLog.startNanos()
        val progress = readerSessionStore.progressByItemIdFlow.value
        val sessions = readerSessionStore.sessionByItemIdFlow.value
        val previous = last.snapshot
        val imports = localObservation.importedItems
        val books = remoteObservation.catalog
        val catalog = books.items
        val statusChanged = previous != null && previous.setAsideByItemId !== books.statuses
        val pass = if (statusChanged) AppCatalogPerf.status(catalog) else AppCatalogPerf.pass(catalog)
        val start = LibraryPerfLog.startNanos()
        val same = previous != null && previous.catalogItems.sameBooks(catalog) && last.imports.sameBooks(imports)
        pass?.line("snapshotMs=${LibraryPerfLog.elapsed(start)} rows=${catalog.size} same=$same")
        val presentation = CatalogPresentation(
            remoteObservation.libraries,
            hydratedCatalogSources(remoteObservation.isRemoteCatalogHydrated, localObservation.isLocalCatalogHydrated),
            themeMode,
        )
        val snapshot = if (previous != null && same) {
            var summariesMs = 0.0
            val summaries = if (!statusChanged && last.progress === progress && last.sessions === sessions) {
                previous.progressByItemId
            } else timedLibraryStep({ summariesMs = it }) {
                libraryStateAssembler.buildProgressSummaries(previous.items, progress, sessions, books.statuses)
            }
            previous.copy(
                libraries = remoteObservation.libraries,
                catalogItems = catalog,
                progressByItemId = summaries,
                setAsideByItemId = books.statuses,
                hydratedSources = presentation.hydrated,
                themeMode = presentation.theme,
            ).also { it.timing?.summariesMs = summariesMs }
        } else {
            libraryStateAssembler.buildSnapshot(
                catalog = books,
                importedItems = imports,
                progressByItemId = progress,
                sessionByItemId = sessions,
                presentation = presentation,
            )
        }
        if (snapshot.items !== deliveredItems) {
            val before = LibraryPerfLog.startNanos()
            snapshot.scopes
            snapshot.timing?.scopesMs = LibraryPerfLog.elapsed(before)
        }
        pass?.follow(snapshot.items, snapshot.progressByItemId)
        last.record(snapshot, imports, progress, sessions)
        snapshot.timing?.ready(pass, sampling)
        return snapshot
    }

    /**
     * A cheap, main-thread-safe snapshot for the first frame / recreation. It reads only
     * already-in-memory repository state plus the synchronous local-state cache — no catalog
     * disk read and no startup cache seeding — so ViewModel construction stays non-blocking per
     * ARCHITECTURE_RULES "Runtime performance boundaries". When the in-memory catalog is still
     * empty on a cold start, [observe] publishes the real catalog once [AppStateHydrator] finishes.
     */
    internal fun initialSnapshot(): AppCatalogSnapshot = libraryStateAssembler.buildSnapshot(
        catalog = readableItemRepository.getCatalog(),
        importedItems = localDocumentRepository.getImportedItems(),
        progressByItemId = readerSessionStore.progressByItemIdFlow.value,
        sessionByItemId = readerSessionStore.sessionByItemIdFlow.value,
        presentation = CatalogPresentation(
            libraryRepository.getLibraries(),
            hydratedCatalogSources(remoteCatalogReadiness.isHydratedFlow.value, localDocumentRepository.isHydratedFlow.value),
            settingsPreferencesStore.preferencesFlow.value.themeMode,
        ),
    )
}

private data class RemoteCatalogObservation(
    val libraries: List<com.example.unifiedreader.core.model.Library>,
    val catalog: CatalogBooks,
    val isRemoteCatalogHydrated: Boolean,
)

private data class LocalCatalogObservation(
    val isLocalCatalogHydrated: Boolean,
    val importedItems: List<com.example.unifiedreader.core.model.ReadableItem>,
)

private class LastCatalogSample {
    var snapshot: AppCatalogSnapshot? = null
    var imports: List<ReadableItem>? = null
    var progress: Map<String, ReaderProgressSnapshot>? = null
    var sessions: Map<String, ReaderSessionSnapshot>? = null

    fun record(
        snapshot: AppCatalogSnapshot,
        imports: List<ReadableItem>,
        progress: Map<String, ReaderProgressSnapshot>,
        sessions: Map<String, ReaderSessionSnapshot>,
    ) {
        this.snapshot = snapshot
        this.imports = imports
        this.progress = progress
        this.sessions = sessions
    }

    fun isCurrent(reader: ReaderSessionStore): Boolean =
        progress === reader.progressByItemIdFlow.value && sessions === reader.sessionByItemIdFlow.value
}

private fun List<ReadableItem>?.sameBooks(other: List<ReadableItem>): Boolean = this === other || this == other
