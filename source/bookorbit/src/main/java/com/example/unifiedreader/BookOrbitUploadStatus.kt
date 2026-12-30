package com.example.unifiedreader

import com.example.unifiedreader.core.model.runSuspendCatching
import com.example.unifiedreader.feature.settings.AdditionalUploads
import com.example.unifiedreader.feature.settings.ListUpload
import javax.inject.Inject
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.ExperimentalCoroutinesApi
import kotlinx.coroutines.flow.SharingStarted
import kotlinx.coroutines.flow.combine
import kotlinx.coroutines.flow.flatMapLatest
import kotlinx.coroutines.flow.flowOf
import kotlinx.coroutines.flow.map
import kotlinx.coroutines.flow.stateIn
import kotlinx.coroutines.flow.distinctUntilChanged
import kotlinx.coroutines.flow.flowOn
import kotlinx.coroutines.launch

@OptIn(ExperimentalCoroutinesApi::class)
private fun BookOrbitListEdits.shelfNames() = cacheOwners().flatMapLatest { owner ->
    if (owner == null) flowOf(null to emptyMap<String, String>())
    else database.serverListDao().observeLists().map { rows -> owner to rows.associate { it.id to it.name } }
}

/** Settings observes the same durable receipts as Lists, including edits for hidden libraries. */
internal fun BookOrbitListEdits.uploadSnapshot() = combine(
    queue.sessions, settings.observeSettings(), shelfNames(),
) { session, rows, shelves ->
    if (session == null) return@combine null to emptyList<ListUpload>()
    val prefix = "orbit:${session.listOwner}:"
    val names = if (shelves.first == session.listOwner) shelves.second else emptyMap()
    session to rows.filter { it.key.startsWith(prefix) }.map { row ->
        val list = row.key.removePrefix(prefix).substringBeforeLast(':')
        val edit = OrbitListEdit(row)
        val label = when {
            list == WANT_LIST && edit.uncertain -> if (edit.added) "Add to Want to read" else "Remove from Want to read"
            list == WANT_LIST -> "Want to read"
            edit.stillPresent -> "Still on “${names[list] ?: "BookOrbit shelf"}”"
            else -> names[list] ?: "Shelf change"
        }
        ListUpload(edit.itemId, label, edit.uncertain)
    }
}.distinctUntilChanged().flowOn(Dispatchers.IO)

class BookOrbitUploadStatus @Inject constructor(
    private val edits: BookOrbitListEdits,
    private val gone: BookOrbitGoneUploads,
    private val shelves: BookOrbitShelfStore,
    private val wanted: BookOrbitWantToRead,
    private val highlights: BookOrbitHighlights,
) {
    fun observe(scope: CoroutineScope, onError: (String) -> Unit) = edits.withHighlightUploads().map { (session, changes, marks) ->
        val owner = session?.listOwner
        AdditionalUploads(
            orbitSource, session?.goneItems.orEmpty(), changes,
            warning = session?.uploadWarning, highlights = marks,
            resolve = { records, keep ->
                if (session != null) scope.launch {
                    runSuspendCatching { gone.resolve(session, records, keep) }
                        .onSuccess { if (it) onError("Reading changed. New uploads are still waiting.") }
                        .onFailure { onError("Couldn’t save your choice. Try again.") }
                }
            },
            retry = {
                highlights.retry(owner, marks.map { it.itemId })
                if (session != null && changes.isNotEmpty()) scope.launch(Dispatchers.IO + OrbitSyncRun()) {
                    runSuspendCatching { shelves.refreshShelves(session, force = true) }
                    if (edits.queue.session?.listOwner == owner) runSuspendCatching { wanted.flush() }
                }
            },
        )
    }.stateIn(
        scope, SharingStarted.WhileSubscribed(replayExpirationMillis = 0),
        AdditionalUploads(orbitSource, emptySet(), emptyList(), checking = true),
    )
}
