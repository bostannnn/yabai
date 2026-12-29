package com.example.unifiedreader.feature.library

import com.example.unifiedreader.core.model.Library
import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.core.model.isStreamOnly
import com.example.unifiedreader.core.model.profile
import com.example.unifiedreader.core.model.SourceType
import com.example.unifiedreader.core.model.deriveSeriesGrouping
import com.example.unifiedreader.core.model.isSeriesContainer
import com.example.unifiedreader.core.model.seriesContainerId
import com.example.unifiedreader.core.model.seriesGroupKey

internal data class LibrarySourceIndex(
    private val librariesBySource: Map<SourceType, Map<String, String>>,
    private val rawItemsBySource: Map<SourceType, List<ReadableItem>>,
    private val rootItemsBySource: Map<SourceType, List<ReadableItem>>,
    private val issuesBySource: Map<SourceType, Map<String, List<ReadableItem>>>,
    private val itemsById: Map<String, ReadableItem>,
) {
    fun sourceItems(
        selectedSource: SourceType,
        selectedSeriesKeys: Map<SourceType, String>,
    ): List<ReadableItem> {
        val seriesKey = selectedSeriesKeys[selectedSource]
        return if (seriesKey != null && selectedSource.profile.seriesGrouping != null) {
            issueGroupsFor(selectedSource)[seriesKey].orEmpty()
        } else {
            rootItemsBySource[selectedSource].orEmpty()
        }
    }

    fun selectedSourceLibraryTitlesById(
        sourceType: SourceType,
    ): Map<String, String> = librariesBySource[sourceType].orEmpty()

    fun rawSourceItems(
        selectedSource: SourceType,
    ): List<ReadableItem> = rawItemsBySource[selectedSource].orEmpty()

    fun resolveDownloadActionItems(
        selectedItem: ReadableItem,
    ): List<ReadableItem> = when {
        selectedItem.isSeriesContainer() -> {
            val issues = selectedItem.remoteId?.let(issueGroupsFor(selectedItem.sourceType)::get).orEmpty()
            if (selectedItem.sourceType.profile.streamOnlyFileTypes.isEmpty()) issues else issues.filterNot(ReadableItem::isStreamOnly)
        }
        selectedItem.isStreamOnly() -> emptyList()
        else -> listOf(selectedItem)
    }

    fun trackedRemoteDownloadItemIds(
        selectedItem: ReadableItem,
    ): Set<String> = buildSet {
        add(selectedItem.id)
        addAll(resolveDownloadActionItems(selectedItem).map(ReadableItem::id))
        selectedItem.seriesGroupKey()?.let { key -> add(seriesContainerId(selectedItem.sourceType, key)) }
    }

    fun itemById(
        itemId: String,
    ): ReadableItem? = itemsById[itemId]

    fun issueGroupsFor(
        sourceType: SourceType,
    ): Map<String, List<ReadableItem>> = issuesBySource[sourceType].orEmpty()

    companion object {
        fun build(
            libraries: List<Library>,
            items: List<ReadableItem>,
        ): LibrarySourceIndex {
            val librariesBySource = libraries
                .groupBy(Library::sourceType)
                .mapValues { (_, librariesForSource) ->
                    librariesForSource.associate { library -> library.id to library.title }
                }
            val rawItemsBySource = items.groupBy(ReadableItem::sourceType)
            val issuesBySource = mutableMapOf<SourceType, Map<String, List<ReadableItem>>>()
            val rootItemsBySource = SourceType.entries.associateWith { source ->
                val sourceItems = rawItemsBySource[source].orEmpty()
                if (source.profile.seriesGrouping == null) {
                    sourceItems
                } else {
                    val grouping = deriveSeriesGrouping(source, sourceItems)
                    issuesBySource[source] = grouping.issuesBySeriesKey
                    grouping.rootItems
                }
            }
            return LibrarySourceIndex(
                librariesBySource = librariesBySource,
                rawItemsBySource = rawItemsBySource,
                rootItemsBySource = rootItemsBySource,
                issuesBySource = issuesBySource,
                itemsById = items.associateBy(ReadableItem::id),
            )
        }
    }
}
