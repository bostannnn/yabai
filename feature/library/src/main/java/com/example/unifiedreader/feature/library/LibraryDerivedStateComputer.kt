package com.example.unifiedreader.feature.library

import com.example.unifiedreader.IdentityBox
import com.example.unifiedreader.core.model.FormatType
import com.example.unifiedreader.core.model.LibraryFilterFacets
import com.example.unifiedreader.core.model.LibraryFilterState
import com.example.unifiedreader.core.model.LibraryReadingStatus
import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.core.model.SourceType
import com.example.unifiedreader.core.model.buildContextualLibraryFilterFacets
import com.example.unifiedreader.core.model.profile
import com.example.unifiedreader.core.model.seriesContainerId
import java.util.Base64
import javax.inject.Inject

class LibraryDerivedStateComputer @Inject constructor() {
    private var cachedSourceIndexKey: SourceIndexCacheKey? = null
    private var cachedSourceIndex: LibrarySourceIndex? = null
    private val derivedStateCache =
        object : LinkedHashMap<LibraryDerivedStateCacheKey, LibraryDerivedState>(DERIVED_STATE_CACHE_LIMIT, 0.75f, true) {
            override fun removeEldestEntry(
                eldest: MutableMap.MutableEntry<LibraryDerivedStateCacheKey, LibraryDerivedState>,
            ): Boolean = size > DERIVED_STATE_CACHE_LIMIT
        }

    // Filter facets are the most expensive part of a recompute (~10 filtered passes over the source
    // items). They depend on the item set + filters + local availability + read status, but NOT on
    // raw reading progress, so a progress-only change (read a page) can reuse them instead of
    // rescanning the whole catalog. Cached separately from [derivedStateCache], which keys on raw
    // progress and therefore misses whenever progress changes.
    private val filterFacetsCache =
        object : LinkedHashMap<LibraryFilterFacetsCacheKey, LibraryFilterFacets>(FACETS_CACHE_LIMIT, 0.75f, true) {
            override fun removeEldestEntry(
                eldest: MutableMap.MutableEntry<LibraryFilterFacetsCacheKey, LibraryFilterFacets>,
            ): Boolean = size > FACETS_CACHE_LIMIT
        }

    fun compute(
        input: LibraryDerivedStateInput,
    ): LibraryDerivedState {
        val computeStart = LibraryPerfLog.startNanos()
        val sourceIndex = LibraryPerfLog.section("derived.sourceIndex") { sourceIndexFor(input) }
        val cacheKey = LibraryDerivedStateCacheKey(
            sourceIndexKey = cachedSourceIndexKey ?: SourceIndexCacheKey(input.libraries, input.items),
            selectedSource = input.selectedSource,
            selectedSeriesKeys = input.selectedSeriesKeys,
            orderedItemScope = input.orderedItemScope,
            selectedLibraryFilters = input.selectedLibraryFilters,
            selectedLibrarySearchQuery = input.selectedLibrarySearchQuery,
            selectedLibrarySortMode = input.selectedLibrarySortMode,
            selectedLibrarySortReversed = input.selectedLibrarySortReversed,
            progressByItemId = input.progressByItemId,
            ratingByItemId = input.ratingByItemId,
            downloadedRemoteItemIds = input.downloadedRemoteItemIds,
            locallyAvailableRemoteItemIds = input.locallyAvailableRemoteItemIds,
            downloadingRemoteItemIds = input.downloadingRemoteItemIds,
            pagedGridActive = input.pagedGridActive,
        )
        derivedStateCache[cacheKey]?.let { cached ->
            LibraryPerfLog.logSince(
                "derived.compute HIT [${input.selectedSource} sort=${input.selectedLibrarySortMode} paged=${input.pagedGridActive}]",
                computeStart,
            )
            return cached
        }

        return project(input, sourceIndex, fullPass = true).also { derivedState ->
            derivedStateCache[cacheKey] = derivedState
            LibraryPerfLog.logSince(
                "derived.compute MISS [${input.selectedSource} sort=${input.selectedLibrarySortMode} paged=${input.pagedGridActive}]",
                computeStart,
            )
        }
    }

