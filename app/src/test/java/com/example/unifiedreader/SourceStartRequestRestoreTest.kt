package com.example.unifiedreader

import com.example.unifiedreader.core.model.SourceType
import com.example.unifiedreader.feature.settings.SourceStartMode
import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Test

class SourceStartRequestRestoreTest {
    @Test
    fun `unknown saved server is omitted and every known request restores unchanged`() {
        SourceStartMode.entries.forEach { mode ->
            assertNull(restoreSourceStartRequest("${mode.name}:FUTURE_SERVER"))
            assertEquals(SourceStartRequest(mode), restoreSourceStartRequest("${mode.name}:"))
            SourceType.entries.forEach { source ->
                assertEquals(SourceStartRequest(mode, source), restoreSourceStartRequest("${mode.name}:${source.name}"))
            }
        }
        assertNull(restoreSourceStartRequest(""))
    }
}
