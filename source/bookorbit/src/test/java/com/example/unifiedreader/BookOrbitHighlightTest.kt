package com.example.unifiedreader

import com.example.unifiedreader.core.model.FormatType
import com.example.unifiedreader.core.model.SyncState
import com.example.unifiedreader.core.model.runSuspendCatching
import com.example.unifiedreader.feature.annotations.AnnotationColor
import com.example.unifiedreader.feature.annotations.AnnotationItem
import com.example.unifiedreader.feature.annotations.HighlightPassage
import com.example.unifiedreader.feature.annotations.HighlightProjection
import com.example.unifiedreader.feature.annotations.RoomAnnotationStore
import io.ktor.http.HttpStatusCode
import kotlinx.coroutines.flow.first
import kotlinx.coroutines.test.runTest
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner

@RunWith(RobolectricTestRunner::class)
class BookOrbitHighlightTest {
    private val item = orbitItem(9, 12)
    private val key = AnnotationItem(item)
    private val passage = HighlightPassage("{}", "Sample", 0.1, "Sample chapter", "epubcfi(/6/2!/4/2,/1:0,/1:6)")
    private var active = fixture("highlight-create")
    private var lost = false

    private fun answer(call: OrbitCall): String? = when (call.route) {
        "GET books/9/annotations" -> "[$active]"
        "POST books/9/annotations" -> {
            active = fixture("highlight-create").replace("#C084FC", "#F472B6")
            if (lost) throw OrbitHttpFailure(HttpStatusCode.InternalServerError)
            active
        }
        "PATCH books/9/annotations/5" -> fixture("highlight-patch").replace("#C084FC", "#F472B6").also { active = it }
        "DELETE books/9/annotations/5" -> null.also { active = "" }
        "POST annotations/5/restore" -> fixture("highlight-create").also { active = it }
        else -> error(call.route)
    }

    @Test
    fun lostCreateIsAdoptedAndLateReceiptKeepsNewNote() = runTest {
        active = ""
        lost = true
        OrbitReadingDevice(::answer).use { device ->
            val store = device.store()
            val id = store.add(store.bind(key), passage, AnnotationColor.Pink).id
            store.changeNote(id, "Sample note")
            val service = device.service()
            assertTrue(runSuspendCatching { service.flush(listOf(item)) }.isFailure)
            service.flush(listOf(item))
            assertEquals(1, device.calls.count { it.route.startsWith("POST") })
            assertEquals("5", device.marks().single().remoteId)
            store.changeNote(id, null)
            device.beforeResponse = { if (it.route.startsWith("PATCH")) store.changeNote(id, "Sample newer") }
            service.flush(listOf(item))
            assertEquals("Sample newer", device.marks().single().note)
            assertEquals("DIRTY", device.marks().single().syncState)
            assertTrue(device.calls.last().body.contains("#F472B6"))
        }
    }

    @Test
    fun serverEditAfterLostCreateIsAdoptedWithoutOverwritingIt() = runTest {
        active = ""
        lost = true
        OrbitReadingDevice(::answer).use { device ->
            device.store().add(device.store().bind(key), passage, AnnotationColor.Pink)
            val service = device.service()
            assertTrue(runSuspendCatching { service.flush(listOf(item)) }.isFailure)
            active = fixture("highlight-create").replace("Sample note", "Sample server edit")
            service.flush(listOf(item))
            assertEquals("Sample server edit", device.marks().single().note)
            assertEquals(1, device.calls.count { !it.route.startsWith("GET") })
        }
    }

