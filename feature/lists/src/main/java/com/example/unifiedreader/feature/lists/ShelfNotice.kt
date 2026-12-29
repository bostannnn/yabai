package com.example.unifiedreader.feature.lists

import com.example.unifiedreader.SourceCapability
import com.example.unifiedreader.core.model.SourceType
import com.example.unifiedreader.core.model.displayName
import com.example.unifiedreader.core.model.profile

/** A complete user-facing message when a server write has no reliable acknowledgement. */
class ShelfNotice(message: String) : IllegalStateException(message)

private fun Set<SourceType>.mirrors() = filter { SourceCapability.WANT_TO_READ in it.profile.capabilities }
    .sortedBy { it != SourceType.KAVITA }

fun wantToReadNote(sources: Set<SourceType>): String? {
    val mirrors = sources.mirrors()
    return when {
        mirrors.isEmpty() -> null
        mirrors == listOf(SourceType.KAVITA) -> "Also on Kavita's Want to read"
        else -> mirrors.joinToString(" and ", prefix = "Also saved to ") { it.displayName() }
    }
}

fun UserList.withWantToReadSync(connected: Set<SourceType>): UserList {
    if (kind != UserListKind.WantToRead || SourceType.BOOKORBIT !in connected) return this
    return copy(wantToReadSync = connected.mirrors().joinToString(" and ", prefix = "saved to ") { it.displayName() })
}

/** "Your list · Kavita and Local", "Built in", "Smart list · updates itself", "Grimmory shelf · on the server". */
internal fun UserList.headerCaption(books: List<UserListBook>): String = when (kind) {
    UserListKind.Stalled, UserListKind.Finished -> "Updates itself · every source"
    UserListKind.Smart -> "Smart list · updates itself"
    UserListKind.ServerMagicShelf -> "${server?.sourceType?.displayName().orEmpty()} magic shelf · updates itself"
    UserListKind.WantToRead -> wantToReadSync?.let { "Built in · $it" } ?: "Built in · on this device"
    UserListKind.ServerShelf, UserListKind.ServerReadingList, UserListKind.ServerCollection -> serverListCaption()
    UserListKind.User -> {
        val sources = books.map { it.entry.sourceType.displayName() }.distinct()
        when (sources.size) {
            0 -> "Your list · on this device"
            1 -> "Your list · ${sources.single()}"
            else -> "Your list · ${sources.dropLast(1).joinToString(", ")} and ${sources.last()}"
        }
    }
}

fun shelfChangeFailedMessage(sourceName: String, error: Throwable): String {
    if (error is ShelfNotice) return error.message.orEmpty()
    val reason = error.message?.takeIf { error is IllegalStateException && it.isNotBlank() }
    return if (reason != null) "$sourceName didn't save that: $reason"
    else "Couldn't reach $sourceName, so nothing changed."
}

private fun UserList.serverListCaption(): String {
    val noun = when (kind) {
        UserListKind.ServerShelf -> "shelf"
        UserListKind.ServerCollection -> "collection"
        else -> "reading list"
    }
    val what = "${server?.sourceType?.displayName().orEmpty()} $noun"
    return when {
        server?.hasHiddenBooks == true -> "$what · Some books on this shelf aren't visible here."
        isEditable -> "$what · on the server"
        else -> "$what · someone else's, read-only"
    }
}
