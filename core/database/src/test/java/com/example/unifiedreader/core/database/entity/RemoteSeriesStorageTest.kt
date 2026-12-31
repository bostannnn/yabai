package com.example.unifiedreader.core.database.entity

import com.example.unifiedreader.core.model.FormatType
import com.example.unifiedreader.core.model.LibraryReadingStatus
import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.core.model.RemoteSeries
import com.example.unifiedreader.core.model.SourceType
import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Test

class RemoteSeriesStorageTest {
    @Test
    fun statusSurvivesSeriesRegroupingWithoutChangingReaderFileType() {
        val series = RemoteSeries(7, 1.5, grouped = true)
        val item = ReadableItem("id", SourceType.BOOKORBIT, "a", title = "Sample", format = FormatType.CBZ,
            remoteFileType = "CB7", remoteSeries = series, setAside = LibraryReadingStatus.ON_HOLD)
        val row = checkNotNull(item.toEntity(1).withSeriesGrouping(false))
        val decoded = checkNotNull(row.toDomainOrNull())
        assertEquals(series.copy(grouped = false), decoded.remoteSeries)
        assertEquals("CB7", decoded.remoteFileType)
        assertEquals(item.setAside, decoded.setAside)
        assertEquals(item.setAside, decoded.toGridRootEntity().toDomainOrNull()?.setAside)
    }

    @Test
    fun onlyACompleteBookOrbitDescriptorIsDecoded() {
        val valid = "EPUB|series1|7|1.5|0|true"
        for (source in SourceType.entries) {
            val item = ReadableItem("id", source, "a", title = "Sample", format = FormatType.EPUB)
            for (raw in listOf(valid, "custom|series1|7|1|0|true", valid + "|", valid.replace("1.5", "bad"),
                valid.replace("1.5", "NaN"), valid.replace("true", "yes"), valid.replace("|0|", "|-1|"),
                valid.replace("|7|", "|x|"), "EPUB|series1|")) {
                val row = item.copy(remoteFileType = raw).toEntity(1)
                val decoded = checkNotNull(row.toDomainOrNull())
                if (source == SourceType.BOOKORBIT && raw == valid) {
                    assertEquals("EPUB", decoded.remoteFileType)
                    assertEquals(RemoteSeries(7, 1.5, grouped = true), decoded.remoteSeries)
                } else {
                    assertEquals(raw, decoded.remoteFileType)
                    assertNull(decoded.remoteSeries)
                    assertNull(row.withSeriesGrouping(false))
                }
            }
        }
    }
}
