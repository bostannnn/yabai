package com.example.unifiedreader

import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.material3.Surface
import androidx.compose.runtime.mutableStateOf
import androidx.compose.ui.Modifier
import androidx.compose.ui.test.assertIsDisplayed
import androidx.compose.ui.test.hasText
import androidx.compose.ui.test.junit4.createComposeRule
import androidx.compose.ui.test.onNodeWithContentDescription
import androidx.compose.ui.test.onNodeWithText
import androidx.compose.ui.test.onRoot
import androidx.compose.ui.test.performClick
import androidx.compose.ui.test.performScrollTo
import androidx.compose.ui.unit.dp
import com.example.unifiedreader.feature.settings.LicenseNoticePage
import com.example.unifiedreader.feature.settings.LicensesSettingsPage
import com.example.unifiedreader.feature.settings.ThemeMode
import com.example.unifiedreader.ui.components.AppLayout
import com.example.unifiedreader.ui.components.AppPanelHeader
import com.example.unifiedreader.ui.theme.LocalLoopColors
import com.example.unifiedreader.ui.theme.UnifiedReaderTheme
import org.junit.Rule
import org.junit.Test

class LoopNoticesTest {
    @get:Rule val rule = createComposeRule()

    @Test
    fun bundledNotices() {
        val selected = mutableStateOf<String?>(null)
        rule.setContent {
            UnifiedReaderTheme(ThemeMode.Graphite) {
                val colors = LocalLoopColors.current
                Surface(Modifier.fillMaxSize(), color = colors.background, contentColor = colors.onBackground) {
                    Column {
                        val name = selected.value
                        AppPanelHeader(name ?: "Open-source licenses", onBack = { selected.value = null }, prominent = true)
                        if (name == null) LicensesSettingsPage({ selected.value = it }, 0.dp, AppLayout.inset)
                        else LicenseNoticePage(name, 0.dp, AppLayout.inset)
                    }
                }
            }
        }
        val title = "Manrope (UI typeface)"
        awaitText(title)
        rule.onRoot().captureLoop("licenses")
        rule.onNodeWithText(title).performClick()
        awaitText("Bundled as")
        rule.onRoot().captureLoop("notice")
        rule.onNodeWithText("PREAMBLE", substring = true).performScrollTo().assertIsDisplayed()
        rule.onNodeWithContentDescription("Back").performClick()
        awaitText(title)
    }

    private fun awaitText(value: String) {
        rule.waitUntil(15_000) { rule.onAllNodes(hasText(value, substring = true)).fetchSemanticsNodes().isNotEmpty() }
    }
}
