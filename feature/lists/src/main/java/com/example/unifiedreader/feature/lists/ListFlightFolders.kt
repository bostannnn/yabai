package com.example.unifiedreader.feature.lists

import com.example.unifiedreader.ui.components.AppFolderPlaces

/** A folder's place in the drawer. A list that was opened lately stands in two sections. */
internal data class ListFolderSpot(val section: String, val listId: String, val independent: Boolean = false)

/** The folders that are in the drawer now, and the one that was touched. */
internal class ListFlightFolders(private val onChange: (ListFolderSpot, List<String>) -> Unit = { _, _ -> }) {
    private class Folder(val places: AppFolderPlaces, val ids: List<String>, val visible: () -> Boolean)

    private val places = LinkedHashMap<ListFolderSpot, Folder>()
    private var touched: ListFolderSpot? = null

    fun touch(spot: ListFolderSpot) {
        touched = spot
    }

    /** The returned function takes it out again, unless another folder has its spot by then. */
    fun add(
        spot: ListFolderSpot,
        folder: AppFolderPlaces,
        ids: List<String> = emptyList(),
        visible: () -> Boolean = { true },
    ): () -> Unit {
        val added = Folder(folder, ids, visible)
        places[spot] = added
        onChange(spot, ids)
        return { if (places[spot] === added) places.remove(spot) }
    }

    /** All has a single section on a phone. Match its replacement by id, keeping Recent separate. */
    fun spotOf(listId: String): ListFolderSpot? {
        val origin = touched?.takeIf { it.listId == listId } ?: return places.keys.firstOrNull { it.listId == listId }
        return origin.takeIf { it in places } ?: places.keys.firstOrNull { spot ->
            spot.listId == listId && spot.independent != origin.independent &&
                (spot.section == "recent") == (origin.section == "recent")
        } ?: places.keys.firstOrNull {
            !origin.independent && origin.section == "recent" && !it.independent && it.listId == listId
        }
    }

    fun matching(spot: ListFolderSpot, ids: List<String>): AppFolderPlaces? = places[spot]?.takeIf { it.ids == ids && it.visible() }?.places

    operator fun get(spot: ListFolderSpot): AppFolderPlaces? = places[spot]?.places
}
