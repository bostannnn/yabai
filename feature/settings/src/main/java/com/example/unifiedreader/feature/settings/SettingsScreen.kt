package com.example.unifiedreader.feature.settings

import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxHeight
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.layout.widthIn
import androidx.compose.runtime.Composable
import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberUpdatedState
import androidx.compose.runtime.setValue
import androidx.compose.ui.Modifier
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp
import com.example.unifiedreader.core.model.LibraryFilterPanel
import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.core.model.SourceType
import com.example.unifiedreader.feature.navigation.DrawerOrderSettingsGroup
import com.example.unifiedreader.feature.navigation.SourceBookPreview
import com.example.unifiedreader.feature.reader.preferences.ComicReaderMode
import com.example.unifiedreader.feature.reader.preferences.ComicReadingDirection
import com.example.unifiedreader.feature.translation.LocalTranslationService
import com.example.unifiedreader.feature.translation.TranslationSettingsContent
import com.example.unifiedreader.feature.updates.AppUpdateActions
import com.example.unifiedreader.feature.updates.AppUpdateState
import com.example.unifiedreader.ui.components.AppLayout
import com.example.unifiedreader.ui.components.AppScreenBack
import com.example.unifiedreader.ui.components.AppScreenHost
import com.example.unifiedreader.ui.components.AppScreenTransition
import com.example.unifiedreader.ui.components.AppTopBarDefaults
import com.example.unifiedreader.ui.components.appGutter
import com.example.unifiedreader.ui.components.currentAppWindowWidth

/**
 * The settings route: a hub of grouped rows and one page per thing that needs a form. On a
 * wide window the hub stays as a side column; on a narrow one the open [page] slides in over
 * it, the caller's top bar shows a back arrow, and back (or the predictive gesture) returns to
 * the hub.
 */
