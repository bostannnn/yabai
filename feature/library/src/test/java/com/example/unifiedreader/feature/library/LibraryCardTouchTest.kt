package com.example.unifiedreader.feature.library

import androidx.activity.ComponentActivity
import androidx.compose.foundation.combinedClickable
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.lazy.grid.GridCells
import androidx.compose.foundation.lazy.grid.LazyGridState
import androidx.compose.foundation.lazy.grid.LazyVerticalGrid
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.testTag
import androidx.compose.ui.test.click
import androidx.compose.ui.test.junit4.createAndroidComposeRule
import androidx.compose.ui.test.longClick
import androidx.compose.ui.test.onNodeWithTag
import androidx.compose.ui.test.performTouchInput
import androidx.compose.ui.test.swipeUp
import androidx.compose.ui.unit.dp
import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Rule
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner

/** A cover on its way in is there for the list, not yet for the finger. */
@RunWith(RobolectricTestRunner::class)
class LibraryCardTouchTest {
    @get:Rule
    val rule = createAndroidComposeRule<ComponentActivity>()
    private val grid = LazyGridState()
    private val touched = mutableListOf<String>()
    private var alpha = 0f

    private fun show() = rule.setContent {
        LazyVerticalGrid(GridCells.Fixed(1), Modifier.size(300.dp).testTag("grid"), grid) {
            items(20) { index ->
                Box(Modifier.touchedOnceShown { alpha }.fillMaxWidth().height(100.dp)) {
                    Box(
                        Modifier.fillMaxWidth().height(100.dp)
                            .combinedClickable(onLongClick = { touched += "long $index" }) { touched += "tap $index" },
                    )
                }
            }
        }
    }

    @Test
    fun `a cover that doesn't show takes no tap and no long press, but the list scrolls under the finger`() {
        show()
        rule.onNodeWithTag("grid").performTouchInput { click(center) }
        rule.onNodeWithTag("grid").performTouchInput { longClick(center) }
        rule.runOnIdle { assertEquals(emptyList<String>(), touched) }

        rule.onNodeWithTag("grid").performTouchInput { swipeUp() }
        rule.runOnIdle { assertTrue(grid.firstVisibleItemIndex > 0) }
        assertEquals(emptyList<String>(), touched)
    }

    @Test
    fun `once it shows it takes both`() {
        show()
        alpha = 1f
        rule.onNodeWithTag("grid").performTouchInput { click(center) }
        rule.onNodeWithTag("grid").performTouchInput { longClick(center) }
        rule.runOnIdle { assertEquals(listOf("tap 1", "long 1"), touched) }
    }
}
