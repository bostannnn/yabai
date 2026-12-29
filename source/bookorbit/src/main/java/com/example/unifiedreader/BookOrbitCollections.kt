package com.example.unifiedreader

import com.example.unifiedreader.core.model.remoteLibraryId
import com.example.unifiedreader.data.bookorbit.BookOrbitApiException
import com.example.unifiedreader.data.bookorbit.BookOrbitCollection
import com.example.unifiedreader.data.bookorbit.BookOrbitCollectionsApi
import com.example.unifiedreader.feature.lists.RemoteShelf
import kotlinx.serialization.SerializationException

internal fun BookOrbitCollection.shelf(fallback: String? = null) = RemoteShelf(
    remoteId = id?.toString() ?: throw SerializationException(),
    name = name?.takeIf { it.isNotBlank() } ?: fallback ?: throw SerializationException(),
    icon = icon,
    isPublic = isPublic == true,
    sortField = "added",
    itemCount = bookCount ?: 0,
)

// /collections is one array. An ambiguous row cannot prove that a different shelf went away.
internal suspend fun BookOrbitCollectionsApi.owned(session: BookOrbitStoredSession): List<RemoteShelf> {
    val all = getCollections()
    requireOrbit(all.distinctBy { it.id }.size == all.size)
    return all.filter { row ->
        requireOrbit(row.id != null)
        val sameUser = row.userId?.let { owner -> session.userId?.let { it == owner } }
        requireOrbit(row.isOwner != null || sameUser != null)
        row.isOwner != false && sameUser != false
    }.map { it.shelf() }
}

internal data class OrbitMembers(val visible: List<String>, val hidden: Set<String>)

internal suspend fun BookOrbitCollectionsApi.members(session: BookOrbitStoredSession, id: Long): OrbitMembers {
    val visible = mutableListOf<String>()
    val hidden = mutableSetOf<String>()
    val seen = mutableSetOf<Long>()
    forEachPage({ getBooks(id, page = it) }) { books ->
        for (book in books) {
            val key = book.id ?: throw SerializationException()
            val library = book.libraryId ?: throw SerializationException()
            requireOrbit(seen.add(key))
            if (session.selected(orbitSource.remoteLibraryId(library.toString()))) visible += key.localKey()
            else hidden += key.localKey()
        }
    }
    return OrbitMembers(visible, hidden)
}

/** A conflict or missing membership is success only if the full membership confirms it. */
internal suspend fun BookOrbitCollectionsApi.applyChanges(
    session: BookOrbitStoredSession,
    id: Long,
    edits: List<OrbitListEdit>,
    added: Boolean,
) {
    val ids = edits.map { it.book }
    try {
        if (added) addBooks(id, ids) else removeBooks(id, ids)
    } catch (failure: BookOrbitApiException) {
        if (failure.statusCode !in setOf(400, 404, 409)) throw failure
        val current = members(session, id)
        val held = current.visible.toHashSet() + current.hidden
        val missing = edits.filter { (it.itemId in held) != added }
        if (missing.size == edits.size || missing.any { it.itemId in current.hidden }) throw failure
        if (missing.isNotEmpty()) applyChanges(session, id, missing, added)
    }
}
