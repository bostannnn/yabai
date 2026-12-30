package com.example.unifiedreader.feature.settings

import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.ColumnScope
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.semantics.heading
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.unit.Dp
import androidx.lifecycle.compose.collectAsStateWithLifecycle
import com.example.unifiedreader.core.model.LibraryFilterPanel
import com.example.unifiedreader.core.model.SourceType
import com.example.unifiedreader.core.model.displayName
import com.example.unifiedreader.core.model.resolveLibraryFilterPanels
import com.example.unifiedreader.feature.navigation.navigationIcon
import com.example.unifiedreader.feature.translation.LocalTranslationService
import com.example.unifiedreader.feature.translation.translationHubSummary
import com.example.unifiedreader.ui.components.AppDivider
import com.example.unifiedreader.ui.components.AppIcons
import com.example.unifiedreader.ui.components.AppLayout
import com.example.unifiedreader.ui.components.AppSettingsGroup
import com.example.unifiedreader.ui.components.AppSettingsRow
import com.example.unifiedreader.ui.components.AppWindowWidth
import com.example.unifiedreader.ui.components.LoopIcons
import com.example.unifiedreader.ui.components.appGutter
import com.example.unifiedreader.ui.components.currentAppWindowWidth
import com.example.unifiedreader.ui.theme.LocalLoopColors

/** The settings front page: grouped rows that each say their current value and open a page. */
@Composable
internal fun SettingsHub(
    themeMode: ThemeMode,
    sources: List<SourceSettingsEntry>,
    sourceOrder: List<SourceType>,
    filterPanelsBySource: Map<SourceType, List<LibraryFilterPanel>>,
    syncSettings: SyncSettingsUiState,
    tagsSummary: String?,
    versionName: String,
    selectedPage: SettingsPage?,
    onOpenPage: (SettingsPage) -> Unit,
    contentTopInset: Dp,
    modifier: Modifier = Modifier,
    horizontalPadding: Dp = appGutter(),
) {
    SettingsPageContainer(
        contentTopInset = contentTopInset,
        modifier = modifier,
        horizontalPadding = horizontalPadding,
    ) {
        Text(
            "Settings", Modifier.semantics { heading() },
            style = MaterialTheme.typography.run {
                if (currentAppWindowWidth() == AppWindowWidth.Compact) displaySmall else displayMedium
            },
            color = LocalLoopColors.current.onBackground,
        )
        HubSection(label = "Appearance", first = true) {
            AppSettingsRow(
                title = "Theme",
                icon = AppIcons.Palette,
                iconTint = LocalLoopColors.current.action,
                supporting = themeMode.label,
                selected = selectedPage == SettingsPage.Theme,
                onClick = { onOpenPage(SettingsPage.Theme) },
                trailing = { ThemeDot() },
            )
        }
        HubSection(label = "Sources") {
            sources.forEach { entry ->
                val page = SettingsPage.Source(entry.sourceType)
                val status = remoteSourceHubStatus(
                    entry.connection, entry.connectivity, entry.lastSyncedAtEpochMillis, uploads = syncSettings,
                )
                AppSettingsRow(
                    title = entry.sourceType.displayName(),
                    icon = entry.sourceType.navigationIcon(),
                    iconTint = LocalLoopColors.current.action,
                    supporting = status.label,
                    supportingTone = status.tone,
                    selected = selectedPage == page || selectedPage?.parent == page,
                    onClick = { onOpenPage(page) },
                )
            }
            // What waits to upload belongs with the servers it goes to.
            AppSettingsRow(
                title = SettingsPage.SyncStatus.title,
                icon = LoopIcons.RestartY,
                iconTint = LocalLoopColors.current.action,
                supporting = syncSettings.summaryLabel(),
                supportingColor = if (syncSettings.failedCount > 0) {
                    MaterialTheme.colorScheme.error
                } else {
                    Color.Unspecified
                },
                selected = selectedPage == SettingsPage.SyncStatus,
                onClick = { onOpenPage(SettingsPage.SyncStatus) },
            )
        }
        HubSection(label = "Library") {
            AppSettingsRow(
                title = SettingsPage.FilterChips.title,
                icon = AppIcons.FilterList,
                iconTint = LocalLoopColors.current.action,
                supporting = filterChipsSummary(sourceOrder, filterPanelsBySource),
                selected = selectedPage == SettingsPage.FilterChips,
                onClick = { onOpenPage(SettingsPage.FilterChips) },
            )
            if (tagsSummary != null) {
                AppSettingsRow(
                    title = SettingsPage.Tags.title,
                    icon = AppIcons.Sell,
                    iconTint = LocalLoopColors.current.action,
                    supporting = tagsSummary,
                    selected = selectedPage == SettingsPage.Tags,
                    onClick = { onOpenPage(SettingsPage.Tags) },
                )
            }
            AppSettingsRow(
                title = SettingsPage.DrawerOrder.title,
                icon = AppIcons.SwapVert,
                iconTint = LocalLoopColors.current.action,
                supporting = drawerOrderSummary(sourceOrder),
                selected = selectedPage == SettingsPage.DrawerOrder,
                onClick = { onOpenPage(SettingsPage.DrawerOrder) },
            )
        }
        LocalTranslationService.current?.let { translation ->
            LaunchedEffect(translation) { translation.start() }
            val translationState by translation.state.collectAsStateWithLifecycle()
            HubSection(label = "Reading") {
                AppSettingsRow(
                    title = SettingsPage.Translation.title,
                    icon = AppIcons.Translate,
                    iconTint = LocalLoopColors.current.action,
                    supporting = translationHubSummary(translationState),
                    selected = selectedPage == SettingsPage.Translation,
                    onClick = { onOpenPage(SettingsPage.Translation) },
                )
            }
        }
        HubSection(label = "About") {
            AppSettingsRow(
                title = SettingsPage.Version.title,
                icon = AppIcons.Info,
                iconTint = LocalLoopColors.current.action,
                supporting = versionName,
                selected = selectedPage == SettingsPage.Version,
                onClick = { onOpenPage(SettingsPage.Version) },
            )
            AppSettingsRow(
                title = SettingsPage.Licenses.title,
                icon = AppIcons.Description,
                iconTint = LocalLoopColors.current.action,
                selected = selectedPage == SettingsPage.Licenses || selectedPage?.parent == SettingsPage.Licenses,
                onClick = { onOpenPage(SettingsPage.Licenses) },
            )
        }
    }
}

@Composable
private fun HubSection(label: String, first: Boolean = false, content: @Composable ColumnScope.() -> Unit) {
    Column(verticalArrangement = Arrangement.spacedBy(AppLayout.gridGap)) {
        if (!first) AppDivider(color = LocalLoopColors.current.hair)
        AppSettingsGroup(label = label, content = content)
    }
}

/** The order itself: "Kavita, Grimmory, Local". Launch restores where you were, so no source is "first to open". */
internal fun drawerOrderSummary(sourceOrder: List<SourceType>): String =
    sourceOrder.takeIf { it.isNotEmpty() }?.joinToString { it.displayName() } ?: "The order of your sources"

/** How many filters each library's sheet shows, in the sources' order: "8 in Kavita, 6 in Grimmory, 4 in Local". */
internal fun filterChipsSummary(
    sourceOrder: List<SourceType>,
    filterPanelsBySource: Map<SourceType, List<LibraryFilterPanel>>,
): String = sourceOrder.ifEmpty { SourceType.entries }.joinToString { sourceType ->
    val count = resolveLibraryFilterPanels(sourceType = sourceType, preferredPanels = filterPanelsBySource[sourceType]).size
    "$count in ${sourceType.displayName()}"
}
