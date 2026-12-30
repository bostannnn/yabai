package com.example.unifiedreader

import com.example.unifiedreader.core.model.SyncState
import com.example.unifiedreader.feature.annotations.AnnotationColor
import com.example.unifiedreader.feature.annotations.AnnotationItem
import com.example.unifiedreader.feature.annotations.HighlightPassage
import com.example.unifiedreader.feature.annotations.RoomAnnotationStore
import kotlinx.coroutines.flow.first
import kotlinx.coroutines.launch
import kotlinx.coroutines.test.runTest
import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner

@RunWith(RobolectricTestRunner::class)
class BookOrbitHighlightConflictTest {
    private val item = orbitItem(9, 12)
    private val key = AnnotationItem(item)
    private val empty = """{"page":1,"pageSize":100,"total":0,"items":[]}"""

    @Test
    fun freshHighlightUploadsAndSettlesWhileReaderCachesPlacement() = runTest {
        for (during in listOf("GET", "POST")) {
            OrbitReadingDevice { call ->
                when (call.route) {
                    "GET books/9/annotations" -> "[]"
                    "POST books/9/annotations" -> createdHighlight()
                    else -> error(call.route)
                }
            }.use { device ->
                val lists = OrbitLists(device, item)
                val sync = BookOrbitHighlights(lists.edits, lists.locks, device.delivery)
                val store = RoomAnnotationStore(device.db.annotationDao(), sync = sync, database = device.db)
                device.beforeResponse = { call ->
                    if (call.route.startsWith(during)) {
                        val mark = store.observe(key).first().single()
                        val placed = mark.passage.copy(locatorJson = "resolved", progression = 0.12, resolvedFile = "checked")
                        store.cache(mapOf(mark to placed))
                    }
                }
                val passage = HighlightPassage("{}", "Sample", 0.1, "Sample chapter", "epubcfi(/6/2!/4/2,/1:0,/1:6)")
                val added = store.add(store.bind(key), passage, AnnotationColor.Green)
                device.delivered()
                assertEquals(listOf("GET books/9/annotations", "POST books/9/annotations"), device.calls.map { it.route })
                val row = device.marks().single()
                assertEquals(added.id, row.id)
                assertEquals("5", row.remoteId)
                assertEquals(SyncState.CLEAN.name, row.syncState)
                assertEquals("checked", row.resolvedFile)
                assertEquals("resolved", row.locatorJson)
                assertEquals(0.12, row.progression, 0.0)
            }
        }
    }

    @Test
    fun retryAndReopenDuringAutomaticCreateDoNotPostTwice() = runTest {
        var active = ""
        OrbitReadingDevice { call ->
            when (call.route) {
                "GET books/9/annotations" -> "[$active]"
                "POST books/9/annotations" -> createdHighlight().also { active = it }
                else -> error(call.route)
            }
        }.use { device ->
            val lists = OrbitLists(device, item)
            val sync = BookOrbitHighlights(lists.edits, lists.locks, device.delivery)
            val store = RoomAnnotationStore(device.db.annotationDao(), sync = sync, database = device.db)
            device.beforeResponse = { call ->
                if (call.route.startsWith("POST") && active.isEmpty()) {
                    sync.retry(sync.owner, listOf(item.id))
                    device.delivery.launch { sync.refresh(item) }
                }
            }
            val passage = HighlightPassage("{}", "Sample", 0.1, "Sample chapter", "epubcfi(/6/2!/4/2,/1:0,/1:6)")
            val added = store.add(store.bind(key), passage, AnnotationColor.Green)
            device.delivered()
            device.delivered() // Includes the jobs launched from inside the POST.
            assertEquals(1, device.calls.count { it.route.startsWith("POST") })
            assertEquals(2, device.calls.count { it.route.startsWith("GET") })
            assertEquals(added.id, device.marks().single().id)
            assertEquals("5", device.marks().single().remoteId)
        }
    }

    private fun createdHighlight() = fixture("highlight-create").replace("#C084FC", "#4ADE80")
        .replace("\"Sample note\"", "null")

