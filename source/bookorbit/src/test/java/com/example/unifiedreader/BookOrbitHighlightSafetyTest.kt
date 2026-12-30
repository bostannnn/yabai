package com.example.unifiedreader

import com.example.unifiedreader.feature.annotations.AnnotationColor
import com.example.unifiedreader.feature.annotations.AnnotationItem
import com.example.unifiedreader.feature.annotations.HighlightPassage
import io.ktor.http.HttpStatusCode
import kotlinx.coroutines.flow.first
import kotlinx.coroutines.test.runTest
import kotlinx.coroutines.withContext
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner

@RunWith(RobolectricTestRunner::class)
class BookOrbitHighlightSafetyTest {
    private val item = orbitItem(9, 12)
    private val key = AnnotationItem(item)
    private var active = fixture("highlight-create")
    private fun answer(call: OrbitCall): String? = when (call.route) {
        "GET books/9/annotations" -> "[$active]"
        "POST annotations/5/restore" -> fixture("highlight-create").also { active = it }
        "DELETE books/9/annotations/5" -> null.also { active = "" }
        "PATCH books/9/annotations/5" -> fixture("highlight-patch").also { active = it }
        else -> error(call.route)
    }

    @Test
    fun finalDeleteWinsBeforeAndDuringRestore() = runTest {
        for (inFlight in listOf(false, true)) OrbitReadingDevice(::answer).use { device ->
            active = fixture("highlight-create")
            val service = device.service()
            service.open(item)
            val id = device.marks().single().id
            val undo = checkNotNull(device.store().delete(id))
            service.flush(listOf(item))
            undo.restore()
            if (inFlight) {
                device.beforeResponse = { if ("restore" in it.route) device.store().delete(id) }
                service.flush(listOf(item))
            } else device.store().delete(id)
            service.flush(listOf(item))
            assertTrue(active.isEmpty())
            assertTrue(device.store().observe(key).first().isEmpty())
            assertFalse(device.marks().single().waitingHighlight)
            assertEquals(inFlight, device.calls.any { "restore" in it.route })
        }
    }

    @Test
    fun purgeDuringUndoIsActionableAndNeverRetried() = runTest {
        OrbitReadingDevice(::answer).use { device ->
            val service = device.service()
            service.open(item)
            val undo = checkNotNull(device.store().delete(device.marks().single().id))
            service.flush(listOf(item))
            undo.restore()
            service.full(listOf(item))
            service.flush(listOf(item))
            assertTrue(device.calls.none { "restore" in it.route })
            val lists = OrbitLists(device, item)
            val record = lists.edits.withHighlightUploads().first().third.single()
            assertTrue(record.unavailable)
            val actions = BookOrbitGoneUploads(
                device.rows, device.reader, lists.locks, device.credentials, device.server, device.catalog,
            )
            assertFalse(actions.resolve(device.session, listOf(record), keep = true))
            assertEquals("Sample note", device.store().observe(key).first().single().note)
            assertEquals("LOCAL_ONLY", device.marks().single().syncState)
        }
    }

    @Test
    fun purgeBeforeUndoKeepsTheRecoveredNoteForAChoice() = runTest {
        OrbitReadingDevice(::answer).use { device ->
            val service = device.service()
            service.open(item)
            val undo = checkNotNull(device.store().delete(device.marks().single().id))
            service.flush(listOf(item))
            service.full(listOf(item))
            assertTrue(device.marks().isEmpty())
            undo.restore()
            service.flush(listOf(item))
            assertTrue(device.calls.none { "restore" in it.route })
            assertEquals("Sample note", device.store().observe(key).first().single().note)
            val lists = OrbitLists(device, item)
            assertTrue(lists.edits.withHighlightUploads().first().third.single().unavailable)
        }
    }

    @Test
    fun missingDirtyIdOrRevokedBookPreservesWorkWithAChoice() = runTest {
        for (denied in listOf(false, true)) {
            var missing = false
            OrbitReadingDevice {
                if (!missing) fixture("highlight-book") else if (denied) throw OrbitHttpFailure(HttpStatusCode.Forbidden) else "[]"
            }.use { device ->
                val service = device.service()
                service.open(item)
                val id = device.marks().single().id
                device.store().changeNote(id, "Sample local")
                missing = true
                service.full(listOf(item))
                val lists = OrbitLists(device, item)
                val record = lists.edits.withHighlightUploads().first().third.single()
                assertTrue(record.unavailable)
                assertEquals("Sample local", device.marks().single().note)
                val actions = BookOrbitGoneUploads(
                    device.rows, device.reader, lists.locks, device.credentials, device.server, device.catalog,
                )
                assertFalse(actions.resolve(device.session, listOf(record), keep = false))
                assertTrue(device.marks().isEmpty())
            }
        }
    }

