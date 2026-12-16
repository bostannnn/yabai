package com.example.unifiedreader

import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.material3.Surface
import androidx.compose.runtime.mutableStateOf
import androidx.compose.ui.Modifier
import androidx.compose.ui.test.assertIsDisplayed
import androidx.compose.ui.test.hasSetTextAction
import androidx.compose.ui.test.isDialog
import androidx.compose.ui.test.junit4.createComposeRule
import androidx.compose.ui.test.onNodeWithText
import androidx.compose.ui.test.onRoot
import androidx.compose.ui.test.performClick
import androidx.compose.ui.test.performTextInput
import com.example.unifiedreader.feature.settings.ThemeMode
import com.example.unifiedreader.feature.translation.DeepLFailure
import com.example.unifiedreader.feature.translation.DeepLKeyEntry
import com.example.unifiedreader.feature.translation.DeepLState
import com.example.unifiedreader.feature.translation.TranslationPreferences
import com.example.unifiedreader.feature.translation.TranslationSettingsPanel
import com.example.unifiedreader.feature.translation.TranslationState
import com.example.unifiedreader.ui.components.AppPanelHeader
import com.example.unifiedreader.ui.theme.LocalLoopColors
import com.example.unifiedreader.ui.theme.UnifiedReaderTheme
import org.junit.Rule
import org.junit.Test

class LoopTranslationTest {
    @get:Rule val rule = createComposeRule()

    @Test
    fun languages() {
        showSettings()
        rule.onRoot().captureLoop("translation")
        rule.onNodeWithText("Device languages").performClick()
        rule.onNodeWithText("Available to download").assertIsDisplayed()
        rule.onNode(isDialog()).captureLoop("languages")
    }

    @Test
    fun keyRefusal() {
        showSettings()
        rule.onNodeWithText("DeepL key").performClick()
        rule.onNode(hasSetTextAction()).performTextInput("invalid-input")
        rule.onNode(isDialog()).captureLoop("key")
        rule.onNodeWithText("Check and save").performClick()
        rule.onNodeWithText("DeepL didn't accept", substring = true).assertIsDisplayed()
        rule.onNode(isDialog()).captureLoop("badkey")
    }

    private fun showSettings() {
        val editing = mutableStateOf(false)
        val state = TranslationState(
            loaded = true, supported = setOf("en", "fr", "de", "es", "it", "ru", "ja"),
            downloaded = setOf("en", "fr"), preferencesLoaded = true,
            preferences = TranslationPreferences(targetLanguage = "fr", openOnSelect = false),
            deepL = DeepLState(loaded = true),
        )
        rule.setContent {
            UnifiedReaderTheme(ThemeMode.Graphite) {
                val colors = LocalLoopColors.current
                Surface(Modifier.fillMaxSize(), color = colors.background, contentColor = colors.onBackground) {
                    Column {
                        AppPanelHeader("Translation", onBack = {}, prominent = true)
                        TranslationSettingsPanel(
                            state, onPreferences = {}, onDownload = {}, onRemove = {}, onEditKey = { editing.value = true },
                        )
                        if (editing.value) {
                            DeepLKeyEntry(
                                false, onSave = { DeepLFailure.KeyRefused },
                                onRemove = {}, onDismissRequest = { editing.value = false },
                            )
                        }
                    }
                }
            }
        }
    }
}
