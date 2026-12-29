package com.example.unifiedreader.core.model

/**
 * Result of grouping a source's raw catalog items into the library "root" set the grid shows.
 *
 * [rootItems] is the list of grid roots: standalone (non-issue) items plus one synthetic series
 * container per series key. [issuesBySeriesKey] maps each series key to its member issues, used for
 * series browse, progress rollup, and download actions.
 *
 * This is the source-agnostic derivation that both [feature:library]'s in-memory index and the
 * persisted `library_grid_roots` projection reuse, so series grouping stays defined in exactly one
 * place. See [buildSeriesContainer] for container shape.
 */
data class LibrarySeriesGrouping(
    val rootItems: List<ReadableItem> = emptyList(),
    val issuesBySeriesKey: Map<String, List<ReadableItem>> = emptyMap(),
)

/**
 * A grid root plus the ids of the catalog items it represents: [root]'s own id for a standalone
 * item, or every issue id for a series container. The membership powers progress rollup (e.g.
 * LAST_READ = MAX over members) and series browse from SQL without the in-memory index.
 */
data class LibraryGridRoot(
    val root: ReadableItem,
    val memberItemIds: List<String>,
)

/**
 * The grid root set for a single source's items, each with its member item ids. Kavita
 * collapses issues into series containers; Grimmory/Local items are already roots (member = self).
 * Input must be the items for exactly [sourceType]. Shared by the persisted projection and the
 * in-memory index.
 */
fun deriveGridRootsWithMembers(
    sourceType: SourceType,
    sourceItems: List<ReadableItem>,
): List<LibraryGridRoot> = if (sourceType.profile.seriesGrouping != null) {
    deriveSeriesGrouping(sourceType, sourceItems).toGridRoots()
} else {
    sourceItems.map { item -> LibraryGridRoot(item, listOf(item.id)) }
}

private fun LibrarySeriesGrouping.toGridRoots(): List<LibraryGridRoot> = rootItems.map { root ->
    val seriesKey = root.remoteId?.takeIf {
        root.isSeriesContainer()
    }
    val memberItemIds = seriesKey
        ?.let { key -> issuesBySeriesKey[key]?.map(ReadableItem::id) }
        ?: listOf(root.id)
    LibraryGridRoot(root, memberItemIds)
}

fun deriveSeriesGrouping(
    sourceType: SourceType,
    items: List<ReadableItem>,
): LibrarySeriesGrouping {
    val grouping = sourceType.profile.seriesGrouping ?: return LibrarySeriesGrouping(rootItems = items)
    return items.deriveSeriesGrouping(
        seriesKeyProvider = { item -> item.takeIf { it.sourceType == sourceType }?.seriesGroupKey() },
        membershipCheck = ReadableItem::belongsToSeries,
        order = grouping.issueOrder,
        seriesContainerFactory = { key, issues -> buildSeriesContainer(sourceType, key, issues) },
    )
}

private fun List<ReadableItem>.deriveSeriesGrouping(
    seriesKeyProvider: (ReadableItem) -> String?,
    membershipCheck: ReadableItem.(String) -> Boolean,
    order: Comparator<ReadableItem>?,
    seriesContainerFactory: (String, List<ReadableItem>) -> ReadableItem,
): LibrarySeriesGrouping {
    val groups = groupIssuesBySeriesKey(seriesKeyProvider, membershipCheck)
    val issuesBySeriesKey = if (order == null) groups else groups.mapValues { (_, members) -> members.sortedWith(order) }
    val directItems = filterNot { item -> seriesKeyProvider(item) != null }
    val seriesItems = issuesBySeriesKey.map { (seriesKey, issues) ->
        seriesContainerFactory(seriesKey, issues)
    }
    return LibrarySeriesGrouping(
        rootItems = directItems + seriesItems,
        issuesBySeriesKey = issuesBySeriesKey,
    )
}

private fun List<ReadableItem>.groupIssuesBySeriesKey(
    seriesKeyProvider: (ReadableItem) -> String?,
    membershipCheck: ReadableItem.(String) -> Boolean,
): Map<String, List<ReadableItem>> = mapNotNull { item ->
    val seriesKey = seriesKeyProvider(item)
    when {
        seriesKey == null -> null
        item.isSeriesContainer() -> null
        else -> seriesKey to item
    }
}.groupBy(
    keySelector = { (seriesKey, _) -> seriesKey },
    valueTransform = { (_, item) -> item },
).mapValues { (seriesKey, issues) ->
    issues.filter { item -> item.membershipCheck(seriesKey) }
}
