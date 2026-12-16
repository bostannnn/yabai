package com.example.unifiedreader.feature.translation

import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.setValue

/** App instrumentation can supply isolated engine and store implementations, never device accounts. */
@Composable
fun ReaderTranslationReviewHost(
    translation: TextSelectionTranslation,
    state: TranslationState,
    engine: TranslationEngine,
    preferences: TranslationPreferencesStore,
) {
    val scope = rememberCoroutineScope()
    val service = remember(engine, preferences) { TranslationService(engine, preferences, scope) }
    val session = remember(service) { TranslationSession(service, scope) }
    var expanded by remember(translation.selection) { mutableStateOf(false) }
    val actions = TranslationPanelActions(
        session, service, onClose = { expanded = false }, onOpenFull = { expanded = true }, onAddDeepL = {},
    )
    TranslationSurface(translation, state, actions, expanded)
}