@Composable
fun SettingsScreen(
    page: SettingsPage?,
    onPageChanged: (SettingsPage?) -> Unit,
    themeMode: ThemeMode,
    onThemeModeSelected: (ThemeMode) -> Unit,
    sources: List<SourceSettingsEntry>,
    sourceOrder: List<SourceType>,
    onSourceOrderChanged: (List<SourceType>) -> Unit,
    libraryFilterPanelsBySource: Map<SourceType, List<LibraryFilterPanel>>,
    onLibraryFilterPanelsChanged: (SourceType, List<LibraryFilterPanel>) -> Unit,
    syncSettings: SyncSettingsUiState,
    onRetrySync: () -> Unit,
    onKeepUploadsOnDevice: () -> Unit,
    onLibraryDirectionSelected: (String, ComicReadingDirection) -> Unit,
    onLibraryReaderModeSelected: (String, ComicReaderMode) -> Unit,
    versionName: String,
    barInset: Dp = AppTopBarDefaults.contentInset,
    // False where the dock or the rail navigates: the hub's bar is then empty, and the hub starts in its place.
    hubHasMenuButton: Boolean = true,
    modifier: Modifier = Modifier,
    updateState: AppUpdateState = AppUpdateState(),
    updateActions: AppUpdateActions = AppUpdateActions(),
    // For the top bar: whether anything has scrolled under it (it then needs its glass).
    onScrolledChanged: (Boolean) -> Unit = {},
    // Settings › Tags, from the library; no Tags row without it.
    tagsPage: SettingsTagsPage? = null,
    catalog: List<ReadableItem> = emptyList(),
    cover: (@Composable (ReadableItem, Modifier) -> Unit)? = null,
) {
    val installedVersion = versionName.ifBlank { updateState.currentVersion }
    val usesSidePane = settingsUsesSidePane(currentAppWindowWidth())
    val contentTopInset = if (usesSidePane) barInset - AppTopBarDefaults.height else barInset
    val hubTopInset = if (hubHasMenuButton) contentTopInset else barInset - AppTopBarDefaults.height
    var hubScrolled by remember { mutableStateOf(false) }
    var pageScrolled by remember { mutableStateOf(false) }
    val hubScroll = remember { SettingsScrollReporter { hubScrolled = it } }
    val pageScroll = remember { SettingsScrollReporter { pageScrolled = it } }
    val scrolled = when {
        usesSidePane -> hubScrolled || pageScrolled
        page == null -> hubScrolled
        else -> pageScrolled
    }
    val latestOnScrolledChanged by rememberUpdatedState(onScrolledChanged)
    LaunchedEffect(scrolled) { latestOnScrolledChanged(scrolled) }
    val orderedSources = remember(sources, sourceOrder) {
        orderedSourceSettingsEntries(sources, sourceOrder)
    }
    RestoreAccountOnLeave(page, orderedSources)
    val syncPage: @Composable (SettingsPage, Dp) -> Unit = { openPage, horizontalPadding ->
        SyncStatusSettingsPage(
            state = syncSettings.forSyncPage(openPage), shared = openPage == SettingsPage.SyncStatus,
            catalog = catalog, cover = cover, onRetrySync = onRetrySync,
            onKeepUploadsOnDevice = { if (openPage == page) onKeepUploadsOnDevice() },
            contentTopInset = contentTopInset, horizontalPadding = horizontalPadding,
        )
    }
    val pageContent: @Composable (SettingsPage, Dp) -> Unit = { openPage, horizontalPadding ->
        CompositionLocalProvider(LocalSettingsScrollReporter provides pageScroll) {
            when (openPage) {
                SettingsPage.Theme -> ThemeSettingsPage(
                    themeMode = themeMode,
                    onThemeModeSelected = onThemeModeSelected,
                    contentTopInset = contentTopInset,
                    horizontalPadding = horizontalPadding,
                )
                is SettingsPage.Source -> orderedSources.firstOrNull { it.sourceType == openPage.sourceType }?.let { entry ->
                    SourceSettingsPage(
                        entry = entry,
                        catalog = catalog,
                        uploadLabel = syncSettings.uploadLabel(entry.sourceType),
                        onOpen = { topic -> onPageChanged(SettingsPage.SourceDetail(entry.sourceType, topic)) },
                        contentTopInset = contentTopInset,
                        horizontalPadding = horizontalPadding,
                    )
                }
                is SettingsPage.SourceDetail -> orderedSources.firstOrNull { it.sourceType == openPage.sourceType }?.let { entry ->
                    when (openPage.topic) {
                        SourceTopic.Account -> SourceAccountPage(
                            entry, onDone = { onPageChanged(openPage.parent) }, contentTopInset, horizontalPadding,
                        )
                        SourceTopic.SyncStatus -> syncPage(openPage, horizontalPadding)
                        SourceTopic.Covers -> CoverCachePage(entry, catalog, cover, contentTopInset, horizontalPadding)
                        SourceTopic.ReadingDefaults -> ReadingDefaultsPage(
                            entry, onLibraryDirectionSelected, onLibraryReaderModeSelected, contentTopInset, horizontalPadding,
                        )
                    }
                }
                SettingsPage.FilterChips -> FilterChipsSettingsPage(
                    sourceOrder = sourceOrder,
                    filterPanelsBySource = libraryFilterPanelsBySource,
                    onFilterPanelsChanged = onLibraryFilterPanelsChanged,
                    contentTopInset = contentTopInset,
                    horizontalPadding = horizontalPadding,
                )
                SettingsPage.Tags -> SettingsPageContainer(
                    contentTopInset = contentTopInset,
                    horizontalPadding = horizontalPadding,
                ) {
                    tagsPage?.content?.invoke()
                }
                SettingsPage.DrawerOrder -> SettingsPageContainer(
                    contentTopInset = contentTopInset,
                    horizontalPadding = horizontalPadding,
                ) {
                    DrawerOrderSettingsGroup(
                        summaries = remember(sourceOrder, sources, catalog) {
                            orderSummaries(sourceOrder, sources, catalog)
                        },
                        sourceOrder = sourceOrder,
                        onSourceOrderChanged = onSourceOrderChanged,
                    )
                }
                SettingsPage.SyncStatus -> syncPage(openPage, horizontalPadding)
                SettingsPage.Translation -> {
                    val translation = LocalTranslationService.current
                    if (translation != null) {
                        SettingsPageContainer(
                            contentTopInset = contentTopInset,
                            horizontalPadding = horizontalPadding,
                        ) {
                            TranslationSettingsContent(translation)
                        }
                    }
                }
                SettingsPage.Version -> VersionSettingsPage(
                    versionName = installedVersion,
                    state = updateState,
                    actions = updateActions,
                    contentTopInset = contentTopInset,
                    horizontalPadding = horizontalPadding,
                )
                SettingsPage.Licenses -> LicensesSettingsPage(
                    onOpenNotice = { name -> onPageChanged(SettingsPage.License(name)) },
                    contentTopInset = contentTopInset,
                    horizontalPadding = horizontalPadding,
                )
                is SettingsPage.License -> LicenseNoticePage(
                    name = openPage.name,
                    contentTopInset = contentTopInset,
                    horizontalPadding = horizontalPadding,
                )
            }
        }
    }
    val hub: @Composable (SettingsPage?, Dp, Modifier) -> Unit = { selected, horizontalPadding, hubModifier ->
        CompositionLocalProvider(LocalSettingsScrollReporter provides hubScroll) {
            SettingsHub(
                themeMode = themeMode,
                sources = orderedSources,
                sourceOrder = sourceOrder,
                filterPanelsBySource = libraryFilterPanelsBySource,
                syncSettings = syncSettings,
                tagsSummary = tagsPage?.summary,
                versionName = installedVersion,
                selectedPage = selected,
                onOpenPage = onPageChanged,
                contentTopInset = hubTopInset,
                horizontalPadding = horizontalPadding,
                modifier = hubModifier,
            )
        }
    }

    if (usesSidePane) {
        val shownPage = page ?: SettingsPage.Theme
        // Both panes start under the status bar, a gutter apart: beside the hub nothing is in the
        // top bar, and the page's name stands on the line of the hub's.
        val gutter = appGutter()
        Row(
            modifier = modifier
                .fillMaxSize()
                .padding(horizontal = gutter),
            horizontalArrangement = Arrangement.spacedBy(gutter),
        ) {
            hub(shownPage, 0.dp, Modifier.width(AppLayout.listPaneWidth).fillMaxHeight())
            AppScreenHost(
                screen = shownPage,
                modifier = Modifier.weight(1f).widthIn(max = SettingsPageMaxWidth).fillMaxHeight(),
                // A page opened from another steps back to it beside the hub.
                back = shownPage.parent?.let { parent -> AppScreenBack(target = parent) { onPageChanged(parent) } },
            ) { openPage ->
                val title = SettingsPaneTitle(openPage.title, openPage.parent?.let { parent -> { onPageChanged(parent) } })
                CompositionLocalProvider(LocalSettingsPaneTitle provides title) { pageContent(openPage, 0.dp) }
            }
        }
    } else {
        AppScreenHost(
            screen = page,
            modifier = modifier.fillMaxSize(),
            back = page?.let { open -> AppScreenBack<SettingsPage?>(target = open.parent) { onPageChanged(open.parent) } },
            transitionFor = { from, to ->
                when {
                    from == null || to?.parent == from -> AppScreenTransition.Forward
                    to == null || from.parent == to -> AppScreenTransition.Backward
                    else -> AppScreenTransition.FadeThrough
                }
            },
        ) { openPage ->
            if (openPage == null) {
                hub(null, appGutter(), Modifier)
            } else {
                pageContent(openPage, appGutter())
            }
        }
    }
}

private fun orderSummaries(
    order: List<SourceType>,
    sources: List<SourceSettingsEntry>,
    catalog: List<ReadableItem>,
): Map<SourceType, String> = order.associateWith { source ->
    if (source == SourceType.LOCAL || sources.any { it.sourceType == source && it.connection.hasStoredSession }) {
        SourceBookPreview(source, catalog).label
    } else "Not connected"
}
