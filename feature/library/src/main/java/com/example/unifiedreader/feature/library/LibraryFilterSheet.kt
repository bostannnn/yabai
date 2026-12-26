package com.example.unifiedreader.feature.library

import androidx.compose.animation.core.VisibilityThreshold
import androidx.compose.foundation.BorderStroke
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.LazyListState
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.lazy.rememberLazyListState
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.runtime.setValue
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.alpha
import androidx.compose.ui.graphics.compositeOver
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.unit.IntOffset
import androidx.compose.ui.unit.dp
import com.example.unifiedreader.core.model.LibraryFilterFacets
import com.example.unifiedreader.core.model.LibraryFilterPanel
import com.example.unifiedreader.core.model.LibraryFilterState
import com.example.unifiedreader.core.model.LibraryView
import com.example.unifiedreader.ui.components.AppLayout
import com.example.unifiedreader.ui.components.AppPanel
import com.example.unifiedreader.ui.components.AppSheetDivider
import com.example.unifiedreader.ui.components.LoopDetailSheet
import com.example.unifiedreader.ui.components.followsSheet
import com.example.unifiedreader.ui.theme.AppMotion
import com.example.unifiedreader.ui.theme.LocalLoopColors

/**
 * Filters opened on a list's behalf: [title] in the header ("New smart list", the list's name),
 * and at the foot [cancelLabel] and [primaryLabel] ("Save as list", "Save changes") instead of
 * Save as list and Show.
 */
data class LibraryFilterListMode(
    val title: String,
    val primaryLabel: String,
    val onPrimary: (String) -> Unit,
    val onCancel: () -> Unit,
    val cancelLabel: String = "Cancel",
    val primaryEnabled: Boolean = true,
    // How many books the list held before these changes: the line then says "12 match now · 8 before".
    val countBefore: Int? = null,
)

/**
 * Every library filter in one side sheet (a bottom sheet on phones). What is asked most stands open: how far you have
 * read, six genres told by their covers, library, format and place. Every longer list is a row with what is picked in
 * it, and opens its own page inside the sheet; the search finds a value in any of them. Filters apply as they are
 * tapped; "Show 36 books" closes the sheet. [shownCount] is what the grid shows now, of [totalCount] in this view.
 */
@Composable
fun LibraryFilterSheet(
    filterPanels: List<LibraryFilterPanel>,
    filterState: LibraryFilterState,
    filterFacets: LibraryFilterFacets,
    libraryTitlesById: Map<String, String>,
    shownCount: Int,
    totalCount: Int?,
    initialPanel: LibraryFilterPanel?,
    onFilterStateChanged: (LibraryFilterState) -> Unit,
    onClearFilters: () -> Unit,
    onDismiss: () -> Unit,
    // Save as list, beside Show: keeps these filters as a smart list. Null where it isn't offered.
    onSaveAsList: (() -> Unit)? = null,
    // The panel opened on a list's behalf: its title and its own two buttons instead of Save as list.
    listMode: LibraryFilterListMode? = null,
    // The books behind each value; without them the values stand alone.
    covers: LibraryFilterCovers? = null,
) {
    val saved = listMode?.takeIf { it.countBefore != null }
    var editing by rememberSaveable(saved?.title) { mutableStateOf(initialPanel != null) }
    var name by rememberSaveable(saved?.title) { mutableStateOf(saved?.title.orEmpty()) }
    LoopDetailSheet(onDismissRequest = saved?.onCancel ?: onDismiss) {
        if (saved != null && !editing) {
            SavedFilterSummary(
                mode = saved, name = name, onName = { name = it }, shownCount = shownCount,
                filters = appliedLibraryFilters(filterState, filterPanels, libraryTitlesById),
                onEdit = { editing = true }, onClose = { dismiss() }, modifier = Modifier.weight(1f, fill = false),
            )
            return@LoopDetailSheet
        }
        val close = { if (saved == null) dismiss() else editing = false }
        LibraryFilterContent(
            docked = false,
            filterPanels = filterPanels,
            filterState = filterState,
            filterFacets = filterFacets,
            libraryTitlesById = libraryTitlesById,
            shownCount = shownCount,
            totalCount = totalCount,
            initialPanel = initialPanel,
            openRequest = 0,
            onFilterStateChanged = onFilterStateChanged,
            onClearFilters = onClearFilters,
            onClose = close,
            onSaveAsList = onSaveAsList,
            listMode = saved?.copy(primaryLabel = "Done", onPrimary = { editing = false }) ?: listMode,
            covers = covers,
            modifier = Modifier.weight(1f, fill = false),
        )
    }
}

