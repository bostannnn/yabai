package com.example.unifiedreader.feature.journal

import android.content.Context
import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.core.model.SourceType
import kotlinx.coroutines.CoroutineDispatcher
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.flow.Flow
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.SharingStarted
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.combine
import kotlinx.coroutines.flow.distinctUntilChanged
import kotlinx.coroutines.flow.filterNotNull
import kotlinx.coroutines.flow.flowOn
import kotlinx.coroutines.flow.map
import kotlinx.coroutines.flow.stateIn
import kotlinx.coroutines.withContext

/** Publish the available tabs, selection and figures together, including after a server disappears. */
class JournalDisplay internal constructor(
    internal val snapshot: JournalSnapshot,
    internal val sources: JournalSources,
    internal val choice: JournalSourceChoice,
    internal val firstAt: Long?,
    internal val listRecords: JournalSnapshot = snapshot,
) {
    /** A ready-made, unfiltered snapshot, for a standalone Journal. */
    constructor(snapshot: JournalSnapshot) : this(
        snapshot, snapshot.journalSources(), JournalSourceChoice.All, snapshot.firstJournalAtEpochMillis(),
    )

    internal val history = JournalHistory(snapshot)
    internal val labels = journalSourceLabels(snapshot.itemSummaries, choice)
}

/** Only the display subscribes here. The other consumers of the raw journal always see every source. */
class JournalDisplayStore internal constructor(
    records: Flow<JournalSnapshot>,
    catalog: Flow<List<ReadableItem>>,
    scope: CoroutineScope,
    dispatcher: CoroutineDispatcher,
) {
    constructor(repository: JournalRepository, catalog: Flow<List<ReadableItem>>, scope: CoroutineScope) :
        this(repository.observeWriteState(), catalog, scope, Dispatchers.Default)

    internal class Preference(val saved: JournalSourceChoice?, val write: (JournalSourceChoice) -> Unit)
    private class Request(val saved: JournalSourceChoice?)

    private val rail = MutableStateFlow<SourceType?>(null)
    private val request = MutableStateFlow<Request?>(null)
    private var preference: Preference? = null
    private val computer = JournalStateComputer()
    private val wanted = combine(request.filterNotNull(), rail.filterNotNull()) { input, source ->
        JournalSourceChoice.initial(input.saved, source)
    }.distinctUntilChanged()

    private val inputs = if (JournalPerfLog.ENABLED) JournalPerfInputs() else null
    val display: StateFlow<JournalDisplay?> = combine(
        records,
        catalog.map { items ->
            val start = JournalPerfLog.start()
            items.associateBy(ReadableItem::id).also {
                JournalPerfLog.line { "catalogue rows=${items.size} indexMs=${JournalPerfLog.elapsed(start)}" }
            }
        },
        wanted,
    ) { raw, items, input ->
        val trigger = inputs?.trigger(raw, items, input)
        val visible = JournalPerfLog.ENABLED && JournalPerfLog.screens.get() > 0
        val start = JournalPerfLog.start()
        val sources = raw.journalSources()
        val choice = sources.available(input)
        val snapshot = raw.forJournalSource(choice, computer, items)
        JournalDisplay(snapshot, sources, choice, raw.firstJournalAtEpochMillis(), raw).also {
            JournalPerfLog.line {
                "display trigger=$trigger visible=$visible catalogue=${items.size} source=${choice.source?.ordinal ?: -1} " +
                    "ms=${JournalPerfLog.elapsed(start)}"
            }
        }
    }.flowOn(dispatcher)
        .stateIn(scope, SharingStarted.WhileSubscribed(KeepAliveMillis, replayExpirationMillis = 0), null)

    fun setRail(source: SourceType) {
        rail.value = source
    }

    suspend fun prepare(context: Context) {
        prepare {
            withContext(Dispatchers.IO) {
                val prefs = context.applicationContext.getSharedPreferences("journal_display", Context.MODE_PRIVATE)
                Preference(JournalSourceChoice.fromKey(prefs.getString(SourceKey, null))) { choice ->
                    prefs.edit().putString(SourceKey, choice.key).apply()
                }
            }
        }
    }

    internal suspend fun prepare(load: suspend () -> Preference) {
        if (synchronized(this) { preference != null }) return
        val loaded = load()
        synchronized(this) {
            if (preference == null) {
                preference = loaded
                // A tap while reading is already the live request. Persist it now that the writer is available.
                val tapped = request.value?.saved
                if (tapped == null) request.value = Request(loaded.saved) else loaded.write(tapped)
            }
        }
    }

    fun choose(choice: JournalSourceChoice) {
        synchronized(this) {
            request.value = Request(choice)
            preference?.write?.invoke(choice)
        }
    }
}

private const val SourceKey = "source"
private const val KeepAliveMillis = 2 * 60_000L
