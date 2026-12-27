package com.example.unifiedreader.feature.lists


/**
 * When lists were opened and changed, for the orders that go by it. A list that is [holding] keeps the times it had: it
 * was opened during this visit to Lists, and its folder must not move away while its page is open.
 */
class ListsRecency private constructor(private val held: Map<String, Times>) {
    constructor() : this(emptyMap())

    fun holding(list: UserList, preference: ListPreference?): ListsRecency = if (list.id in held) this else {
        ListsRecency(held + (list.id to Times(openedAt(list, preference), touchedAt(list, preference), list.lastTouched())))
    }

    internal fun openedAt(list: UserList, preference: ListPreference?): Long =
        held[list.id]?.opened ?: maxOf(preference?.openedAtEpochMillis ?: 0L, list.lastOpenedAtEpochMillis)

    /** Opened or changed; without a [preference], as the list itself knows it. */
    internal fun touchedAt(list: UserList, preference: ListPreference?): Long {
        val times = held[list.id] ?: return maxOf(preference?.openedAtEpochMillis ?: 0L, list.lastTouched())
        return if (preference == null) times.byItself else times.touched
    }

    private fun UserList.lastTouched() = maxOf(lastOpenedAtEpochMillis, updatedAtEpochMillis)

    private class Times(val opened: Long, val touched: Long, val byItself: Long)
}
