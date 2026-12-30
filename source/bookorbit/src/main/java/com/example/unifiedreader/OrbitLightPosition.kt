package com.example.unifiedreader

import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.feature.reader.core.ReaderProgressPull
import com.example.unifiedreader.feature.reader.core.ReaderSessionStore

// Stage the shared pull's decision until the last request and journal comparison have succeeded.
internal class OrbitLightPosition(
    private val reader: ReaderSessionStore,
    private val rows: BookOrbitJournalStore,
    private val item: ReadableItem,
) : AutoCloseable {
    private val guard = reader.beginProgressPull()
    private val before = reader.getProgress(item)
    private var write: (() -> Unit)? = null
    private val stage = ReaderProgressPull { _, change -> write = change }
    val progress = OrbitPullWrites(ReaderSessionProgressStoreAdapter(reader, stage))

    suspend fun commit(): Boolean {
        var applied = false
        guard.applyIfCurrent(item.id) {
            if (reader.getProgress(item) == before && before?.syncState?.waitingForOrbit != true) {
                reader.restoreItem(item.id)
                write?.invoke()
                applied = true
            }
        }
        if (!applied) return false
        progress.expectCurrent(item.id, before)
        if (progress.unconfirmed(reader, rows).isNotEmpty()) throw BookOrbitMessage(PARTIAL_READING_SYNC)
        return true
    }

    override fun close() = guard.close()
}
