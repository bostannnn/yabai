package com.example.unifiedreader.core.model

/** One row at a time. A row failing one filter contributes only to that filter's panel.
 *  With two or more misses no single panel can bring it back. */
internal class ContextualFacetTally(private val tagKindOf: (String) -> LibraryTagKind) {
    val formats = sortedMapOf<FormatType, Int>()
    val fileLocations = sortedMapOf<LibraryFileLocation, Int>()
    val readingStatuses = LibraryReadingStatus.entries.associateWithTo(linkedMapOf()) { 0 }
    val pages = LibraryPageTally()
    val views = LibraryViewTally()
    val libraries = TextFacetTally()
    val authors = TextFacetTally()
    val series = TextFacetTally()
    val publishers = TextFacetTally()
    val genres = TextFacetTally()
    val tags = TextFacetTally()
    val languages = TextFacetTally()
    val places = TextFacetTally()
    val times = TextFacetTally()
    val moods = TextFacetTally()

    private val missed = java.util.EnumSet.noneOf(LibraryFilterPanel::class.java)

    fun check(panel: LibraryFilterPanel, matches: Boolean) {
        if (!matches) missed.add(panel)
    }

    private fun counts(panel: LibraryFilterPanel): Boolean = missed.isEmpty() || panel in missed

    fun add(
        item: ReadableItem,
        location: LibraryFileLocation,
        status: LibraryReadingStatus?,
        pageCount: Int?,
        metadata: ReadableItemFacetMetadata,
    ) {
        // Views and the domains of the enum chips always describe the unfiltered catalog.
        views.add(item.facetLibraries, location, status)
        item.facetFormats.forEach { formats.putIfAbsent(it, 0) }
        fileLocations.putIfAbsent(location, 0)
        if (missed.size <= 1) {
            if (counts(LibraryFilterPanel.Format)) item.facetFormats.forEach { formats.merge(it, 1, Int::plus) }
            if (counts(LibraryFilterPanel.Location)) fileLocations.merge(location, 1, Int::plus)
            if (counts(LibraryFilterPanel.ReadingStatus) && status != null) readingStatuses.merge(status, 1, Int::plus)
            if (counts(LibraryFilterPanel.Pages)) pages.add(pageCount)
            if (counts(LibraryFilterPanel.Library)) libraries.add(item.facetLibraries)
            addMetadata(metadata)
        }
        missed.clear()
    }

    private fun addMetadata(metadata: ReadableItemFacetMetadata) {
        if (counts(LibraryFilterPanel.Author)) authors.add(metadata.authors)
        if (counts(LibraryFilterPanel.Series)) series.add(metadata.series)
        if (counts(LibraryFilterPanel.Publisher)) publishers.add(metadata.publishers)
        if (counts(LibraryFilterPanel.Genre)) genres.add(metadata.genres)
        if (counts(LibraryFilterPanel.Language)) languages.add(metadata.languages)
        if (counts(LibraryFilterPanel.Mood)) moods.add(metadata.moods)
        if (counts(LibraryFilterPanel.Tag)) tags.add(metadata.tags.filter { tagKindOf(it) == LibraryTagKind.THEME })
        if (counts(LibraryFilterPanel.SetIn)) places.add(metadata.libraryFilterPlaces(tagKindOf))
        if (counts(LibraryFilterPanel.When)) times.add(metadata.libraryFilterTimes(tagKindOf))
    }
}
