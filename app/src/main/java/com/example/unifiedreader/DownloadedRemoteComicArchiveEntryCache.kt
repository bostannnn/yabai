package com.example.unifiedreader

import java.util.concurrent.ConcurrentHashMap
import javax.inject.Inject

class DownloadedRemoteComicArchiveEntryCache @Inject constructor() {
    // Identity distinguishes successive loads even when both lists are empty.
    internal class Entry(val uri: String = "", val names: List<String> = emptyList())

    private val pageEntryNamesByItemId = ConcurrentHashMap<String, Entry>()

    fun get(
        itemId: String,
        uri: String,
    ): List<String>? = pageEntryNamesByItemId[itemId]?.takeIf { it.uri == uri }?.names

    internal fun currentEntry(itemId: String): Entry = pageEntryNamesByItemId.getOrPut(itemId) { Entry() }

    internal fun publish(itemId: String, expected: Entry, loaded: Entry): Boolean =
        pageEntryNamesByItemId.replace(itemId, expected, loaded)

    fun put(
        itemId: String,
        uri: String,
        entryNames: List<String>,
    ) {
        pageEntryNamesByItemId[itemId] = Entry(uri, entryNames)
    }

    internal fun itemIds(): List<String> = pageEntryNamesByItemId.keys.toList()

    fun invalidate(
        itemId: String,
    ) {
        pageEntryNamesByItemId.remove(itemId)
    }
}
