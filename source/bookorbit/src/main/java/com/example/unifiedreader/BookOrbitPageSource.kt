package com.example.unifiedreader

import com.example.unifiedreader.core.common.AppDispatchers
import com.example.unifiedreader.core.common.ApplicationScope
import com.example.unifiedreader.core.model.ComicReaderFormats
import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.core.model.SourceType
import com.example.unifiedreader.core.model.runSuspendCatching
import com.example.unifiedreader.feature.reader.comics.ComicPageSpec
import com.example.unifiedreader.feature.reader.comics.ComicPagesUnavailableDiagnostic
import com.example.unifiedreader.feature.reader.comics.ComicPagesUnavailableKind
import com.example.unifiedreader.feature.reader.comics.PersistentComicPagePreviewStore
import com.example.unifiedreader.feature.reader.core.ReaderWorkCoordinator
import javax.inject.Inject
import javax.inject.Singleton
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.distinctUntilChanged
import kotlinx.coroutines.flow.combine
import kotlinx.coroutines.flow.transformLatest
import kotlinx.coroutines.flow.flowOn
import kotlinx.coroutines.flow.map
import kotlinx.coroutines.flow.update
import kotlinx.coroutines.plus
import kotlinx.coroutines.sync.Mutex
import kotlinx.coroutines.sync.withLock

private const val COUNT_CACHE_SIZE = 32

@Singleton
class BookOrbitPageSource @Inject constructor(
    private val store: BookOrbitCredentialStore,
    private val server: BookOrbitServer,
    private val connectivity: RemoteSourceConnectivityPolicy,
    @ApplicationScope scope: CoroutineScope,
    private val dispatchers: AppDispatchers = AppDispatchers(),
    previewStore: PersistentComicPagePreviewStore? = null,
    work: ReaderWorkCoordinator = ReaderWorkCoordinator(),
    private val history: BookOrbitJournalStore? = null,
) : RemoteComicPageSource<BookOrbitStoredSession>(
    sourceType = SourceType.BOOKORBIT,
    supportedFormats = ComicReaderFormats,
    missingSessionMessage = "Connect to BookOrbit before reading remote comics.",
    ioDispatcher = dispatchers.io,
    scope = scope + dispatchers.io,
    previewStore = previewStore,
    readerWorkCoordinator = work,
) {
    override val pagePreviewStrategy = RemoteComicPagePreviewStrategy.PageImagePreview

    override fun pageCacheNamespace(session: BookOrbitStoredSession) = session.pageCacheIdentity

    override fun activeSessionFor(item: ReadableItem) = store.activeSessionFor(item)

    override suspend fun downloadPageBytes(
        session: BookOrbitStoredSession,
        item: ReadableItem,
        page: ComicPageSpec,
    ): ByteArray = server.withSession(session) { it.media.downloadPage(item.fileId, page.pageIndex) }
        .also { connectivity.recordReaderContentSuccess(SourceType.BOOKORBIT) }

    override fun onReaderContentFailure(item: ReadableItem, throwable: Throwable) =
        connectivity.recordReaderContentFailure(SourceType.BOOKORBIT, throwable)

    // Resolve the current archive on open and share its length with already pulled history.
    private data class FileKey(val server: String, val file: String)
    private data class Counts(val generation: Int = 0, val values: Map<FileKey, Int> = emptyMap()) {
        fun withCount(key: FileKey, count: Int): Counts {
            val next = values + (key to count)
            return copy(values = if (next.size > COUNT_CACHE_SIZE) next - next.keys.first() else next)
        }
    }
    private val counts = MutableStateFlow(Counts())
    private val countLock = Mutex()

    private fun ReadableItem.key(session: BookOrbitStoredSession? = activeSessionFor(this)): FileKey? {
        if (sourceType != SourceType.BOOKORBIT || format !in ComicReaderFormats) return null
        val file = remoteFileId
        return if (session != null && file != null) FileKey(session.listOwner, file) else null
    }

    override fun getPages(item: ReadableItem): List<ComicPageSpec> {
        val count = counts.value.values[item.key()] ?: return emptyList()
        return super.getPages(item.copy(pageCount = count))
    }

    @OptIn(kotlinx.coroutines.ExperimentalCoroutinesApi::class)
    override fun observePages(item: ReadableItem) = combine(
        counts.map { it.generation }.distinctUntilChanged(),
        store.sessionFlow.distinctUntilChanged { a, b -> a.matchesPageSession(b) },
    ) { generation, session -> generation to session }
        .transformLatest { (generation, session) ->
            val key = item.key(session)
            if (session != null && key != null) countLock.withLock {
                if (generation != counts.value.generation || !session.matchesPageSession(store.sessionFlow.value)) return@withLock
                if ((counts.value.values[key] ?: 0) > 0) return@withLock
                val count = runSuspendCatching {
                    server.withSession(session) { it.media.getPageCount(item.fileId) }.also {
                        connectivity.recordReaderContentSuccess(SourceType.BOOKORBIT)
                    }
                }.onFailure { onReaderContentFailure(item, it) }.getOrDefault(-1).coerceAtLeast(-1)
                if (generation == counts.value.generation) history?.rememberLength(session, item, count)
                counts.update { state ->
                    if (state.generation != generation || !session.matchesPageSession(store.sessionFlow.value)) state
                    else state.withCount(key, count)
                }
            }
            if (generation == counts.value.generation && session.matchesPageSession(store.sessionFlow.value)) emit(getPages(item))
        }.flowOn(dispatchers.io)

    override fun pagesUnavailableDiagnostic(item: ReadableItem): ComicPagesUnavailableDiagnostic {
        val key = item.key()
        val kind = when {
            key == null -> ComicPagesUnavailableKind.NotConnected
            counts.value.values[key] == 0 -> ComicPagesUnavailableKind.NoPages
            counts.value.values[key] == -1 -> ComicPagesUnavailableKind.Unavailable
            else -> ComicPagesUnavailableKind.Loading
        }
        return ComicPagesUnavailableDiagnostic("BookOrbit pages", kind.name, kind)
    }

    override fun observePagesUnavailableDiagnostic(item: ReadableItem) =
        combine(counts, store.sessionFlow) { _, _ -> pagesUnavailableDiagnostic(item) }.distinctUntilChanged()

    override fun clear() {
        counts.update { Counts(it.generation + 1) }
        super.clear()
    }
}

private suspend fun BookOrbitJournalStore.rememberLength(session: BookOrbitStoredSession, item: ReadableItem, count: Int) {
    if (count > 0) runSuspendCatching { openedArchive(session, item, count) }
}

private fun BookOrbitStoredSession?.matchesPageSession(other: BookOrbitStoredSession?): Boolean =
    if (this == null) other == null else other != null &&
        pageCacheIdentity == other.pageCacheIdentity && sameAccountAndServer(other)
