package com.example.unifiedreader.feature.lists

internal fun UserListDraft.editorNoun(onServer: Boolean, canReorder: Boolean) = when {
    kind == UserListKind.ServerCollection -> "collection"
    onServer && !canReorder -> "shelf"
    onServer -> "reading list"
    else -> "list"
}

internal fun UserListDraft.orderNote(serverName: String?, canReorder: Boolean): String {
    val noun = editorNoun(serverName != null, canReorder)
    return when {
        fixedShelfOrder -> "Books and comics stay in the order you add them. To rename or delete this $noun, use $serverName."
        serverName != null && !canReorder ->
            "$serverName keeps no order for a $noun, so this one is kept on this device. Read next follows each book's series."
        serverName != null -> "In $serverName's order, saved there with Done. Read next follows it when you open a book from it."
        order == UserListOrder.Custom -> "Numbered, and Read next follows the list when you open a book from it."
        else -> "Read next follows each book's series."
    }
}