    fun computeQuick(
        input: LibraryDerivedStateInput,
    ): LibraryDerivedState = project(input, sourceIndexFor(input), fullPass = false)

    private fun project(
        input: LibraryDerivedStateInput,
        sourceIndex: LibrarySourceIndex,
        fullPass: Boolean,
    ): LibraryDerivedState {
        val projection = LibraryVisibleProjection(input, sourceIndex, fullPass)
        fun ratings() = buildDisplayRatingByItemId(input, sourceIndex, projection.displayProgressByItemId)
        fun facets() = cachedFilterFacets(input, projection.sourceItems, projection.readingStatusByItemId, projection.pageCountByItemId)

        // Keep the two passes' evaluation order, including the full pass's timing boundaries.
        val ratingsById: Map<String, LibraryRatingBadgeState>
        val downloads: RemoteDownloadActionAvailability
        val visibleItems: List<ReadableItem>
        val filterFacets: LibraryFilterFacets
        val searchCatalog: LibrarySearchCatalog?
        val titles: Map<String, String>
        if (fullPass) {
            ratingsById = ratings()
            downloads = downloadAvailability(input, sourceIndex, projection.sourceItems)
            visibleItems = projection.visibleItems()
            filterFacets = LibraryPerfLog.section("derived.facets") { facets() }
            searchCatalog = input.searchCatalogForOrderedGrid(sourceIndex)
            titles = sourceIndex.selectedSourceLibraryTitlesById(input.selectedSource)
        } else {
            searchCatalog = input.searchCatalogForOrderedGrid(sourceIndex)
            filterFacets = facets()
            titles = sourceIndex.selectedSourceLibraryTitlesById(input.selectedSource)
            ratingsById = ratings()
            downloads = RemoteDownloadActionAvailability()
            visibleItems = projection.visibleItems()
        }
        return LibraryDerivedState(
            sourceItems = projection.sourceItems,
            orderedGridSearchCatalog = searchCatalog,
            selectedLibraryFilterFacets = filterFacets,
            selectedSourceLibraryTitlesById = titles,
            displayProgressByItemId = projection.displayProgressByItemId,
            pageCountByItemId = projection.pageCountByItemId,
            readingStatusByItemId = projection.readingStatusByItemId,
            displayRatingByItemId = ratingsById,
            remoteDownloadActionAvailability = downloads,
            hasAllBadges = fullPass,
            visibleItems = visibleItems,
            libraryBrowseContextKey = buildLibraryBrowseContextKey(input),
        )
    }

    private fun downloadAvailability(
        input: LibraryDerivedStateInput,
        sourceIndex: LibrarySourceIndex,
        sourceItems: List<ReadableItem>,
    ): RemoteDownloadActionAvailability {
        val activeDownloadingItemIds = buildActiveDownloadingItemIds(
            downloadingItemIds = input.downloadingRemoteItemIds,
            itemById = sourceIndex::itemById,
            trackedIds = sourceIndex::trackedRemoteDownloadItemIds,
        )
        val downloadActionSourceItems = (sourceItems + sourceIndex.rawSourceItems(input.selectedSource))
            .distinctBy(ReadableItem::id)
        return LibraryPerfLog.section("derived.downloadAvailability[roots=${downloadActionSourceItems.size}]") {
            buildRemoteDownloadActionAvailability(
                sourceItems = downloadActionSourceItems,
                downloadedItemIds = input.downloadedRemoteItemIds,
                activeDownloadingItemIds = activeDownloadingItemIds,
                actionItemsProvider = sourceIndex::resolveDownloadActionItems,
            )
        }
    }

