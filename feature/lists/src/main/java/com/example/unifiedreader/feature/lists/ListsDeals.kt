package com.example.unifiedreader.feature.lists

import androidx.compose.runtime.mutableStateMapOf

internal class ListsColumnPlan(
    val columns: List<List<PlacedListsCell>>,
    val sections: List<List<String>>,
    val place: String,
    val choice: ListsPlaceChoice,
    val owners: Map<String, Int>,
    val order: List<String>,
)

/** Proposals read the visit. Only a complete, applied composition may change it. */
internal class ListsDeals {
    val sections = mutableMapOf<Int, List<List<String>>>()
    private val choices = mutableMapOf<String, ListsPlaceChoice>()
    private val owners = mutableMapOf<Pair<String, Int>, Map<String, Int>>()
    private val folds = mutableStateMapOf<String, ListsFold>()

    fun fold(place: String) = folds[place]

    fun setFold(place: String, fold: ListsFold?) {
        if (fold == null) folds.remove(place) else folds[place] = fold
    }

    fun clear() {
        sections.clear()
        choices.clear()
        owners.clear()
        folds.clear()
    }

    fun copyForSearch() = ListsDeals().also {
        it.sections.putAll(sections)
        it.choices.putAll(choices)
        it.owners.putAll(owners)
        it.folds.putAll(folds)
    }

    fun previous(shown: ListsShown, count: Int): Map<String, Int> {
        val place = shown.place.key
        return if (choices[place] == shown.requested) owners[place to count].orEmpty() else emptyMap()
    }

    fun commit(plan: ListsColumnPlan, complete: Boolean) {
        if (!complete) return
        val count = plan.columns.size
        if (plan.sections.any { it.isNotEmpty() }) sections[count] = plan.sections
        if (choices.put(plan.place, plan.choice) != plan.choice) owners.keys.removeAll { it.first == plan.place }
        owners[plan.place to count] = plan.owners
    }

    /** Once dealt, even a spare remains in use. A later connection goes under the shortest column. */
    fun propose(drawer: List<ListsDrawerSection>, count: Int, assigned: Map<String, Int>): List<List<String>> {
        val sizes = drawer.associate { it.id to it.lists.size }
        val prior = sections[count]
        if (prior == null && sizes.size in 1 until count) {
            val biggest = sizes.maxBy { it.value }.key
            return sizes.keys.flatMap { id -> List(if (id == biggest) count - sizes.size + 1 else 1) { listOf(id) } }
        }
        val result = prior?.map { it.toMutableList() } ?: List(count) { mutableListOf() }
        val added = drawer.filter { section -> result.none { section.id in it } }
        if (added.isNotEmpty()) {
            val heights = heights(result, drawer, assigned)
            for (section in added) {
                val index = result.indices.minBy { heights[it] }
                result[index].add(section.id)
                heights[index] += section.lists.size
            }
        }
        return result
    }

    private fun heights(layout: List<List<String>>, drawer: List<ListsDrawerSection>, assigned: Map<String, Int>): IntArray {
        val lengths = IntArray(layout.size)
        for (section in drawer) {
            val columns = layout.indices.filter { section.id in layout[it] }
            if (columns.size == 1) {
                lengths[columns.single()] += section.lists.size
            } else if (columns.isNotEmpty()) {
                section.lists.forEachIndexed { index, list ->
                    lengths[columns[assigned[list.id] ?: (index % columns.size)]]++
                }
            }
        }
        return lengths
    }
}
