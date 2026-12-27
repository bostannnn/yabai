package com.example.unifiedreader.feature.reader.comics

import java.io.File
import kotlinx.coroutines.test.StandardTestDispatcher
import kotlinx.coroutines.test.runTest
import org.junit.Assert.assertArrayEquals
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Rule
import org.junit.Test
import org.junit.rules.TemporaryFolder

class PersistentComicPagePreviewStoreTest {
    @get:Rule val folder = TemporaryFolder()

    @Test
    fun `a failed preview write is a cache miss and a later write can succeed`() = runTest {
        val root = File(folder.root, "previews")
        assertTrue(root.createNewFile())
        val store = PersistentComicPagePreviewStore(root, StandardTestDispatcher(testScheduler))
        val bytes = "preview".toByteArray()

        store.writeBytes("page", bytes)
        assertNull(store.readBytes("page"))

        assertTrue(root.delete())
        store.writeBytes("page", bytes)
        assertArrayEquals(bytes, store.readBytes("page"))
    }
}
