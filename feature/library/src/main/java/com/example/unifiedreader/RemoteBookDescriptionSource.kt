package com.example.unifiedreader

import com.example.unifiedreader.core.model.ReadableItem

/** What a server said about a book's description: [text] is null when it has none. */
class FetchedDescription(val text: String?)

/** One server's way to the description its catalog leaves out. */
fun interface RemoteBookDescriptionSource {
    /** The server's answer, or null when it couldn't be asked (no session, unreachable). */
    suspend fun fetch(item: ReadableItem): FetchedDescription?
}