    @Test
    fun fullPullAdoptsServerContentEvenBeforeUploadsAreAllowed() = runTest {
        OrbitReadingDevice(::answer).use { device ->
            val store = device.store()
            val id = store.add(store.bind(key), passage, AnnotationColor.Blue).id
            store.changeNote(id, "Sample local")
            device.credentials.save(device.session.copy(readOnlyKey = true))
            device.hub = { call ->
                if ("trashed" in call.query) emptyHub
                else fixture("highlight-active").replace("\"note\": null", "\"note\": \"Sample other\"")
            }
            device.service().full(listOf(item))
            val adopted = device.marks().single()
            assertEquals("5", adopted.remoteId)
            assertEquals("#C084FC", adopted.remoteColor)
            assertEquals("Sample other\n\nSample local", adopted.note)
            assertTrue(adopted.waitingHighlight)
            assertEquals(2, device.calls.size)
        }
    }

    @Test
    fun mergedLegacyMarkAdoptsTargetsIdWithoutPostingTwice() = runTest {
        OrbitReadingDevice(::answer).use { device ->
            val dao = device.db.annotationDao()
            val id = device.store().add(device.store().bind(key), passage, AnnotationColor.Pink).id
            val old = device.marks().single().copy(itemId = 1L.localKey(), owner = null, syncState = null, note = "Sample note")
            dao.upsert(old)
            dao.claim(orbit.name, device.session.listOwner)
            dao.moveItem(old.itemId, item.id, item.libraryId, device.session.listOwner)
            device.service().flush(listOf(item))
            device.service().flush(listOf(item))
            assertEquals(id, device.marks().single().id)
            assertEquals("5", device.marks().single().remoteId)
            assertEquals(listOf("GET books/9/annotations"), device.calls.map { it.route })
        }
    }

    @Test
    fun undoBeforeDeliveryCancelsAndUndoAfterDeliveryRestores() = runTest {
        OrbitReadingDevice(::answer).use { device ->
            val service = device.service()
            service.open(item)
            assertEquals(1, device.calls.size)
            val store = device.store()
            val id = device.marks().single().id
            checkNotNull(store.delete(id)).restore()
            service.flush(listOf(item))
            assertEquals(1, device.calls.size)
            val undo = checkNotNull(store.delete(id))
            service.flush(listOf(item))
            assertTrue(store.observe(key).first().isEmpty())
            undo.restore()
            service.flush(listOf(item))
            assertEquals(id, store.observe(key).first().single().id)
            assertEquals(listOf("DELETE books/9/annotations/5", "POST annotations/5/restore"),
                device.calls.map { it.route }.filterNot { it.startsWith("GET") })
        }
    }

    @Test
    fun changedServerVersionWinsOverEditOrDeleteAndTrashWinsOverEdit() = runTest {
        for (delete in listOf(false, true)) OrbitReadingDevice(::answer).use { device ->
            active = fixture("highlight-create")
            val service = device.service()
            service.open(item)
            val id = device.marks().single().id
            if (delete) device.store().delete(id) else device.store().changeNote(id, "Sample edit")
            active = fixture("highlight-patch")
            service.flush(listOf(item))
            assertNull(device.store().observe(key).first().single().note)
            device.store().changeColor(id, AnnotationColor.Green)
            device.hub = { if ("trashed" in it.query) fixture("highlight-trashed") else emptyHub }
            service.full(listOf(item))
            assertTrue(device.store().observe(key).first().isEmpty())
            assertTrue(device.calls.all { it.route.startsWith("GET") })
        }
    }

    @Test
    fun incompleteTrashAndContradictoryBookKeepRowsUntilConfirmedAbsent() = runTest {
        OrbitReadingDevice(::answer).use { device ->
            val service = device.service()
            device.hub = { if ("trashed" in it.query) emptyHub else fixture("highlight-active") }
            service.full(listOf(item.copy(format = FormatType.PDF)))
            service.full(listOf(item.copy(libraryId = "Sample hidden")))
            assertTrue(device.marks().isEmpty())
            service.full(listOf(item))
            assertEquals("", device.marks().single().locatorJson)
            device.hub = { if ("trashed" in it.query) emptyHub.replace(":0,", ":1,") else emptyHub }
            assertTrue(runSuspendCatching { service.full(listOf(item)) }.isFailure)
            assertEquals(1, device.marks().size)
            device.hub = { emptyHub }
            service.full(listOf(item))
            assertEquals(1, device.marks().size)
            active = ""
            service.full(listOf(item))
            assertTrue(device.marks().isEmpty())
        }
    }

