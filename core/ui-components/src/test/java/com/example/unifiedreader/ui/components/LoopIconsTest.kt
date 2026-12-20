package com.example.unifiedreader.ui.components

import androidx.compose.ui.graphics.StrokeCap
import androidx.compose.ui.graphics.StrokeJoin
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.graphics.vector.VectorPath
import org.junit.Assert.assertEquals
import org.junit.Assert.assertNotEquals
import org.junit.Assert.assertTrue
import org.junit.Test

class LoopIconsTest {
    @Test fun allLoopPathsUseRoundedStrokesAndOneViewport() {
        val getters = LoopIcons::class.java.methods.filter { it.returnType == ImageVector::class.java }
        assertTrue(getters.isNotEmpty())
        getters.forEach { getter ->
            val vector = getter.invoke(LoopIcons) as ImageVector
            assertEquals(24f, vector.viewportWidth)
            assertEquals(24f, vector.viewportHeight)
            val path = vector.root[0] as VectorPath
            assertTrue(getter.name, path.pathData.isNotEmpty())
            assertEquals(StrokeCap.Round, path.strokeLineCap)
            assertEquals(StrokeJoin.Round, path.strokeLineJoin)
        }
    }

    @Test fun downloadStrokeTracksPlacementAndPaneDirectionsDiffer() {
        val toolbar = LoopIcons.ToolbarDownload.root[0] as VectorPath
        val row = LoopIcons.Download.root[0] as VectorPath
        assertEquals(toolbar.pathData, row.pathData)
        assertEquals(1.85f, toolbar.strokeLineWidth)
        assertEquals(1.75f, row.strokeLineWidth)
        assertNotEquals(LoopIcons.ShowPane, LoopIcons.HidePane)
        assertNotEquals(LoopIcons.ShowShelves, LoopIcons.HideShelves)
    }
}
