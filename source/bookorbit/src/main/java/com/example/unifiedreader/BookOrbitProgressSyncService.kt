package com.example.unifiedreader

import com.example.unifiedreader.core.database.dao.statusFor
import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.core.model.SourceType
import com.example.unifiedreader.core.model.SyncState
import com.example.unifiedreader.core.model.runSuspendCatching
import com.example.unifiedreader.data.bookorbit.BookOrbitApi
import com.example.unifiedreader.data.bookorbit.BookOrbitCatalogEntry
import com.example.unifiedreader.data.repository.JournalUploadLocks
import com.example.unifiedreader.feature.reader.core.ReaderSessionStore
import javax.inject.Inject
import kotlinx.coroutines.currentCoroutineContext
import kotlinx.coroutines.flow.first

class BookOrbitProgressSyncService @Inject constructor(
    private val queue: BookOrbitQueue,
    private val reader: ReaderSessionStore,
    private val uploads: BookOrbitProgressUploads,
    private val attempts: BookOrbitAttempts,
    private val rows: BookOrbitJournalStore,
    private val journal: BookOrbitSourceJournalPusher,
    private val pull: BookOrbitJournalPull,
    private val locks: JournalUploadLocks,
    internal val wanted: BookOrbitWantToRead? = null,
) : SourceProgressSync {
    override val sourceType = SourceType.BOOKORBIT

    internal suspend fun requestReread(item: ReadableItem): Boolean {
        val owner = checkNotNull(queue.session)
        rows.requestAgain(owner, item)
        val ready = owner.canUpload(item) && !owner.readOnlyKey && !owner.queueHeld
        return ready && runSuspendCatching {
            locks.withLock(sourceType) {
                val failures = OrbitFailures(queue)
                queue.run(owner, replay = false) { attempts.startAgain(it, listOf(item), failures) }
                !failures.failed(item)
            }
        }.getOrDefault(false)
    }

    override suspend fun syncItem(item: ReadableItem) {
        val session = queue.session?.takeIf { supports(item) } ?: return
        if (!session.canUpload(item) || session.queueHeld) return
        reader.progressStoreForPull().use { progress ->
            queue.run(session) { api ->
                queue.forBook(item) {
                    val setAside = rows.database.readingStatusDao().statusFor(item.id)
                    val remote = api.reading.getBookProgress(item.bookId).singleOrNull { it.fileId == item.fileId }
                    val before = wanted?.generation
                    val book = api.catalog.getBook(item.bookId)
                    val status = book.readStatus
                    queue.checkCurrent(session)
                    rows.observeReadingStatus(item, book, setAside)
                    wanted?.observe(session, item, status, before)
                    progress.acceptOrbitPosition(
                        item, rows.forReading(item.bookId, status), remote, echo = session.progressEchoes[item.fileId],
                    )
                }
            }
        }
        if (!session.readOnlyKey && reader.getProgress(item)?.syncState == SyncState.DIRTY) {
            pushPendingProgress(listOf(item)).firstOrNull()?.let { throw it.throwable }
        }
    }

    override suspend fun pushPendingProgress(items: List<ReadableItem>): List<SourceProgressSyncFailure> {
        val failures = OrbitFailures(queue)
        val result = runSuspendCatching {
            locks.withLock(sourceType) {
                val current = queue.session ?: return@withLock
                if (current.readOnlyKey || current.queueHeld) return@withLock
                val pending = items.filter { supports(it) && current.canUpload(it) && reader.getProgress(it)?.syncState == SyncState.DIRTY }
                if (pending.isNotEmpty()) queue.run(current) { api -> upload(api, pending, failures) }
            }
        }
        val error = result.exceptionOrNull() ?: failures.problem() ?: return emptyList()
        return listOf(SourceProgressSyncFailure(sourceType, error, blocksDependentArtifacts = result.isFailure))
    }

    private suspend fun upload(api: BookOrbitApi, items: List<ReadableItem>, failures: OrbitFailures) {
        attempts.startAgain(api, items, failures)
        uploads.push(api, items.filterNot(failures::failed), failures)
    }

    internal suspend fun publish(next: BookOrbitStoredSession, current: () -> Boolean, save: suspend () -> Unit) {
        locks.withLock(sourceType) {
            check(current())
            if (queue.session?.sameOwner(next) != true) {
                reader.isHydratedFlow.first { it }
                check(current())
                KeepUploadsOnDeviceUseCase(ReaderSessionProgressStoreAdapter(reader), rows.journal)(reader.pendingIds(rows))
                rows.keepUnlinkedOnDevice()
                reader.flushPendingWrites()
            }
            save()
        }
    }

    internal suspend fun plan(
        api: BookOrbitApi, seen: Set<String>, cards: List<BookOrbitCatalogEntry>, expected: BookOrbitStoredSession,
    ): OrbitPlan {
        reader.isHydratedFlow.first { it }
        val marks = locks.withLock(sourceType) {
            queue.checkCurrent(expected)
            val owner = checkNotNull(queue.session).listOwner
            rows.annotations(owner)
        }
        // Active hub IDs relocate clean marks. Only outstanding work needs an extra merge lookup.
        val outstanding = marks.filter { it.waitingHighlight }.mapTo(hashSetOf()) { it.itemId }
        val missing = outstanding - seen
        val plan = api.resolve(reader.pendingIds(rows), seen, cards, missing)
        return plan.copy(pendingMarks = outstanding)
    }

    internal suspend fun afterCatalog(
        expected: BookOrbitStoredSession,
        changes: OrbitCatalogChanges,
        commit: suspend () -> RemoteCatalogSyncOutcome<Unit>,
    ): RemoteCatalogSyncOutcome<Unit> {
        val failures = OrbitFailures(queue)
        val cards = changes.cards
        val plan = changes.plan
        val scope = cards.filter { it.item.libraryId in expected.librarySync.ids || it.item.id in plan.pending }
        val items = scope.map { it.item }.filter { it.id in plan.pending }
        val sync = OrbitJournalSync(failures, plan.pending)
        val outcome = locks.withLock(sourceType) {
            queue.checkCurrent(expected)
            // The network lookup ran without the upload lock. Retry if more work arrived
            // for an item that has not been checked, including a changed primary file.
            val unseen = reader.pendingIds(rows) - plan.pending - plan.moves.keys
            requireOrbit(unseen.isEmpty())
            reader.reconcileFiles(cards, changes.old, expected, plan, rows)
            if (plan.moves.isNotEmpty()) queue.update { saved ->
                saved.copy(mergedBooks = saved.mergedBooks + plan.moves.entries.associate { (id, item) ->
                    id.substringAfterLast(':').toLong() to item.bookId
                })
            }
            val result = commit()
            rows.removeGone(changes.serverIds, plan.removed)
            wanted?.merge(checkNotNull(queue.session), cards, changes.generation)
            uploadPending(expected, items, scope, sync)
            OrbitHighlightSync(rows.database, queue).full(scope.map { it.item })
            result
        }
        if (!expected.queueHeld) reader.progressStoreForPull().use { progress ->
            val writes = OrbitPullWrites(progress)
            val complete = queue.run(expected) { api -> pull.pull(api, expected, scope, writes, sync) }
            currentCoroutineContext()[OrbitSyncRun]?.skipped?.addAll(writes.unconfirmed(reader, rows))
            ensureComplete(complete)
        }
        failures.problem()?.let { throw it }
        ensureComplete(plan.retained.isEmpty())
        return outcome
    }

    internal fun lightReading() = OrbitLightReading(reader, rows, pull, queue)

    private suspend fun uploadPending(
        expected: BookOrbitStoredSession,
        items: List<ReadableItem>,
        scope: List<BookOrbitCatalogEntry>,
        sync: OrbitJournalSync,
    ) {
        val failures = sync.failures
        if (items.isNotEmpty() && queue.mayWrite()) {
            try {
                queue.run(expected) { api ->
                    upload(api, items, failures)
                    journal.push(
                        api, items.filterNot(failures::failed), sync = sync,
                        cards = scope.associateBy { it.item.id },
                    )
                }
            } catch (failure: BookOrbitMessage) {
                if (failure.text != READ_ONLY_KEY) throw failure
            }
        }
    }

    private fun ensureComplete(complete: Boolean) {
        if (!complete) throw BookOrbitMessage(PARTIAL_READING_SYNC)
    }
}

internal class OrbitCatalogChanges(
    val cards: List<BookOrbitCatalogEntry>,
    val old: Map<String, ReadableItem>,
    val serverIds: Set<String>,
    val plan: OrbitPlan,
    val generation: Long,
)

internal class OrbitJournalSync(
    val failures: OrbitFailures,
    val pending: Set<String> = emptySet(),
) {
    val edited = mutableSetOf<String>()
}
