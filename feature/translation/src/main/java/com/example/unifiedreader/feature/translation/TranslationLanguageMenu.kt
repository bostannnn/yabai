package com.example.unifiedreader.feature.translation

import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.selection.selectable
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Modifier
import androidx.compose.ui.semantics.Role
import com.example.unifiedreader.ui.components.AppButtonSpinner
import com.example.unifiedreader.ui.components.AppLayout
import com.example.unifiedreader.ui.components.AppPanelHeader
import com.example.unifiedreader.ui.components.AppSearchField
import com.example.unifiedreader.ui.components.LoopCheckMark
import com.example.unifiedreader.ui.components.LoopDetailSheet

/** Search the app and native names together. A pick is applied after the sheet has left. */
@Composable
internal fun TranslationLanguageMenu(
    expanded: Boolean,
    title: String,
    selected: String?,
    state: TranslationState,
    onPick: (String) -> Unit,
    onDismissRequest: () -> Unit,
    extraFirst: (@Composable () -> Unit)? = null,
) {
    if (!expanded) return
    var query by remember { mutableStateOf("") }
    var pending by remember { mutableStateOf<String?>(null) }
    val (installed, available) = remember(state.supported, state.downloaded, query) {
        TranslationLanguages.languages(state.supported).matching(query).partition { it.tag in state.downloaded }
    }
    LoopDetailSheet(onDismissRequest = { pending?.let(onPick) ?: onDismissRequest() }) {
        AppPanelHeader(
            title = "Choose language", subtitle = title, prominent = true,
            onBack = { dismiss() }, onClose = { dismiss() },
        )
        AppSearchField(
            query = query, onQueryChange = { query = it }, placeholder = TranslationCopy.FindLanguage,
            modifier = Modifier.fillMaxWidth().padding(horizontal = AppLayout.inset),
        )
        val pick: (String) -> Unit = { tag ->
            pending = tag
            dismiss()
        }
        LazyColumn(
            Modifier.fillMaxWidth().weight(1f, fill = false),
            contentPadding = PaddingValues(horizontal = AppLayout.inset, vertical = AppLayout.headingGap),
        ) {
            if (extraFirst != null && query.isBlank()) item { extraFirst() }
            if (installed.isNotEmpty()) item { LanguageHeading(TranslationCopy.OnThisTablet, installed.size) }
            items(installed, key = TranslationLanguage::tag) { language ->
                LanguageOption(language, selected, state, pick)
            }
            if (available.isNotEmpty()) item { LanguageHeading("Available to download", available.size) }
            items(available, key = TranslationLanguage::tag) { language ->
                LanguageOption(language, selected, state, pick)
            }
            if (installed.isEmpty() && available.isEmpty()) {
                item { Text("No matching languages", Modifier.padding(vertical = AppLayout.gridGap)) }
            }
        }
    }
}

@Composable
private fun LanguageOption(
    language: TranslationLanguage,
    selected: String?,
    state: TranslationState,
    pick: (String) -> Unit,
) {
    val chosen = language.tag == selected
    LanguageRow(
        language = language,
        selected = chosen,
        modifier = Modifier.selectable(chosen, role = Role.RadioButton, onClick = { pick(language.tag) }),
    ) {
        if (language.tag in state.downloading) AppButtonSpinner() else LoopCheckMark(chosen)
    }
}
