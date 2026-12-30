package com.example.unifiedreader

import com.example.unifiedreader.core.model.runSuspendCatching
import com.example.unifiedreader.feature.annotations.AnnotationColor
import com.example.unifiedreader.feature.annotations.AnnotationItem
import com.example.unifiedreader.feature.annotations.HighlightPassage
import io.ktor.http.HttpStatusCode
import java.util.UUID
import kotlinx.coroutines.flow.first
import kotlinx.coroutines.test.runTest
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner

@RunWith(RobolectricTestRunner::class)
class BookOrbitHighlightReceiptTest {
    private val item = orbitItem(9, 12)
    private val key = AnnotationItem(item)
    private val passage = HighlightPassage("{}", "Sample", 0.1, "Sample chapter", "epubcfi(/6/2!/4/2,/1:0,/1:6)")
    private val created = fixture("highlight-create").replace("#C084FC", "#F472B6")
    private val edited = fixture("highlight-patch").replace("#C084FC", "#F472B6")
    private var active = created
    private var lose = true
    private val writes = mutableListOf<String>()

    private fun answer(call: OrbitCall): String? {
        if (call.route.startsWith("GET")) return "[$active]"
        writes += call.route.substringBefore(' ')
        active = when {
            call.route.startsWith("POST") -> created
            call.route.startsWith("DELETE") -> ""
            else -> edited.replace("\"note\": null", "\"note\": ${call.json.getValue("note")}")
        }
        if (lose) throw OrbitHttpFailure(HttpStatusCode.InternalServerError)
        return active.ifEmpty { null }
    }

    @Test
    fun duplicateCreateReceiptCannotLinkTwoIdenticalHighlights() = runTest {
        active = ""
        lose = false
        OrbitReadingDevice(::answer).use { device ->
            val store = device.store()
            repeat(2) {
                val id = store.add(store.bind(key), passage, AnnotationColor.Pink).id
                store.changeNote(id, "Sample note")
            }
            assertTrue(runSuspendCatching { device.service().flush(listOf(item)) }.isFailure)
            assertEquals(listOf("POST", "POST"), writes)
            val rows = device.marks()
            assertEquals(listOf("5"), rows.mapNotNull { it.remoteId })
            assertTrue(rows.single { it.remoteId == null }.waitingHighlight)
        }
    }

    @Test
    fun nonPositiveCreateReceiptCannotAcknowledgeAHighlight() = runTest {
        for (invalid in listOf(0, -1)) {
            OrbitReadingDevice { call ->
                if (call.route.startsWith("GET")) "[]" else created.replace("\"id\": 5", "\"id\": $invalid")
            }.use { device ->
                val store = device.store()
                val id = store.add(store.bind(key), passage, AnnotationColor.Pink).id
                store.changeNote(id, "Sample note")
                assertTrue(runSuspendCatching { device.service().flush(listOf(item)) }.isFailure)
                val row = device.marks().single()
                assertTrue(row.remoteId == null && row.waitingHighlight)
            }
        }
    }

    @Test
    fun staleDraftPreservesTheNewServerNote() = runTest {
        OrbitReadingDevice(::answer).use { device ->
            val service = device.service()
            service.open(item)
            val store = device.store()
            val original = store.observe(key).first().single()
            active = created.replace("Sample note", "Sample server")
            service.open(item)
            store.saveDraft(original, "Sample local")
            assertEquals("Sample server\n\nSample local", device.marks().single().note)
            assertTrue(device.marks().single().waitingHighlight)
        }
    }

    @Test
    fun lostPatchAcrossReopenPreservesLaterEditOrDelete() = runTest {
        for (delete in listOf(false, true)) {
            writes.clear()
            active = created
            lose = true
            val name = UUID.randomUUID().toString()
            val account = OrbitReadingDevice(name, ::answer).use { device ->
                device.service().open(item)
                val id = device.marks().single().id
                device.store().changeNote(id, "Sample B")
                assertTrue(runSuspendCatching { device.service().flush(listOf(item)) }.isFailure)
                if (delete) device.store().delete(id) else device.store().changeNote(id, "Sample C")
                device.session
            }
            lose = false
            OrbitReadingDevice(name, ::answer).use { device ->
                device.credentials.save(account)
                device.service().flush(listOf(item))
                assertEquals(listOf("PATCH", if (delete) "DELETE" else "PATCH"), writes)
                assertEquals("CLEAN", device.marks().single().syncState)
                if (delete) assertTrue(active.isEmpty()) else assertTrue("Sample C" in active)
            }
        }
    }

    @Test
    fun identicalLostCreateAcrossReopenAdoptsAndPatchesLaterNote() = runTest {
        active = ""
        val name = UUID.randomUUID().toString()
        val account = OrbitReadingDevice(name, ::answer).use { device ->
            val store = device.store()
            val id = store.add(store.bind(key), passage, AnnotationColor.Pink).id
            store.changeNote(id, "Sample note")
            assertTrue(runSuspendCatching { device.service().flush(listOf(item)) }.isFailure)
            store.changeNote(id, "Sample later")
            device.session
        }
        lose = false
        OrbitReadingDevice(name, ::answer).use { device ->
            device.credentials.save(account)
            device.service().flush(listOf(item))
            assertEquals(listOf("POST", "PATCH"), writes)
            assertEquals("Sample later", device.marks().single().note)
            assertEquals("5", device.marks().single().remoteId)
        }
    }