    private fun sourceIndexFor(
        input: LibraryDerivedStateInput,
    ): LibrarySourceIndex {
        val key = SourceIndexCacheKey(
            libraries = input.libraries,
            items = input.items,
        )
        val cachedKey = cachedSourceIndexKey
        val cachedIndex = cachedSourceIndex
        if (cachedKey == key && cachedIndex != null) {
            return cachedIndex
        }
        return LibrarySourceIndex.build(
            libraries = input.libraries,
            items = input.items,
        ).also { index ->
            cachedSourceIndexKey = key
            cachedSourceIndex = index
        }
    }

    private fun cachedFilterFacets(
        input: LibraryDerivedStateInput,
        sourceItems: List<ReadableItem>,
        readingStatusByItemId: Map<String, LibraryReadingStatus>,
        pageCountByItemId: Map<String, Int>,
    ): LibraryFilterFacets {
        val key = LibraryFilterFacetsCacheKey(
            sourceIndexKey = cachedSourceIndexKey ?: SourceIndexCacheKey(input.libraries, input.items),
            selectedSource = input.selectedSource,
            selectedSeriesKeys = input.selectedSeriesKeys,
            orderedItemScope = input.orderedItemScope,
            selectedLibraryFilters = input.selectedLibraryFilters,
            locallyAvailableRemoteItemIds = input.locallyAvailableRemoteItemIds,
            readingStatusByItemId = readingStatusByItemId,
            pageCountByItemId = pageCountByItemId,
        )
        filterFacetsCache[key]?.let { return it }
        return buildContextualLibraryFilterFacets(
            items = sourceItems,
            filters = input.selectedLibraryFilters,
            downloadedRemoteItemIds = input.locallyAvailableRemoteItemIds,
            readingStatusProvider = { item -> readingStatusByItemId[item.id] },
            pageCountProvider = { item -> pageCountByItemId[item.id] },
        ).also { facets -> filterFacetsCache[key] = facets }
    }
}

private fun buildDisplayRatingByItemId(
    input: LibraryDerivedStateInput,
    sourceIndex: LibrarySourceIndex,
    progressByItemId: Map<String, ItemProgressSummary>,
): Map<String, LibraryRatingBadgeState> = buildMap {
    input.ratingByItemId.forEach { (itemId, rating) ->
        if (progressByItemId[itemId]?.isComplete == true) {
            put(itemId, itemRatingBadgeState(rating))
        }
    }
    if (input.isSeriesBrowseActive) return@buildMap
    if (input.selectedSource.profile.seriesGrouping != null) {
        putSeriesAverageRatings(
            issuesBySeriesKey = sourceIndex.issueGroupsFor(input.selectedSource),
            ratingByItemId = input.ratingByItemId,
            seriesContainerId = { key -> seriesContainerId(input.selectedSource, key) },
        )
    }
}

internal fun MutableMap<String, LibraryRatingBadgeState>.putSeriesAverageRatings(
    issuesBySeriesKey: Map<String, List<ReadableItem>>,
    ratingByItemId: Map<String, Int>,
    seriesContainerId: (String) -> String,
) {
    issuesBySeriesKey.forEach { (seriesKey, issues) ->
        val ratings = issues.mapNotNull { issue -> ratingByItemId[issue.id] }
        seriesAverageRatingBadgeState(ratings)?.let { badgeState ->
            put(seriesContainerId(seriesKey), badgeState)
        }
    }
}

internal fun buildCompletedRootSeriesProgressByItemId(
    issuesBySeriesKey: Map<String, List<ReadableItem>>,
    progressByItemId: Map<String, ItemProgressSummary>,
    seriesContainerId: (String) -> String,
): Map<String, ItemProgressSummary> = issuesBySeriesKey.mapNotNull { (seriesKey, issues) ->
    if (issues.isEmpty()) return@mapNotNull null
    val issueProgress = issues.map { issue -> progressByItemId[issue.id] }
    if (!issueProgress.all { progress -> progress?.isComplete == true }) return@mapNotNull null
    val lastReadAtEpochMillis = issueProgress.maxOf { progress -> progress?.lastReadAtEpochMillis ?: 0L }
    seriesContainerId(seriesKey) to ItemProgressSummary(
        label = "Finished",
        fraction = 1f,
        lastReadAtEpochMillis = lastReadAtEpochMillis,
        isFinished = true,
    )
}.toMap()

