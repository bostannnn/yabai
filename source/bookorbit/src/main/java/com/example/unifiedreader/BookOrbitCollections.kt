package com.example.unifiedreader

import io.ktor.http.HttpStatusCode
import com.example.unifiedreader.core.model.remoteLibraryId
import com.example.unifiedreader.data.bookorbit.BookOrbitApi
import com.example.unifiedreader.data.bookorbit.BookOrbitApiException
import com.example.unifiedreader.data.bookorbit.BookOrbitCollection
import com.example.unifiedreader.data.bookorbit.BookOrbitCollectionsApi
import com.example.unifiedreader.data.bookorbit.hasSupportedPrimaryFile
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
internal fun BookOrbitCollection.ownedBy(session: BookOrbitStoredSession): Boolean {
    requireOrbit(id != null)
    val sameUser = userId?.let { owner -> session.userId?.let { it == owner } }
    requireOrbit(isOwner == null || sameUser == null || isOwner == sameUser)
    return isOwner ?: sameUser ?: throw SerializationException()
}

internal class OrbitIndex(val ids: Set<Long>, val owned: List<BookOrbitCollection>, val all: List<BookOrbitCollection>)

internal suspend fun BookOrbitCollectionsApi.index(session: BookOrbitStoredSession): OrbitIndex {
    val all = getCollections()
    val ids = all.mapNotNull { it.id }.toSet()
    requireOrbit(ids.size == all.size)
    val owned = all.filter { it.ownedBy(session) }
    owned.forEach { it.shelf() }
    return OrbitIndex(ids, owned, all)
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
            if (session.selected(orbitSource.remoteLibraryId(library.toString())) &&
                book.hasSupportedPrimaryFile() && book.primaryFile?.id != null
            ) visible += key.localKey()
            else hidden += key.localKey()
        }
    }
    return OrbitMembers(visible, hidden)
}

// Collection pages are filtered by library and content access. Check only absent removals,
// before the transaction. An inaccessible or malformed detail cannot confirm absence.
internal suspend fun BookOrbitApi.checkedMembers(
    session: BookOrbitStoredSession, id: Long, edits: List<OrbitListEdit>,
): OrbitMembers {
    val members = collections.members(session, id)
    val held = members.visible.toHashSet() + members.hidden
    for (edit in edits) {
        if (!edit.added && edit.itemId !in held) requireOrbit(catalog.getBook(edit.book).id == edit.book)
    }
    return members
}

internal suspend fun BookOrbitApi.applyChanges(
    session: BookOrbitStoredSession,
    id: Long,
    edits: List<OrbitListEdit>,
    added: Boolean,
) {
    val ids = edits.map { it.book }
    try {
        if (added) collections.addBooks(id, ids) else collections.removeBooks(id, ids)
    } catch (failure: BookOrbitApiException) {
        val recoverable = setOf(HttpStatusCode.BadRequest.value, HttpStatusCode.NotFound.value, HttpStatusCode.Conflict.value)
        if (failure.statusCode !in recoverable) throw failure
        val current = checkedMembers(session, id, edits)
        val held = current.visible.toHashSet() + current.hidden
        if (edits.any { (it.itemId in held) != added }) throw failure
    }
}
