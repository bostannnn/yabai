package com.example.unifiedreader.feature.lists

/** A section-qualified id and pixels from its pile stop. Headings and expanded rows use their own key and top. */
internal data class ListsLead(val key: String, val offset: Int, val folder: String? = null)
internal data class ListsPositions(val leads: List<ListsLead?>, val touched: Int)

internal class ListsColumnPlaces(val deals: ListsDeals = ListsDeals()) {
    private val saved = linkedMapOf<Pair<String, Int>, ListsPositions>()
    // Share each column's id order across scroll samples. It supplies the next survivor even after a batch removal.
    private val neighbours = mutableMapOf<Pair<String, Int>, List<List<String>>>()
    private var narrow: String? = null
    private var transfer: ListsLead? = null

    fun endVisit() = deals.clear()

    fun copyForSearch() = ListsColumnPlaces(deals.copyForSearch()).also {
        it.saved.putAll(saved)
        it.neighbours.putAll(neighbours)
        it.narrow = narrow
        it.transfer = transfer
    }

    fun positions(place: String, keys: List<List<String>>, order: List<String> = emptyList()): ListsPositions {
        val layout = place to keys.size
        val previous = saved[layout]
        val leads = keys.mapIndexed { index, column ->
            previous?.leads?.getOrNull(index)?.resolve(column, neighbours[layout]?.getOrNull(index).orEmpty(), order)
        }.toMutableList()
        var active = previous?.touched?.coerceIn(keys.indices) ?: 0
        val incoming = when {
            narrow == place -> transfer
            previous == null -> pending(place)
            else -> null
        }
        if (incoming != null) {
            val column = keys.indexOfFirst { incoming.key in it }
            if (column >= 0) {
                leads[column] = incoming
                active = column
            }
        }
        return ListsPositions(leads, active)
    }

    fun record(place: String, leads: List<ListsLead?>, touched: Int, keys: List<List<String>> = emptyList()) {
        val layout = place to leads.size
        // Keep the most recent layout last, including through save and restore.
        val previous = saved.remove(layout)?.leads
        val recorded = leads.mapIndexed { index, lead -> lead ?: previous?.getOrNull(index) }
        val old = neighbours[layout]
        neighbours[layout] = keys.mapIndexed { index, column -> column.ifEmpty { old?.getOrNull(index).orEmpty() } }
        saved[layout] = ListsPositions(recorded, touched)
        narrow = null
        transfer = null
    }

    fun pending(place: String): ListsLead? {
        val previous = saved.entries.lastOrNull { it.key.first == place }?.value ?: return null
        return if (narrow == null) previous.leads[previous.touched]?.forTransfer() else null
    }

    fun collapse(place: String, target: ListsTarget?, complete: Boolean, request: (ListsTarget) -> Boolean) {
        if (narrow == place) return
        val lead = pending(place)
        val accepted = if (target != null) request(target) else lead == null || complete
        if (!accepted) return
        narrow = place
        transfer = lead.takeIf { target != null }
    }

    fun single(place: String, lead: ListsLead?) {
        if (narrow == place && lead != null) transfer = lead.forTransfer()
    }

    private fun ListsLead.forTransfer() = if (folder == null) this else ListsLead(folder, 0)

    fun save(): List<String?> = buildList {
        fun lead(value: ListsLead?) {
            add(value?.key)
            if (value != null) {
                add(value.offset.toString())
                add(value.folder)
            }
        }
        add(narrow)
        lead(transfer)
        add(deals.sections.size.toString())
        for ((width, columns) in deals.sections) {
            add(width.toString())
            for (column in columns) {
                add(column.size.toString())
                addAll(column)
            }
        }
        for ((key, positions) in saved) {
            add(key.first)
            add(positions.touched.toString())
            add(positions.leads.size.toString())
            positions.leads.forEach(::lead)
        }
    }

    companion object {
        fun restore(saved: List<String?>): ListsColumnPlaces {
            val places = ListsColumnPlaces()
            if (saved.isEmpty()) return places
            val values = saved.iterator()
            fun number() = requireNotNull(values.next()).toInt()
            fun lead() = values.next()?.let { ListsLead(it, number(), values.next()) }
            places.narrow = values.next()
            places.transfer = lead()
            repeat(number()) {
                val width = number()
                places.deals.sections[width] = List(width) { List(number()) { requireNotNull(values.next()) } }
            }
            while (values.hasNext()) {
                val key = requireNotNull(values.next())
                val touched = number()
                val count = number()
                places.saved[key to count] = ListsPositions(List(count) { lead() }, touched)
            }
            return places
        }
    }
}

/** A deliberate re-deal uses the new sort order. A removal uses the old neighbours in this very column. */
internal fun ListsLead.resolve(keys: List<String>, before: List<String>, order: List<String>): ListsLead? = when {
    key in keys -> this
    key.startsWith("rows:") && "folds" in keys -> ListsLead("folds", 0)
    else -> replacement(keys, before, order)
}

private fun ListsLead.replacement(keys: List<String>, before: List<String>, order: List<String>): ListsLead? {
    val sorted = key in order
    val around = if (sorted) order else before
    val index = around.indexOf(key)
    val available = keys.filterTo(HashSet()) { it.startsWith("folder:") || it.startsWith("recent:") }
    val next = if (index < 0) null else around.nextFolder(index, available, sorted)
    val fallback = next ?: keys.nearestRow(before, key)
    return fallback?.let { ListsLead(it, offset) }
}

private fun List<String>.nearestRow(before: List<String>, key: String): String? {
    val folders = filter { it.startsWith("folder:") }
    val row = before.takeWhile { it != key }.count { it.startsWith("folder:") }
    return folders.getOrNull(row.coerceAtMost(folders.lastIndex))
}

private fun List<String>.nextFolder(index: Int, available: Set<String>, nearest: Boolean): String? {
    val next = (index + 1 until size).firstOrNull { this[it] in available }
    val previous = (index - 1 downTo 0).firstOrNull { this[it] in available }
    val chosen = when {
        next == null -> previous
        nearest && previous != null && index - previous < next - index -> previous
        else -> next
    }
    return chosen?.let { this[it] }
}