internal val LibraryDerivedStateInput.isSeriesBrowseActive: Boolean
    get() = selectedSource.profile.seriesGrouping != null && selectedSeriesKeys[selectedSource] != null

private val LibraryBrowseSourcePrefixes = SourceType.entries.associateWith { it.name.lowercase() }

private fun buildLibraryBrowseContextKey(
    input: LibraryDerivedStateInput,
): String {
    val source = input.selectedSource
    val prefix = LibraryBrowseSourcePrefixes.getValue(source)
    val seriesKey = input.selectedSeriesKeys[source].takeIf { source.profile.seriesGrouping != null }
    return seriesKey?.let { key ->
        "$prefix:series:${key.keyComponent()}:${libraryBrowseStateKeySuffix(input)}"
    } ?: input.orderedItemScope?.takeIf { source == SourceType.KAVITA && !it.isColdStart }?.let { scope ->
        "$prefix:ordered:${scope.key.keyComponent()}:${libraryBrowseStateKeySuffix(input)}"
    } ?: "$prefix:root:${libraryBrowseStateKeySuffix(input)}"
}

private fun libraryBrowseStateKeySuffix(
    input: LibraryDerivedStateInput,
): String = buildString {
    append("query=")
    append(input.selectedLibrarySearchQuery.keyComponent())
    append("|sort=")
    append(input.selectedLibrarySortMode.name)
    if (input.selectedLibrarySortReversed) append("-reversed")
    append("|filters=")
    append(input.selectedLibraryFilters.keyFragment())
}

private fun LibraryFilterState.keyFragment(): String = buildString {
    append("formats=")
    append(formats.map(FormatType::name).sorted().joinToString(","))
    append(";libraries=")
    append(libraries.sortedWith(String.CASE_INSENSITIVE_ORDER).joinToString(",") { value -> value.keyComponent() })
    append(";locations=")
    append(fileLocations.map { location -> location.name }.sorted().joinToString(","))
    append(";reading_statuses=")
    append(readingStatuses.map { status -> status.name }.sorted().joinToString(","))
    pages?.let { range ->
        append(";pages=${range.min ?: ""}-${range.max ?: ""}")
        if (range.includeUnknown) append("+unknown")
    }
    append(";authors=")
    append(authors.sortedWith(String.CASE_INSENSITIVE_ORDER).joinToString(",") { value -> value.keyComponent() })
    append(";series=")
    append(series.sortedWith(String.CASE_INSENSITIVE_ORDER).joinToString(",") { value -> value.keyComponent() })
    append(";publishers=")
    append(publishers.sortedWith(String.CASE_INSENSITIVE_ORDER).joinToString(",") { value -> value.keyComponent() })
    append(";genres=")
    append(genres.sortedWith(String.CASE_INSENSITIVE_ORDER).joinToString(",") { value -> value.keyComponent() })
    append(";tags=")
    append(tags.sortedWith(String.CASE_INSENSITIVE_ORDER).joinToString(",") { value -> value.keyComponent() })
    append(";languages=")
    append(languages.sortedWith(String.CASE_INSENSITIVE_ORDER).joinToString(",") { value -> value.keyComponent() })
    append(";places=")
    append(places.sortedWith(String.CASE_INSENSITIVE_ORDER).joinToString(",") { value -> value.keyComponent() })
    append(";times=")
    append(times.sortedWith(String.CASE_INSENSITIVE_ORDER).joinToString(",") { value -> value.keyComponent() })
    append(";moods=")
    append(moods.sortedWith(String.CASE_INSENSITIVE_ORDER).joinToString(",") { value -> value.keyComponent() })
}

private fun String.keyComponent(): String = Base64.getUrlEncoder()
    .withoutPadding()
    .encodeToString(toByteArray(Charsets.UTF_8))

