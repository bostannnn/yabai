package com.example.unifiedreader.feature.translation

import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.ColumnScope
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Modifier
import androidx.lifecycle.compose.collectAsStateWithLifecycle
import com.example.unifiedreader.ui.components.AppIcons
import com.example.unifiedreader.ui.components.AppLayout
import com.example.unifiedreader.ui.components.AppSegment
import com.example.unifiedreader.ui.components.AppSegmentedRow
import com.example.unifiedreader.ui.components.AppSettingsRow
import com.example.unifiedreader.ui.components.AppSettingsRowDivider
import com.example.unifiedreader.ui.components.AppSwitch
import com.example.unifiedreader.ui.components.LoopProgress
import com.example.unifiedreader.ui.theme.LocalLoopColors

@Composable
fun ColumnScope.TranslationSettingsContent(service: TranslationService) {
    LaunchedEffect(service) { service.start() }
    val state by service.state.collectAsStateWithLifecycle()
    val account = service.deepL
    var editingKey by remember(service) { mutableStateOf(false) }
    LaunchedEffect(account, state.deepL.hasKey) { if (state.deepL.hasKey) account?.refreshUsage() }
    TranslationSettingsPanel(
        state = state,
        onPreferences = { change -> service.updatePreferences(change) },
        onDownload = service::download,
        onRemove = service::remove,
        onEditKey = if (account == null) null else ({ editingKey = true }),
    )
    if (editingKey && account != null) {
        DeepLKeyDialog(account, state.deepL.hasKey, onDismissRequest = { editingKey = false })
    }
}

/** All actions are supplied by the owning service. Builds without DeepL omit its entire section. */
@Composable
fun TranslationSettingsPanel(
    state: TranslationState,
    onPreferences: ((TranslationPreferences) -> TranslationPreferences) -> Unit,
    onDownload: (String) -> Unit,
    onRemove: (String) -> Unit,
    onEditKey: (() -> Unit)?,
    modifier: Modifier = Modifier,
) {
    var showLanguages by remember { mutableStateOf(false) }
    var pickingTarget by remember { mutableStateOf(false) }
    val installed = remember(state.downloaded) { TranslationLanguages.languages(state.downloaded) }
    Column(modifier.fillMaxWidth(), verticalArrangement = Arrangement.spacedBy(AppLayout.headingGap)) {
        Box {
            AppSettingsRow(
                title = TranslationCopy.TranslateInto, icon = AppIcons.Translate,
                supporting = TranslationLanguages.displayName(state.yourLanguage), onClick = { pickingTarget = true },
            )
            TranslationLanguageMenu(
                expanded = pickingTarget, title = TranslationCopy.TranslateInto, selected = state.yourLanguage, state = state,
                onPick = { tag ->
                    pickingTarget = false
                    onPreferences { it.copy(targetLanguage = tag) }
                    onDownload(tag)
                },
                onDismissRequest = { pickingTarget = false },
            )
        }
        AppSettingsRow(
            title = TranslationCopy.OpenOnSelect,
            onClick = { onPreferences { it.copy(openOnSelect = !it.openOnSelect) } },
            showChevron = false,
            trailing = { AppSwitch(checked = state.preferences.openOnSelect, onCheckedChange = null) },
        )
        AppSettingsRowDivider()
        if (onEditKey != null) ProviderSettings(state, onPreferences, onEditKey)
        AppSettingsRow(
            title = "Device languages", icon = AppIcons.Download,
            supporting = installed.joinToString { it.name }.ifBlank { "Manage downloads" },
            onClick = { showLanguages = true },
        )
    }
    if (showLanguages) DeviceLanguagesSheet(state, onDownload, onRemove) { showLanguages = false }
}

@Composable
private fun ProviderSettings(
    state: TranslationState,
    onPreferences: ((TranslationPreferences) -> TranslationPreferences) -> Unit,
    editKey: () -> Unit,
) {
    val account = state.deepL
    Column(verticalArrangement = Arrangement.spacedBy(AppLayout.headingGap)) {
        Text(
            "Translation service", Modifier.padding(horizontal = AppLayout.inset),
            color = LocalLoopColors.current.muted, style = MaterialTheme.typography.titleSmall,
        )
        AppSegmentedRow(Modifier.fillMaxWidth().padding(horizontal = AppLayout.inset)) {
            AppSegment(
                selected = state.provider == TranslationProvider.Device, loop = true, label = { Text("On device") },
                onClick = { onPreferences { it.copy(provider = TranslationProvider.Device) } },
            )
            AppSegment(
                selected = state.provider == TranslationProvider.DeepL, loop = true, label = { Text(TranslationCopy.DeepL) },
                onClick = {
                    if (account.hasKey) onPreferences { it.copy(provider = TranslationProvider.DeepL) } else editKey()
                },
            )
        }
        AppSettingsRow(
            title = "DeepL key", icon = AppIcons.Public, onClick = editKey,
            supporting = if (account.hasKey) {
                listOfNotNull(TranslationCopy.plan(account.isFree), account.keyHint).joinToString(" · ")
            } else "No key saved",
        )
        account.usage?.takeIf { account.hasKey && it.limit > 0 }?.let { usage ->
            AppSettingsRow(
                title = TranslationCopy.ThisMonth, value = TranslationCopy.usage(usage.used, usage.limit),
                supportingContent = {
                    LoopProgress(
                        fraction = (usage.used.toFloat() / usage.limit).coerceIn(0f, 1f),
                        modifier = Modifier.fillMaxWidth().padding(top = AppLayout.headingGap),
                    )
                },
            )
        }
        AppSettingsRowDivider()
    }
}