    @Test
    fun openingMergeTargetBeforeCatalogueMoveReusesPendingRow() = runTest {
        OrbitReadingDevice { fixture("highlight-book") }.use { device ->
            val service = device.service()
            service.open(item)
            val row = device.marks().single()
            device.db.annotationDao().upsert(row.copy(
                itemId = 1L.localKey(), note = "Sample pending", syncState = SyncState.DIRTY.name,
                locatorJson = "Sample stale", resolvedFile = null,
            ))
            device.credentials.save(device.session.copy(readOnlyKey = true))
            service.open(item)
            val moved = device.marks().single()
            assertEquals(row.id, moved.id)
            assertEquals(row.remoteId, moved.remoteId)
            assertEquals(item.id, moved.itemId)
            assertEquals("Sample pending", moved.note)
            assertEquals("", moved.resolvedFile)
            assertEquals("", moved.locatorJson)
        }
    }

    @Test
    fun cachedLocatorCannotAcknowledgeAConcurrentEdit() = runTest {
        OrbitReadingDevice { fixture("highlight-book") }.use { device ->
            device.service().open(item)
            val store = device.store()
            val old = store.observe(key).first().single()
            store.changeNote(old.id, "Sample newer")
            val resolved = old.passage.copy(locatorJson = "{}", resolvedFile = "Sample file")
            store.cache(mapOf(old to resolved))
            val row = device.marks().single()
            assertEquals("Sample file", row.resolvedFile)
            assertEquals("Sample newer", row.note)
            assertEquals("DIRTY", row.syncState)
        }
    }

    @Test
    fun hubOnlyEditReadsBookBeforeDecidingWhichNoteWins() = runTest {
        for (changed in listOf(false, true)) {
            val server = fixture("highlight-book")
            OrbitReadingDevice { call ->
                when (call.route) {
                    "GET books/9/annotations" -> if (changed) server.replace("\"note\": null", "\"note\": \"Sample other\"") else server
                    "PATCH books/9/annotations/5" -> fixture("highlight-patch").replace("\"note\": null", "\"note\": \"Sample local\"")
                    else -> error(call.route)
                }
            }.use { device ->
                device.hub = { if ("trashed" in it.query) empty else fixture("highlight-active") }
                val service = device.service()
                service.full(listOf(item))
                device.store().changeNote(device.marks().single().id, "Sample local")
                device.calls.clear()
                service.flush(listOf(item))
                assertEquals("GET books/9/annotations", device.calls.first().route)
                assertEquals(if (changed) 1 else 2, device.calls.size)
                val result = device.marks().single()
                assertEquals(if (changed) "Sample other" else "Sample local", result.note)
                assertEquals("CLEAN", result.syncState)
                assertTrue(result.remoteUpdatedAtEpochMillis != null)
            }
        }
    }

    @Test
    fun firstServerTimestampAfterNullWinsEvenWithIdenticalContents() = runTest {
        var row = fixture("highlight-create")
        OrbitReadingDevice { "[$row]" }.use { device ->
            val service = device.service()
            service.open(item)
            val id = device.marks().single().id
            device.store().delete(id)
            row = row.replace("\"updatedAt\": null", "\"updatedAt\": \"2026-01-03T00:00:00Z\"")
            service.flush(listOf(item))
            assertTrue(device.calls.all { it.route.startsWith("GET") })
            assertEquals(id, device.store().observe(key).first().single().id)
        }
    }

    @Test
    fun libraryMoveAndHubOmissionPreservePendingNote() = runTest {
        OrbitReadingDevice { fixture("highlight-book") }.use { device ->
            val service = device.service()
            service.open(item)
            val mark = device.marks().single()
            val dao = device.db.annotationDao()
            dao.upsert(mark.copy(libraryId = "Sample old", syncState = SyncState.DIRTY.name, note = "Sample edit"))
            device.credentials.save(device.session.copy(readOnlyKey = true))
            device.hub = { if ("trashed" in it.query) empty else fixture("highlight-active") }
            service.full(listOf(item))
            assertEquals("Sample edit", device.store().observe(key).first().single().note)
            device.hub = { empty }
            service.full(listOf(item))
            assertEquals("Sample edit", device.store().observe(key).first().single().note)
        }
    }

    @Test
    fun notePreservesUnknownColorAndStyleUntilExplicitColorPick() = runTest {
        var row = fixture("highlight-create").replace("#C084FC", "c084fc").replace("\"highlight\"", "\"underline\"")
        OrbitReadingDevice { call ->
            if (call.route.startsWith("PATCH")) {
                row = row.replace("Sample note", "Sample edit")
                if ("#F472B6" in call.body) row = row.replace("c084fc", "#F472B6")
                row
            } else "[$row]"
        }.use { device ->
            val service = device.service()
            service.open(item)
            val mark = device.marks().single()
            assertEquals("pink", mark.color)
            assertEquals("underline", mark.style)
            device.store().changeNote(mark.id, "Sample edit")
            service.flush(listOf(item))
            assertEquals("\"#C084FC\"", device.calls.last().json["color"].toString())
            assertEquals(setOf("note", "color"), device.calls.last().json.keys)
            device.store().changeColor(mark.id, AnnotationColor.Pink)
            service.flush(listOf(item))
            assertEquals("#F472B6", device.marks().single().remoteColor)
        }
    }