/**
 * The filters docked beside the library on an Expanded window: the sheet's content in a panel that
 * stays open while the books change behind every tap, so it has no Show button, only Save as list.
 * [openRequest] changes each time an applied value's chip asks for its section ([initialPanel]).
 */
@Composable
internal fun LibraryFilterDockedPanel(
    filterPanels: List<LibraryFilterPanel>,
    filterState: LibraryFilterState,
    filterFacets: LibraryFilterFacets,
    libraryTitlesById: Map<String, String>,
    shownCount: Int,
    totalCount: Int?,
    initialPanel: LibraryFilterPanel?,
    openRequest: Int,
    onFilterStateChanged: (LibraryFilterState) -> Unit,
    onClearFilters: () -> Unit,
    onHide: () -> Unit,
    onSaveAsList: (() -> Unit)?,
    modifier: Modifier = Modifier,
    listMode: LibraryFilterListMode? = null,
    covers: LibraryFilterCovers? = null,
    // What the heading over the covers already names: it gets no chip.
    headingView: LibraryView = LibraryView.All,
) {
    AppPanel(
        modifier = modifier,
        shape = RoundedCornerShape(DockedPanelRadius),
        color = LocalLoopColors.current.run { onBackground.copy(alpha = 0.035f).compositeOver(background) },
        contentColor = LocalLoopColors.current.onBackground,
        border = BorderStroke(DockedPanelBorder, LocalLoopColors.current.run {
            if (highContrast) hair else onBackground.copy(alpha = DockedPanelEdge)
        }),
    ) {
        LibraryFilterContent(
            docked = true,
            filterPanels = filterPanels,
            filterState = filterState,
            filterFacets = filterFacets,
            libraryTitlesById = libraryTitlesById,
            shownCount = shownCount,
            totalCount = totalCount,
            initialPanel = initialPanel,
            openRequest = openRequest,
            onFilterStateChanged = onFilterStateChanged,
            onClearFilters = onClearFilters,
            onClose = onHide,
            onSaveAsList = onSaveAsList,
            listMode = listMode,
            covers = covers,
            headingView = headingView,
            modifier = Modifier.weight(1f),
        )
    }
}

private fun initialFilterPage(
    panel: LibraryFilterPanel?,
    panels: List<LibraryFilterPanel>,
): LibraryFilterPanel? = panel?.takeIf { (it.opensAsPage || it == LibraryFilterPanel.Pages) && it in panels }

@Composable
private fun LibraryFilterContent(
    docked: Boolean,
    filterPanels: List<LibraryFilterPanel>,
    filterState: LibraryFilterState,
    filterFacets: LibraryFilterFacets,
    libraryTitlesById: Map<String, String>,
    shownCount: Int,
    totalCount: Int?,
    initialPanel: LibraryFilterPanel?,
    openRequest: Int,
    onFilterStateChanged: (LibraryFilterState) -> Unit,
    onClearFilters: () -> Unit,
    onClose: () -> Unit,
    onSaveAsList: (() -> Unit)?,
    listMode: LibraryFilterListMode?,
    modifier: Modifier = Modifier,
    covers: LibraryFilterCovers? = null,
    headingView: LibraryView = LibraryView.All,
) {
    // Another library or source starts over; a pick keeps what the panel already offers.
    val offered = remember(filterPanels, libraryTitlesById, totalCount) { LibraryFilterOffered() }
    PrepareLibraryFilterCovers(covers)
    val languages = remember(offered, filterFacets, filterState) {
        LibraryFilterLanguages(offered.steady(filterFacets), filterState)
    }
    CoversAfterRows {
        LibraryFilterPages(
            docked, offered, filterPanels, languages.state, languages.facets, libraryTitlesById, shownCount, totalCount,
            initialPanel, openRequest, { changed -> onFilterStateChanged(languages.restore(changed)) }, onClearFilters,
            onClose, onSaveAsList, listMode, headingView, modifier, covers,
        )
    }
}

