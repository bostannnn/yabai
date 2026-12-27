package com.example.unifiedreader.feature.library

import androidx.activity.ComponentActivity
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.lazy.grid.GridCells
import androidx.compose.foundation.lazy.grid.LazyGridState
import androidx.compose.foundation.lazy.grid.LazyVerticalGrid
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.setValue
import androidx.compose.runtime.snapshots.Snapshot
import androidx.compose.ui.Modifier
import androidx.compose.ui.layout.layout
import androidx.compose.ui.test.junit4.createAndroidComposeRule
import androidx.compose.ui.unit.dp
import org.junit.Assert.assertEquals
import org.junit.Rule
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner

@RunWith(RobolectricTestRunner::class)
class LibraryScrollRestoreGridTest {
    @get:Rule
    val rule = createAndroidComposeRule<ComponentActivity>()
    private val grid = LazyGridState(firstVisibleItemIndex = 12, firstVisibleItemScrollOffset = 5)
    private val laidOut = mutableListOf<Pair<Any, Int>>()
    private var context by mutableStateOf("In progress")
    private var start = LibraryScrollPosition(0, 0)

    private fun show() = rule.setContent {
        val shown = context
        rememberLibraryScrollRestore(grid, shown, start, Rows, loading = false, paged = null)
        val recorded = Modifier.layout { measurable, constraints ->
            val placeable = measurable.measure(constraints)
            // An observed read would lay the grid out again and again.
            val first = Snapshot.withoutReadObservation { grid.layoutInfo.visibleItemsInfo.firstOrNull() }
            if (first != null) laidOut += first.key to first.index
            layout(placeable.width, placeable.height) { placeable.place(0, 0) }
        }
        LazyVerticalGrid(GridCells.Fixed(1), recorded.size(300.dp), grid) {
            items(Rows, key = { "$shown $it" }) { Box(Modifier.fillMaxWidth().height(100.dp)) }
        }
    }

    private fun firstLayoutOfResults(): Pair<Any, Int> {
        rule.waitForIdle()
        rule.runOnIdle { context = "Results" }
        rule.waitForIdle()
        return laidOut.first { it.first.toString().startsWith("Results") }
    }

    @Test
    fun `another list is laid out at its own place from the start, so no cover of the last one is left behind`() {
        show()
        assertEquals("Results 0" to 0, firstLayoutOfResults())
    }

    @Test
    fun `a list that was left further down comes back there at once`() {
        show()
        start = LibraryScrollPosition(7, 20)
        assertEquals("Results 7" to 7, firstLayoutOfResults())
        rule.runOnIdle { assertEquals(20, grid.firstVisibleItemScrollOffset) }
    }

    private companion object {
        const val Rows = 40
    }
}