    @Test
    fun trashedLostCreateNeverPostsAgainEvenOnBackgroundRetry() = runTest {
        active = ""
        OrbitReadingDevice(::answer).use { device ->
            val store = device.store()
            store.add(store.bind(key), passage, AnnotationColor.Pink)
            assertTrue(runSuspendCatching { device.service().flush(listOf(item)) }.isFailure)
            active = ""
            device.hub = { fixture("highlight-trashed") }
            device.service().flush(listOf(item))
            assertEquals(listOf("POST"), writes)
            assertTrue(store.observe(key).first().isEmpty())
            assertFalse(device.marks().single().waitingHighlight)
        }
    }

    @Test
    fun fullPullRemembersLostCreateEvenWhenWritesAreBlockedOrBookDisagrees() = runTest {
        for (trash in listOf(false, true)) {
            active = ""
            writes.clear()
            OrbitReadingDevice(::answer).use { device ->
                val store = device.store()
                store.add(store.bind(key), passage, AnnotationColor.Pink)
                assertTrue(runSuspendCatching { device.service().flush(listOf(item)) }.isFailure)
                active = ""
                device.credentials.save(device.session.copy(readOnlyKey = trash))
                val empty = device.hub
                device.hub = { call ->
                    when {
                        ("trashed" in call.query) != trash -> empty(call)
                        trash -> fixture("highlight-trashed")
                        else -> fixture("highlight-active").replace("#C084FC", "#F472B6")
                    }
                }
                device.service().full(listOf(item))
                assertEquals(listOf("POST"), writes)
                assertEquals("5", device.marks().single().remoteId)
                assertEquals(trash, store.observe(key).first().isEmpty())
            }
        }
    }

    @Test
    fun competingAdoptionAfterLostCreateKeepsTheDraftWithoutPatching() = runTest {
        active = ""
        OrbitReadingDevice(::answer).use { device ->
            val store = device.store()
            val id = store.add(store.bind(key), passage, AnnotationColor.Pink).id
            assertTrue(runSuspendCatching { device.service().flush(listOf(item)) }.isFailure)
            store.changeNote(id, "Sample later")
            active = created.replace("Sample note", "Sample other")
            device.service().flush(listOf(item))
            assertEquals("Sample other\n\nSample later", device.marks().single().note)
            assertTrue(device.marks().single().waitingHighlight)
            assertEquals(listOf("POST"), writes)
        }
    }

    @Test
    fun ambiguousLostCreateNeedsAChoiceInsteadOfAnotherWrite() = runTest {
        active = ""
        OrbitReadingDevice(::answer).use { device ->
            val store = device.store()
            store.add(store.bind(key), passage, AnnotationColor.Pink)
            assertTrue(runSuspendCatching { device.service().flush(listOf(item)) }.isFailure)
            device.hub = { fixture("highlight-trashed").replace("\"id\": 5", "\"id\": 6") }
            device.service().flush(listOf(item))
            val lists = OrbitLists(device, item)
            assertTrue(lists.edits.withHighlightUploads().first().third.single().unavailable)
            assertEquals(listOf("POST"), writes)
        }
    }

    @Test
    fun adoptionKeepsServerColorAndBothNotesPendingWithoutImmediatePatch() = runTest {
        for (local in listOf(null, "Sample local")) for (server in listOf(created, edited)) {
            active = server
            OrbitReadingDevice(::answer).use { device ->
                val store = device.store()
                val id = store.add(store.bind(key), passage, AnnotationColor.Blue).id
                store.changeNote(id, local)
                device.service().flush(listOf(item))
                val adopted = device.marks().single()
                val remote = "Sample note".takeIf { server == created }
                assertEquals(listOfNotNull(remote, local).joinToString("\n\n").ifEmpty { null }, adopted.note)
                assertEquals("pink", adopted.color)
                assertEquals(local != null, adopted.waitingHighlight)
                assertTrue(writes.isEmpty())
            }
        }
    }

    @Test
    fun identicalWordsInOtherFileAreNotAdopted() = runTest {
        active = created.replace("\"jumpFileId\": 12", "\"jumpFileId\": 15")
        lose = false
        OrbitReadingDevice(::answer).use { device ->
            val store = device.store()
            val id = store.add(store.bind(key), passage, AnnotationColor.Pink).id
            store.changeNote(id, "Sample note")
            device.service().flush(listOf(item))
            assertEquals(listOf("POST"), writes)
            assertEquals("12", device.calls.last().json["bookFileId"].toString())
        }
    }

    @Test
    fun confirmedMoveRebasesOnlyAnUnchangedReceipt() = runTest {
        lose = false
        for (changed in listOf(false, true)) for (delete in listOf(false, true)) {
            writes.clear()
            active = created.replace("\"updatedAt\": null", "\"updatedAt\": \"2026-01-02T03:04:30.000Z\"")
            OrbitReadingDevice(::answer).use { device ->
                device.service().open(item)
                val row = device.marks().single()
                assertTrue(row.remoteUpdatedAtEpochMillis != null)
                val dao = device.db.annotationDao()
                dao.upsert(row.copy(itemId = 1L.localKey()))
                if (delete) device.store().delete(row.id) else device.store().changeNote(row.id, "Sample later")
                dao.moveItem(1L.localKey(), item.id, item.libraryId, device.session.listOwner)
                active = edited.replace("\"note\": null", if (changed) "\"note\": \"Sample other\"" else "\"note\": \"Sample note\"")
                device.service().flush(listOf(item))
                assertEquals(if (changed) emptyList() else listOf(if (delete) "DELETE" else "PATCH"), writes)
                assertFalse(device.marks().single().waitingHighlight)
            }
        }
    }
}
