package com.example.unifiedreader.feature.journal

import java.lang.ref.WeakReference

/** combine can coalesce simultaneous emissions. Compare references, never the history or catalogue contents. */
internal class JournalPerfInputs {
    private var records: WeakReference<JournalSnapshot>? = null
    private var catalog: WeakReference<Any>? = null
    private var wanted: JournalSourceChoice? = null

    fun trigger(raw: JournalSnapshot, items: Any, source: JournalSourceChoice): String {
        val changes = buildList {
            if (records?.get() !== raw) add("records")
            if (catalog?.get() !== items) add("catalogue")
            if (wanted != source) add("source")
        }
        records = WeakReference(raw)
        catalog = WeakReference(items)
        wanted = source
        return changes.joinToString("+").ifEmpty { "records" }
    }
}