    @Test
    fun openRefreshHidesMissingRowsWithoutPurgingAndIgnoresPageNotes() = runTest {
        var list = fixture("highlight-book")
        OrbitReadingDevice { list }.use { device ->
            device.service().open(item)
            val row = device.marks().single()
            list = """[{"id":6,"bookId":9,"page":{"page":0},"text":""},{"id":7,"bookId":9,"pageno":2}]"""
            device.service().open(item)
            assertTrue(device.store().observe(key).first().isEmpty())
            assertEquals(row.id, device.marks().single().id)
            list = fixture("highlight-book")
            device.service().open(item)
            assertEquals(row.id, device.store().observe(key).first().single().id)
            assertEquals(3, device.calls.size)
        }
    }

    @Test
    fun undoDuringDeleteStillRestoresTheOriginalNote() = runTest {
        var active = fixture("highlight-create")
        OrbitReadingDevice { call ->
            when (call.route) {
                "GET books/9/annotations" -> "[$active]"
                "DELETE books/9/annotations/5" -> null.also { active = "" }
                "POST annotations/5/restore" -> fixture("highlight-create").also { active = it }
                else -> error(call.route)
            }
        }.use { device ->
            val service = device.service()
            service.open(item)
            val undo = checkNotNull(device.store().delete(device.marks().single().id))
            device.beforeResponse = { if (it.route.startsWith("DELETE")) undo.restore() }
            repeat(2) { service.flush(listOf(item)) }
            assertEquals("Sample note", device.store().observe(key).first().single().note)
            assertEquals(1, device.calls.count { it.route.endsWith("restore") })
        }
    }

    @Test
    fun automaticDeliveryAndSettingsShareTheOwnersPendingRows() = runTest {
        OrbitReadingDevice { call ->
            when (call.route) {
                "GET books/9/annotations" -> "[]"
                "POST books/9/annotations" -> fixture("highlight-create").replace("#C084FC", "#4ADE80")
                else -> error(call.route)
            }
        }.use { device ->
            val lists = OrbitLists(device, item)
            val sync = BookOrbitHighlights(lists.edits, lists.locks, device.delivery)
            val store = RoomAnnotationStore(device.db.annotationDao(), sync = sync, database = device.db)
            device.credentials.save(device.session.copy(readOnlyKey = true))
            val passage = HighlightPassage("{}", "Sample", 0.1, "Sample chapter", "epubcfi(/6/2!/4/2,/1:0,/1:6)")
            val mark = store.add(store.bind(key), passage, AnnotationColor.Green)
            device.delivered()
            assertTrue(device.calls.isEmpty())
            assertEquals(1, lists.edits.withHighlightUploads().first().third.size)
            device.credentials.save(device.session.copy(readOnlyKey = false))
            store.changeNote(mark.id, "Sample note")
            device.delivered()
            assertTrue(lists.edits.withHighlightUploads().first().third.isEmpty())
            assertEquals("5", device.marks().single().remoteId)
        }
    }

    @Test
    fun ownerlessHighlightStaysVisibleAcrossAccountsWithoutUpload() = runTest {
        OrbitReadingDevice { "[]" }.use { device ->
            val passage = HighlightPassage("{}", "Sample", 0.1, "Sample chapter", "epubcfi(/6/2!/4/2,/1:0,/1:6)")
            device.store().add(device.store().bind(key), passage, AnnotationColor.Green)
            val mark = device.marks().single().copy(
                owner = null, syncState = null, remoteFingerprint = null, note = "Sample note",
            )
            device.db.annotationDao().upsert(mark)
            for (account in listOf(device.session, device.session.copy(userId = 2))) {
                device.credentials.save(account)
                device.service().open(item)
                assertEquals("Sample note", device.store().observe(key).first().single().note)
                assertTrue(device.marks().isEmpty())
            }
            assertTrue(device.calls.all { it.route.startsWith("GET") })
        }
    }
}
