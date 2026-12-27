package com.example.unifiedreader.feature.lists

import com.example.unifiedreader.ui.components.AppFolderPlaces

/** A folder's place in the drawer. A list that was opened lately stands in two sections. */
internal data class ListFolderSpot(val section: String, val listId: String)

/** The folders that are in the drawer now, and the one that was touched. */
internal class ListFlightFolders {
    private val places = LinkedHashMap<ListFolderSpot, AppFolderPlaces>()
    private var touched: ListFolderSpot? = null

    fun touch(spot: ListFolderSpot) {
        touched = spot
    }

    /** The returned function takes it out again, unless another folder has its spot by then. */
    fun add(spot: ListFolderSpot, folder: AppFolderPlaces): () -> Unit {
        places[spot] = folder
        return { if (places[spot] === folder) places.remove(spot) }
    }

    /** Where [listId] comes from and goes back to: the folder that was touched, or its other one when that is gone. */
    fun spotOf(listId: String): ListFolderSpot? =
        touched?.takeIf { it.listId == listId && it in places } ?: places.keys.firstOrNull { it.listId == listId }

    operator fun get(spot: ListFolderSpot): AppFolderPlaces? = places[spot]
}