    @Test
    fun readOnlyAndHeldQueuesKeepWorkAndOwnerSwitchCannotClaimItAgain() = runTest {
        OrbitReadingDevice(::answer).use { device ->
            val id = device.store().add(device.store().bind(key), passage, AnnotationColor.Blue).id
            val dao = device.db.annotationDao()
            dao.upsert(device.marks().single().copy(owner = null, syncState = null))
            val first = device.session.copy(userId = 1, instanceId = "Sample", readOnlyKey = true)
            device.credentials.save(first)
            device.service().full(listOf(item))
            assertEquals(SyncState.DIRTY.name, device.marks().single().syncState)
            device.credentials.save(first.copy(readOnlyKey = false, serverVersion = "4.0.0", heldVersion = "4.0.0"))
            device.service().flush(listOf(item))
            for (other in listOf(first.copy(userId = 2), first.copy(instanceId = "Sample other"))) {
                device.credentials.save(other)
                device.service().full(listOf(item))
                assertTrue(device.marks().isEmpty())
                assertEquals(first.listOwner, dao.findById(id, first.listOwner)?.owner)
            }
            assertFalse(device.calls.any { it.route.startsWith("POST") })
        }
    }

    @Test
    fun goneHighlightChoiceChecksOwnerAndDisplayedRevision() = runTest {
        OrbitReadingDevice(::answer).use { device ->
            device.credentials.save(device.session.copy(goneItems = setOf(item.id)))
            val id = device.store().add(device.store().bind(key), passage, AnnotationColor.Blue).id
            val actions = BookOrbitGoneUploads(device.rows, device.reader, com.example.unifiedreader.data.repository.JournalUploadLocks(),
                device.credentials, device.server, device.catalog)
            fun shown() = listOf(com.example.unifiedreader.feature.settings.UploadRecord(item.id, device.marks().single()))
            val stale = shown()
            val original = device.session
            device.credentials.save(original.copy(userId = 2))
            assertTrue(actions.resolve(original, stale, keep = false))
            assertTrue(device.marks().isEmpty())
            device.credentials.save(original)
            device.store().changeNote(id, "Sample later")
            assertTrue(actions.resolve(device.session, stale, keep = true))
            assertTrue(device.marks().single().waitingHighlight)
            assertFalse(actions.resolve(device.session, shown(), keep = true))
            assertEquals("LOCAL_ONLY", device.marks().single().syncState)
            val second = device.store().add(device.store().bind(key), passage, AnnotationColor.Green)
            device.failure = HttpStatusCode.NotFound
            val discard = com.example.unifiedreader.feature.settings.UploadRecord(item.id, device.marks().single { it.id == second.id })
            assertFalse(actions.resolve(device.session, listOf(discard), keep = false))
            assertEquals(id, device.marks().single().id)
        }
    }

    private val emptyHub = """{"page":1,"pageSize":100,"total":0,"items":[]}"""
}

internal fun OrbitReadingDevice.service() = OrbitHighlightSync(db, queue)
internal fun OrbitReadingDevice.marks() = db.annotationDao().forOwner(orbit.name, session.listOwner)
internal fun OrbitReadingDevice.store() = RoomAnnotationStore(db.annotationDao(), database = db,
    sync = object : com.example.unifiedreader.feature.annotations.AnnotationSync {
        override val source = orbit
        override val owner get() = session.listOwner
        override val owners get() = kotlinx.coroutines.flow.flowOf(owner)
        override suspend fun refresh(item: com.example.unifiedreader.core.model.ReadableItem) = emptyMap<String, HighlightProjection>()
        override fun changed(itemId: String) = Unit
    })