private data class SourceIndexCacheKey(
    val libraries: IdentityBox<List<*>>,
    val items: IdentityBox<List<*>>,
) {
    constructor(
        libraries: List<*>,
        items: List<*>,
    ) : this(
        libraries = IdentityBox(libraries),
        items = IdentityBox(items),
    )
}

// Keyed by everything the filter facets actually depend on: the item set (source index + series /
// ordered scope), the current filters, local availability, and read status — but NOT
// raw reading progress. Small collections are compared by content so a rebuilt-but-equal map does
// not evict the cache.
private data class LibraryFilterFacetsCacheKey(
    val sourceIndexKey: SourceIndexCacheKey,
    val selectedSource: SourceType,
    val selectedSeriesKeys: Map<SourceType, String>,
    val orderedItemScope: LibraryOrderedItemScope?,
    val selectedLibraryFilters: LibraryFilterState,
    val locallyAvailableRemoteItemIds: Set<*>,
    val readingStatusByItemId: Map<*, *>,
    val pageCountByItemId: Map<*, *>,
)

private data class LibraryDerivedStateCacheKey(
    val sourceIndexKey: SourceIndexCacheKey,
    val selectedSource: SourceType,
    val selectedSeriesKeys: Map<SourceType, String>,
    val orderedItemScope: LibraryOrderedItemScope?,
    val selectedLibraryFilters: LibraryFilterState,
    val selectedLibrarySearchQuery: String,
    val selectedLibrarySortMode: com.example.unifiedreader.core.model.LibrarySortMode,
    val selectedLibrarySortReversed: Boolean,
    val progressByItemId: IdentityBox<Map<*, *>>,
    val ratingByItemId: Map<*, *>,
    val downloadedRemoteItemIds: IdentityBox<Set<*>>,
    val locallyAvailableRemoteItemIds: IdentityBox<Set<*>>,
    val downloadingRemoteItemIds: IdentityBox<Set<*>>,
    // Redundant with the keyed inputs that determine it in production, but part of the key so a
    // paged/non-paged compute can never collide (it changes `visibleItems`).
    val pagedGridActive: Boolean,
) {
    constructor(
        sourceIndexKey: SourceIndexCacheKey,
        selectedSource: SourceType,
        selectedSeriesKeys: Map<SourceType, String>,
        orderedItemScope: LibraryOrderedItemScope?,
        selectedLibraryFilters: LibraryFilterState,
        selectedLibrarySearchQuery: String,
        selectedLibrarySortMode: com.example.unifiedreader.core.model.LibrarySortMode,
        selectedLibrarySortReversed: Boolean,
        progressByItemId: Map<*, *>,
        ratingByItemId: Map<*, *>,
        downloadedRemoteItemIds: Set<*>,
        locallyAvailableRemoteItemIds: Set<*>,
        downloadingRemoteItemIds: Set<*>,
        pagedGridActive: Boolean,
    ) : this(
        sourceIndexKey = sourceIndexKey,
        selectedSource = selectedSource,
        selectedSeriesKeys = selectedSeriesKeys,
        orderedItemScope = orderedItemScope,
        selectedLibraryFilters = selectedLibraryFilters,
        selectedLibrarySearchQuery = selectedLibrarySearchQuery,
        selectedLibrarySortMode = selectedLibrarySortMode,
        selectedLibrarySortReversed = selectedLibrarySortReversed,
        progressByItemId = IdentityBox(progressByItemId),
        ratingByItemId = ratingByItemId,
        downloadedRemoteItemIds = IdentityBox(downloadedRemoteItemIds),
        locallyAvailableRemoteItemIds = IdentityBox(locallyAvailableRemoteItemIds),
        downloadingRemoteItemIds = IdentityBox(downloadingRemoteItemIds),
        pagedGridActive = pagedGridActive,
    )
}

private const val DERIVED_STATE_CACHE_LIMIT = 24
private const val FACETS_CACHE_LIMIT = 24