@Composable
private fun LibraryFilterPages(
    docked: Boolean,
    offered: LibraryFilterOffered,
    filterPanels: List<LibraryFilterPanel>,
    filterState: LibraryFilterState,
    filterFacets: LibraryFilterFacets,
    libraryTitlesById: Map<String, String>,
    shownCount: Int,
    totalCount: Int?,
    initialPanel: LibraryFilterPanel?,
    openRequest: Int,
    onFilterStateChanged: (LibraryFilterState) -> Unit,
    onClearFilters: () -> Unit,
    onClose: () -> Unit,
    onSaveAsList: (() -> Unit)?,
    listMode: LibraryFilterListMode?,
    headingView: LibraryView,
    modifier: Modifier = Modifier,
    covers: LibraryFilterCovers? = null,
) {
    // The facet page on screen; null is the overview.
    var page by rememberSaveable { mutableStateOf(initialFilterPage(initialPanel, filterPanels)) }
    var findQuery by rememberSaveable { mutableStateOf("") }
    // A docked panel stays open: an applied value's chip opens its section again.
    LaunchedEffect(openRequest) {
        if (openRequest != 0) page = initialFilterPage(initialPanel, filterPanels)
    }
    // Kept out here so the overview comes back where it was left.
    val overviewListState = rememberLazyListState()
    val saveInHeader = docked && listMode == null && LocalDensity.current.fontScale <= 1.3f
    Column(modifier = modifier.fillMaxWidth()) {
        FilterPageHost(
            page = page,
            docked = docked,
            onBack = { page = null },
            onHide = onClose,
            modifier = Modifier.weight(1f, fill = docked),
        ) { shown ->
            if (shown == null) {
                LibraryFilterOverview(
                    docked = docked,
                    offered = offered,
                    filterPanels = filterPanels,
                    filterState = filterState,
                    filterFacets = filterFacets,
                    libraryTitlesById = libraryTitlesById,
                    shownCount = shownCount,
                    totalCount = totalCount,
                    findQuery = findQuery,
                    onFindQueryChanged = { query -> findQuery = query },
                    listState = overviewListState,
                    onFilterStateChanged = onFilterStateChanged,
                    onClearFilters = onClearFilters,
                    onOpenPage = { panel -> page = panel },
                    onClose = onClose,
                    onHeaderSave = onSaveAsList.takeIf { saveInHeader },
                    title = listMode?.title ?: "Filters",
                    countBefore = listMode?.countBefore,
                    covers = covers,
                    headingView = headingView,
                )
            } else {
                LibraryFilterDetail(
                    shown, filterState, filterFacets, libraryTitlesById, shownCount, onFilterStateChanged,
                    onBack = { page = null }, onClose = onClose, covers = covers,
                )
            }
        }
        if (page != null) {
            FilterDetailDone { page = null }
            return@Column
        }
        when {
            listMode != null -> LibraryFilterListFoot(listMode)
            docked -> if (!saveInHeader) DockedSaveFooter(filterState, onSaveAsList)
            else -> LibraryFilterSheetFoot(shownCount, onSaveAsList, onClose)
        }
    }
}

/** The page a row of the overview opens: the lengths, or a long section's values. */
@Composable
private fun LibraryFilterDetail(
    panel: LibraryFilterPanel,
    filterState: LibraryFilterState,
    filterFacets: LibraryFilterFacets,
    libraryTitlesById: Map<String, String>,
    shownCount: Int,
    onFilterStateChanged: (LibraryFilterState) -> Unit,
    onBack: () -> Unit,
    onClose: () -> Unit,
    covers: LibraryFilterCovers?,
) {
    if (panel == LibraryFilterPanel.Pages) {
        LibraryLengthPage(
            state = filterState, facets = filterFacets, shownCount = shownCount,
            onFilterStateChanged = onFilterStateChanged, onBack = onBack, onClose = onClose,
        )
    } else {
        LibraryFilterFacetPage(
            panel = panel, filterState = filterState, filterFacets = filterFacets, libraryTitlesById = libraryTitlesById,
            onFilterStateChanged = onFilterStateChanged, onBack = onBack, onClose = onClose, covers = covers,
        )
    }
}