    @Test
    fun malformedContentDoesNotAbortValidRowsOrAuthorizeDeletion() = runTest {
        OrbitReadingDevice { fixture("highlight-book") }.use { device ->
            val odd = active.replace("\"id\": 5", "\"id\": 6").replace("\"Sample\"", "\"  \"")
            val blankColor = active.replace("\"id\": 5", "\"id\": 7").replace("#C084FC", "")
            device.hub = {
                if ("trashed" in it.query) """{"page":1,"pageSize":100,"total":0,"items":[]}"""
                else """{"page":1,"pageSize":100,"total":3,"items":[$odd,$blankColor,$active]}"""
            }
            device.service().full(listOf(item))
            assertEquals(setOf("5", "6", "7"), device.marks().map { it.remoteId }.toSet())
            val rows = device.store().observe(key).first()
            assertFalse(rows.single { it.passage.text.isBlank() }.passage.drawable)
            assertFalse(rows.single { it.remoteId == "7" }.passage.drawable)
            assertTrue(rows.single { it.remoteId == "5" }.passage.drawable)
        }
    }

    @Test
    fun highlightOnlyRecoveryRequiresFullRunAndStopsAfterRefusal() = runTest {
        for (deny in listOf(false, true)) OrbitReadingDevice { call ->
            if (deny && call.route.startsWith("PATCH")) {
                throw OrbitHttpFailure(HttpStatusCode.Forbidden, """{"errorCode":"API_KEY_READ_ONLY"}""")
            }
            answer(call)
        }.use { device ->
            active = fixture("highlight-create")
            device.hub = { if ("trashed" in it.query) """{"page":1,"pageSize":100,"total":0,"items":[]}"""
                else fixture("highlight-active").replace("\"note\": null", "\"note\": \"Sample note\"") }
            val service = device.service()
            service.open(item)
            device.credentials.save(device.session.copy(readOnlyKey = true))
            device.store().changeNote(device.marks().single().id, null)
            service.flush(listOf(item))
            assertEquals(1, device.calls.size)
            withContext(OrbitSyncRun()) {
                service.full(listOf(item))
                service.flush(listOf(item))
            }
            assertEquals(1, device.calls.count { it.route.startsWith("PATCH") })
            assertEquals(deny, device.session.readOnlyKey)
            assertEquals(deny, device.marks().single().waitingHighlight)
        }
    }

    @Test
    fun startupClaimsBeforeSyncButUnconfirmedSyncCannotClaim() = runTest {
        OrbitReadingDevice(::answer).use { device ->
            val lists = OrbitLists(device, item)
            val store = device.store()
            store.add(store.bind(key), HighlightPassage("{}", "Sample", 0.1), AnnotationColor.Green)
            device.db.annotationDao().upsert(device.marks().single().copy(owner = null, syncState = null))
            device.credentials.save(device.session.copy(librarySync = device.session.librarySync.copy(confirmed = false)))
            device.service().full(listOf(item))
            assertTrue(device.marks().isEmpty())
            val startup = BookOrbitHighlightStartup({ lists.edits }, lists.locks, device.delivery)
            startup.claimAtStartup()
            device.delivered()
            assertEquals("Sample", store.observe(key).first().single().passage.text)
            assertTrue(device.calls.isEmpty())
        }
    }

    @Test
    fun signedOutFirstStartLeavesClaimToConfirmedSyncEvenAfterRestart() = runTest {
        OrbitReadingDevice(::answer).use { device ->
            val lists = OrbitLists(device, item)
            val store = device.store()
            store.add(store.bind(key), HighlightPassage("{}", "Sample", 0.1), AnnotationColor.Green)
            device.db.annotationDao().upsert(device.marks().single().copy(owner = null, syncState = null))
            val account = device.session
            val startup = BookOrbitHighlightStartup({ lists.edits }, lists.locks, device.delivery)
            device.credentials.clear()
            startup.claimAtStartup()
            device.delivered()
            device.credentials.save(account.copy(librarySync = account.librarySync.copy(confirmed = false)))
            startup.claimAtStartup()
            device.delivered()
            assertTrue(device.marks().isEmpty())
            device.credentials.save(account)
            device.service().full(listOf(item))
            assertEquals("Sample", store.observe(key).first().single().passage.text)
        }
    }

    @Test
    fun openingReplacementRequestsProjectionWithoutChangingOriginalReceipt() = runTest {
        val replacement = orbitItem(9, 15)
        var failed = false
        OrbitReadingDevice { call ->
            when {
                "readerFileId=15" !in call.query -> "[$active]"
                failed -> """[{"id":5,"bookId":9,"jumpFileId":12,"positionStatus":"failed","cfi":null}]"""
                else -> "[${active.replace("\"jumpFileId\": 12", "\"jumpFileId\": 15").replace("!/4/2", "!/4/4")}]"
            }
        }.use { device ->
            val service = device.service()
            val projected = service.open(replacement)
            assertTrue("!/4/4" in projected.getValue("5").cfi)
            assertEquals("12", device.store().observe(key).first().single().passage.fileId)
            failed = true
            assertNull(service.open(replacement)["5"])
            assertEquals(2, device.calls.count { "readerFileId=15" in it.query })
        }
    }
}
