package com.example.unifiedreader.feature.journal

import androidx.compose.material3.MaterialTheme
import androidx.compose.ui.test.assertIsSelected
import androidx.compose.ui.test.junit4.StateRestorationTester
import androidx.compose.ui.test.junit4.createComposeRule
import androidx.compose.ui.test.onNodeWithText
import androidx.compose.ui.test.performClick
import androidx.test.ext.junit.runners.AndroidJUnit4
import org.junit.Rule
import org.junit.Test
import org.junit.runner.RunWith

@RunWith(AndroidJUnit4::class)
class JournalSelectionComposeTest {
    @get:Rule
    val rule = createComposeRule()

    @Test
    fun daysAndYearSurviveRestorationTogether() {
        val restoration = StateRestorationTester(rule)
        val now = System.currentTimeMillis()
        restoration.setContent {
            MaterialTheme {
                val selection = rememberJournalSelection(now, now)
                JournalHeader(
                    title = "December 2026", selection = selection,
                    canNavigatePrevious = false, canNavigateNext = false,
                    onPrevious = {}, onNext = {}, compact = true,
                )
            }
        }
        rule.onNodeWithText("Overview").assertIsSelected()
        rule.onNodeWithText("Days").performClick()
        rule.onNodeWithText("Year").performClick()
        restoration.emulateSavedInstanceStateRestore()
        rule.onNodeWithText("Days").assertIsSelected()
        rule.onNodeWithText("Year").assertIsSelected()
        rule.onNodeWithText("Month").performClick()
        rule.onNodeWithText("Days").assertIsSelected()
    }
}