@Composable
private fun LibraryFilterOverview(
    docked: Boolean,
    offered: LibraryFilterOffered,
    filterPanels: List<LibraryFilterPanel>,
    filterState: LibraryFilterState,
    filterFacets: LibraryFilterFacets,
    libraryTitlesById: Map<String, String>,
    shownCount: Int,
    totalCount: Int?,
    findQuery: String,
    onFindQueryChanged: (String) -> Unit,
    listState: LazyListState,
    onFilterStateChanged: (LibraryFilterState) -> Unit,
    onClearFilters: () -> Unit,
    onOpenPage: (LibraryFilterPanel) -> Unit,
    onHeaderSave: (() -> Unit)?,
    onClose: () -> Unit,
    title: String,
    headingView: LibraryView,
    countBefore: Int? = null,
    covers: LibraryFilterCovers? = null,
) {
    // The sections with something to offer (Pages while it has lengths, Library while there is more than one), and
    // those a pick has emptied since the panel opened.
    val withChoice = remember(filterPanels, filterState, filterFacets, libraryTitlesById) {
        libraryFilterSectionsWithChoice(filterPanels, filterState, filterFacets, libraryTitlesById)
    }
    val sections = remember(offered, filterPanels, withChoice) {
        libraryFilterOverviewOrder(offered.sections(filterPanels, withChoice))
    }
    val findGroups = remember(findQuery, filterPanels, filterState, filterFacets, libraryTitlesById) {
        libraryFilterFindGroups(findQuery, filterPanels, filterState, filterFacets, libraryTitlesById)
    }
    Column(modifier = Modifier.fillMaxWidth()) {
        FilterOverviewHeader(
            title, docked, countBefore, shownCount, totalCount, !filterState.isEmpty, covers, onHeaderSave, onClose,
        )
        FilterOverviewSearch(findQuery, onFindQueryChanged)
        val choices = appliedLibraryFilters(filterState, filterPanels, libraryTitlesById).besides(headingView)
        if (choices.isNotEmpty()) FilterChoices(choices, onOpenPage, onFilterStateChanged, onClearFilters)
        LazyColumn(
            state = listState,
            modifier = Modifier.weight(1f, fill = docked),
            contentPadding = PaddingValues(bottom = AppLayout.headingGap),
        ) {
            if (findQuery.isNotBlank()) {
                item(key = "find") {
                    LibraryFilterFindResults(findGroups, filterState, covers, onFilterStateChanged) { onFindQueryChanged("") }
                }
                return@LazyColumn
            }
            items(sections, key = { panel -> "section:${panel.name}" }) { panel ->
                // A pick that adds or drops sections moves the ones below instead of cutting.
                Column(
                    Modifier.fillMaxWidth().animateItem(
                        fadeInSpec = AppMotion.effects(),
                        placementSpec = AppMotion.spatial(IntOffset.VisibilityThreshold),
                        fadeOutSpec = AppMotion.effects(),
                    ),
                ) {
                    val choice = panel in withChoice
                    when {
                        !panel.opensInPlace -> {
                            AppSheetDivider(Modifier.followsSheet())
                            LibraryFilterFacetRow(panel, choice, filterState, filterFacets, libraryTitlesById) { onOpenPage(panel) }
                        }
                        choice -> LibraryFilterOpenSection(
                            panel, filterState, filterFacets, libraryTitlesById, covers, onFilterStateChanged,
                            onShowAll = { onOpenPage(panel) },
                        )
                        else -> LibraryFilterNothingSection(panel)
                    }
                }
            }
        }
    }
}

/** The state with one panel's selection removed: a facet page's Clear. */
internal fun LibraryFilterState.clearing(panel: LibraryFilterPanel): LibraryFilterState = when (panel) {
    LibraryFilterPanel.Format -> copy(formats = emptySet())
    LibraryFilterPanel.Library -> copy(libraries = emptySet())
    LibraryFilterPanel.Location -> copy(fileLocations = emptySet())
    LibraryFilterPanel.ReadingStatus -> copy(readingStatuses = emptySet())
    LibraryFilterPanel.Pages -> copy(pages = null)
    LibraryFilterPanel.Author -> copy(authors = emptySet())
    LibraryFilterPanel.Series -> copy(series = emptySet())
    LibraryFilterPanel.Publisher -> copy(publishers = emptySet())
    LibraryFilterPanel.Genre -> copy(genres = emptySet())
    LibraryFilterPanel.Tag -> copy(tags = emptySet())
    LibraryFilterPanel.Language -> copy(languages = emptySet())
    LibraryFilterPanel.SetIn -> copy(places = emptySet())
    LibraryFilterPanel.When -> copy(times = emptySet())
    LibraryFilterPanel.Mood -> copy(moods = emptySet())
}

private const val DockedPanelEdge = 0.15f
private val DockedPanelBorder = 1.dp
private val DockedPanelRadius = 24.dp
