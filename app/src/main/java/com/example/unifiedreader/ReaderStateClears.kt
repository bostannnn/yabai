package com.example.unifiedreader

import com.example.unifiedreader.feature.reader.core.ReaderProgressPull
import com.example.unifiedreader.feature.reader.core.ReaderProgressSnapshot

/**
 * A missing row can mean "cleared while loading". Remember removals only until startup
 * finishes and for the lifetime of overlapping pulls. All access uses the store's monitor.
 */
internal class ReaderStateClears(private val monitor: Any) {
    private val pulls = mutableSetOf<Pull>()
    private var startup = true
    private val progress = mutableSetOf<String>()
    private val sessions = mutableSetOf<String>()

    fun progressCleared(id: String) {
        if (startup) progress += id
        pulls.forEach { it.cleared += id }
    }

    fun sessionCleared(id: String) {
        if (startup) sessions += id
    }

    fun skipProgress(id: String) = id in progress
    fun skipSession(id: String) = id in sessions

    fun finishStartup() {
        startup = false
        progress.clear()
        sessions.clear()
    }

    fun beginPull(current: () -> Map<String, ReaderProgressSnapshot>): ReaderProgressPull =
        synchronized(monitor) { Pull(current).also { pulls += it } }

    private inner class Pull(val current: () -> Map<String, ReaderProgressSnapshot>) : ReaderProgressPull {
        val cleared = mutableSetOf<String>()
        val before = current()

        override fun applyIfCurrent(itemId: String, change: () -> Unit) {
            synchronized(monitor) {
                if (this in pulls && itemId !in cleared && current()[itemId] == before[itemId]) change()
            }
        }

        override fun close() {
            synchronized(monitor) { pulls.remove(this) }
        }
    }
}
