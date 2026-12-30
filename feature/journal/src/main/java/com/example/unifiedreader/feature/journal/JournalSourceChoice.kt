package com.example.unifiedreader.feature.journal

import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.core.model.SourceType
import com.example.unifiedreader.core.model.displayName
import com.example.unifiedreader.core.model.inRailOrder

/** A missing preference and an explicit choice of All are different. */
data class JournalSourceChoice(val source: SourceType?) {
    internal val key: String get() = source?.name ?: "all"
    internal val label: String get() = source?.journalName() ?: "All"

    companion object {
        val All = JournalSourceChoice(null)

        internal fun initial(saved: JournalSourceChoice?, rail: SourceType) = saved ?: JournalSourceChoice(rail)

        internal fun fromKey(key: String?): JournalSourceChoice? = when (key) {
            null -> null
            All.key -> All
            else -> SourceType.entries.firstOrNull { it.name == key }?.let(::JournalSourceChoice)
        }
    }
}

internal fun SourceType.journalName(): String = if (this == SourceType.LOCAL) "This device" else displayName()

internal class JournalSources(private val history: Set<SourceType>) {
    val showTabs = history.size > 1

    fun inTabOrder(order: List<SourceType>): List<SourceType> =
        history.inRailOrder(order).sortedBy { it == SourceType.LOCAL }

    fun available(wanted: JournalSourceChoice): JournalSourceChoice =
        if (wanted.source != null && wanted.source in history) wanted else JournalSourceChoice.All
}

internal fun JournalSnapshot.journalSources() = JournalSources(
    buildSet {
        events.mapTo(this) { it.sourceType }
        sessions.mapTo(this) { it.sourceType }
        entries.mapTo(this) { it.sourceType }
    },
)

/** Start with the three full record streams. No derived value crosses the source boundary. */
internal fun JournalSnapshot.forJournalSource(
    choice: JournalSourceChoice,
    computer: JournalStateComputer,
    catalog: Map<String, ReadableItem> = emptyMap(),
): JournalSnapshot {
    val source = choice.source
    return computer.snapshot(
        events = if (source == null) events else events.filter { it.sourceType == source },
        sessions = if (source == null) sessions else sessions.filter { it.sourceType == source },
        entries = if (source == null) entries else entries.filter { it.sourceType == source },
        catalogItemsById = catalog,
    )
}
