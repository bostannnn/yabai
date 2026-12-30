package com.example.unifiedreader

import android.content.Context
import androidx.test.core.app.ApplicationProvider
import com.example.unifiedreader.core.model.LibrarySyncState
import java.util.Base64
import kotlinx.coroutines.test.runTest
import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner

@RunWith(RobolectricTestRunner::class)
class BookOrbitLightStorageTest {
    private val context = ApplicationProvider.getApplicationContext<Context>()
    private val prefs = context.credentialPreferences("Sample-session-" + System.nanoTime())
    private val bulk = context.credentialPreferences("Sample-index-" + System.nanoTime())
    private val cipher = MeasuringCipher()
    private fun open() = SharedPreferencesBookOrbitCredentialStore(prefs, cipher, OrbitIndexStore(bulk, cipher))

    @Test
    fun sixteenThousandBooksWriteOnlyTheSmallSessionOnAnUnchangedVisit() = runTest {
        val sample = OrbitLightSample()
        OrbitReadingDevice(sample::answer).use { device ->
            device.refresh()
            device.light()
            val old = device.session
            val index = checkNotNull(device.credentials.index.read(old))
            val initial = open()
            initial.index.save(index)
            initial.save(old.copy(librarySync = old.librarySync.copy(lastSyncedAt = 1L)))
            val encoded = bulk.all.values.single().toString()
            assertEquals(554_246, cipher.decrypt(encoded).toByteArray().size)
            assertEquals(739_033, encoded.toByteArray().size)
            val restored = open()
            assertEquals(index, restored.index.read(old))
            assertEquals(old.cardRevisions, restored.sessionFlow.value?.cardRevisions)
            val server = BookOrbitServer(device.client, restored)
            val catalog = BookOrbitCatalogSyncService(server, restored, device.writer, device.reader, device.sync)
            cipher.sizes.clear()
            device.calls.clear()
            catalog.refresh(checkNotNull(restored.sessionFlow.value)) {}
            assertEquals(5, device.calls.size)
            assertEquals(2_278, cipher.sizes.sum())
            assertEquals(2_278, prefs.all.values.sumOf { it.toString().toByteArray().size })
            assertEquals(encoded, bulk.all.values.single())
            assertTrue(prefs.all.values.none { it.toString().length > 2_000 })
            restored.clear()
            assertTrue(bulk.all.isEmpty())
        }
    }

    @Test
    fun accountInstanceAndSelectionCannotInheritAnIndex() = runTest {
        val sample = OrbitLightSample(2)
        OrbitReadingDevice(sample::answer).use { device ->
            device.refresh()
            val old = device.session
            val index = checkNotNull(device.credentials.index.read(old))
            val store = open()
            for (other in listOf(old.copy(userId = 2L), old.copy(instanceId = "Sample other"),
                old.copy(librarySync = LibrarySyncState(setOf("Sample"), true)))) {
                store.index.save(index)
                store.save(old)
                assertNull(store.index.read(other))
                store.save(other)
                assertTrue(bulk.all.isEmpty())
                assertTrue(checkNotNull(open().sessionFlow.value).cardRevisions.isEmpty())
            }
        }
    }

    private class MeasuringCipher : GrimmoryCredentialCipher {
        val sizes = mutableListOf<Int>()

        // Fixture only. Match the production envelope's byte counts with dummy IV and tag bytes.
        private val iv = Base64.getEncoder().encodeToString(ByteArray(12))
        private val tag = ByteArray(16)

        override fun encrypt(value: String): String {
            val encoded = iv + ":" + Base64.getEncoder().encodeToString(value.toByteArray() + tag)
            sizes += encoded.toByteArray().size
            return encoded
        }

        override fun decrypt(value: String): String {
            val bytes = Base64.getDecoder().decode(value.substringAfter(':'))
            return bytes.copyOf(bytes.size - tag.size).decodeToString()
        }
    }
}
