package com.example.unifiedreader.feature.translation

import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.items
import androidx.compose.material3.Icon
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.semantics.heading
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.unit.sp
import com.example.unifiedreader.ui.components.AppButtonSpinner
import com.example.unifiedreader.ui.components.AppDivider
import com.example.unifiedreader.ui.components.AppIcons
import com.example.unifiedreader.ui.components.AppLayout
import com.example.unifiedreader.ui.components.AppPanelHeader
import com.example.unifiedreader.ui.components.AppSearchField
import com.example.unifiedreader.ui.components.AppTextButton
import com.example.unifiedreader.ui.components.LoopDetailSheet
import com.example.unifiedreader.ui.theme.LocalLoopColors
import com.example.unifiedreader.ui.theme.LoopType
import java.util.Locale

@Composable
internal fun DeviceLanguagesSheet(
    state: TranslationState,
    onDownload: (String) -> Unit,
    onRemove: (String) -> Unit,
    close: () -> Unit,
) {
    var query by remember { mutableStateOf("") }
    val local = remember(state.downloaded, state.downloading, query) {
        TranslationLanguages.languages(state.downloaded + state.downloading).matching(query)
    }
    val available = remember(state.supported, state.downloaded, state.downloading, query) {
        TranslationLanguages.languages(state.supported - state.downloaded - state.downloading).matching(query)
    }
    LoopDetailSheet(onDismissRequest = close) {
        AppPanelHeader("Device languages", prominent = true, onClose = { dismiss() })
        AppSearchField(
            query = query, onQueryChange = { query = it }, placeholder = TranslationCopy.FindLanguage,
            modifier = Modifier.fillMaxWidth().padding(horizontal = AppLayout.inset),
        )
        LazyColumn(
            Modifier.fillMaxWidth().weight(1f, fill = false),
            contentPadding = PaddingValues(horizontal = AppLayout.inset, vertical = AppLayout.headingGap),
        ) {
            item { LanguageHeading("On this device", local.size) }
            items(local, key = TranslationLanguage::tag) { language ->
                LanguageRow(language) {
                    when (language.tag) {
                        in state.downloading -> AppButtonSpinner()
                        TranslationLanguages.BUILT_IN -> Text(TranslationCopy.BuiltIn, color = LocalLoopColors.current.positive)
                        else -> AppTextButton(onClick = { onRemove(language.tag) }) { Text(TranslationCopy.Remove) }
                    }
                }
            }
            if (available.isNotEmpty()) {
                item {
                    LanguageHeading("Available to download", available.size)
                }
                item { Text(TranslationCopy.DownloadHeading, style = MaterialTheme.typography.bodySmall) }
                items(available, key = TranslationLanguage::tag) { language ->
                    LanguageRow(language) {
                        AppTextButton(onClick = { onDownload(language.tag) }) {
                            Icon(AppIcons.Download, null)
                            Text(if (language.tag in state.failed) "Retry" else "Download")
                        }
                    }
                }
            }
        }
    }
}

@Composable
internal fun LanguageHeading(title: String, count: Int) {
    Row(
        Modifier.fillMaxWidth().padding(vertical = AppLayout.gridGap).semantics(mergeDescendants = true) { heading() },
        verticalAlignment = Alignment.CenterVertically,
    ) {
        Text(title, Modifier.weight(1f), style = MaterialTheme.typography.titleLarge)
        Text(count.toString(), style = MaterialTheme.typography.titleMedium)
    }
}

@Composable
internal fun LanguageRow(
    language: TranslationLanguage,
    modifier: Modifier = Modifier,
    selected: Boolean = false,
    action: @Composable () -> Unit,
) {
    val native = remember(language.tag) { TranslationLanguages.displayName(language.tag, Locale.forLanguageTag(language.tag)) }
    LanguageRow(language.name, native, modifier, selected, action)
}

@Composable
internal fun LanguageRow(
    name: String,
    native: String?,
    modifier: Modifier = Modifier,
    selected: Boolean = false,
    action: @Composable () -> Unit,
) {
    val colors = LocalLoopColors.current
    Column(modifier) {
        Row(
            Modifier.fillMaxWidth().padding(vertical = AppLayout.gridGap),
            verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(AppLayout.headingGap),
        ) {
            Column(Modifier.weight(1f)) {
                Text(
                    name, style = LoopType.title.copy(fontSize = 22.sp, lineHeight = 26.sp),
                    color = if (selected) colors.action else colors.onBackground,
                )
                if (native != null && name != native) Text(native, color = colors.muted, style = MaterialTheme.typography.bodyMedium)
            }
            action()
        }
        AppDivider(color = colors.hair)
    }
}

internal fun List<TranslationLanguage>.matching(query: String) = filter { language ->
    query.isBlank() || language.name.contains(query.trim(), ignoreCase = true) ||
        TranslationLanguages.displayName(language.tag, Locale.forLanguageTag(language.tag)).contains(query.trim(), ignoreCase = true)
}
