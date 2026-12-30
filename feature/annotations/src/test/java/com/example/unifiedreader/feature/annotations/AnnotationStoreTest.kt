package com.example.unifiedreader.feature.annotations

import com.example.unifiedreader.core.database.dao.AnnotationDao
import com.example.unifiedreader.core.database.entity.AnnotationEntity
import com.example.unifiedreader.core.model.FormatType
import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.core.model.SourceType
import java.util.UUID
import java.util.concurrent.CountDownLatch
import java.util.concurrent.TimeUnit
import kotlinx.coroutines.CoroutineStart
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.first
import kotlinx.coroutines.flow.map
import kotlinx.coroutines.launch
import kotlinx.coroutines.test.runTest
import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test

class AnnotationStoreTest {
    private val dao = MemoryDao()
    private var time = 10L
    private val store = RoomAnnotationStore(dao, now = { time++ })
    private val book = ReadableItem(
        id = "grimmory:7", sourceType = SourceType.GRIMMORY, libraryId = "grimmory:lib",
        remoteId = "7", title = "The road", format = FormatType.EPUB,
    )
    private val key = AnnotationItem(book)
    private val passage = HighlightPassage("{}", "A road", 0.4, "Four", "epubcfi(/6/2!/4/2,/1:0,/1:6)")

    @Test
    fun undoRestoresExactRowAndCannotOverwriteLaterEdits() = runTest {
        for (remoteId in listOf(null, "Sample remote")) {
            val mark = store.add(key, passage, AnnotationColor.Blue)
            store.changeNote(mark.id, "Sample note")
            val original = checkNotNull(dao.findById(mark.id)).copy(remoteId = remoteId)
            dao.upsert(original)
            val undo = checkNotNull(store.delete(mark.id))
            assertTrue(store.observe(key).first().none { it.id == mark.id })
            undo.restore()
            assertEquals(original, dao.findById(mark.id))
            store.changeNote(mark.id, "Sample edit")
            undo.restore()
            assertEquals("Sample edit", dao.findById(mark.id)?.note)
        }
    }

    @Test
    fun storesDeviceIdentityAndEditsIndependently() = runTest {
        val mark = store.add(key, passage, AnnotationColor.Yellow)
        val row = checkNotNull(dao.findById(mark.id))
        assertEquals(mark.id, UUID.fromString(row.id).toString())
        assertEquals("highlight", row.kind)
        assertEquals("highlight", row.style)
        assertEquals("GRIMMORY", row.sourceType)
        assertEquals("yellow", row.color)
        assertEquals(passage, mark.passage)
        assertNull(row.remoteId)
        assertNull(row.remoteUpdatedAtEpochMillis)
        assertNull(row.syncState)
        assertNull(row.deletedAtEpochMillis)
        store.changeNote(mark.id, "Remember")
        store.changeColor(mark.id, AnnotationColor.Blue)
        assertEquals(
            mark.copy(note = "Remember", color = AnnotationColor.Blue, updatedAtEpochMillis = 12L),
            store.observe(key).first().single(),
        )
        store.changeNote(mark.id, " ")
        assertNull(store.observe(key).first().single().note)
        store.delete(mark.id)
        store.changeNote(mark.id, "late edit")
        assertNull(dao.findById(mark.id))
    }

    @Test
    fun remoteRowBecomesATombstone() = runTest {
        val id = store.add(key, passage, AnnotationColor.Pink).id
        val remote = checkNotNull(dao.findById(id)).copy(remoteId = "remote", remoteUpdatedAtEpochMillis = 9L)
        dao.upsert(remote)
        store.delete(id)
        store.changeColor(id, AnnotationColor.Blue)
        assertTrue(store.observe(key).first().isEmpty())
        assertEquals(remote.copy(updatedAtEpochMillis = 11L, deletedAtEpochMillis = 11L), dao.findById(id))
    }

    @Test
    fun deleteRacingAnEditCannotRestoreALocalRowOrReviveATombstone() = runTest {
        for (remoteId in listOf(null, "remote")) {
            val id = store.add(key, passage, AnnotationColor.Yellow).id
            dao.upsert(checkNotNull(dao.findById(id)).copy(remoteId = remoteId))
            val read = CountDownLatch(1)
            val resumeEdit = CountDownLatch(1)
            // now() runs after findById and before upsert. Unconfined makes an unlocked
            // delete finish synchronously, deterministically exposing a missing mutex.
            val racing = RoomAnnotationStore(dao, io = Dispatchers.Unconfined, now = {
                if (read.count > 0) {
                    read.countDown()
                    check(resumeEdit.await(5, TimeUnit.SECONDS))
                }
                42L
            })
            val edit = launch(Dispatchers.Default) { racing.changeNote(id, "in flight") }
            assertTrue(read.await(5, TimeUnit.SECONDS))
            val delete = launch(start = CoroutineStart.UNDISPATCHED) { racing.delete(id) }
            resumeEdit.countDown()
            edit.join()
            delete.join()
            assertTrue(racing.observe(key).first().isEmpty())
            val row = dao.findById(id)
            if (remoteId == null) assertNull(row) else assertEquals(42L, row?.deletedAtEpochMillis)
        }
    }

    @Test
    fun bothCopiesShareOneOrderedListWithoutMixingBooksOrKinds() = runTest {
        // Download paths and the server's file metadata are not part of the Journal key.
        val downloaded = AnnotationItem(book.copy(remoteId = null, remoteFileId = null))
        assertEquals(AnnotationItem("grimmory:7", SourceType.GRIMMORY, "grimmory:lib"), downloaded)
        val late = store.add(downloaded, passage, AnnotationColor.Green)
        val early = store.add(key, passage.copy(progression = 0.1), AnnotationColor.Blue)
        store.add(key.copy(itemId = "other"), passage, AnnotationColor.Green)
        store.add(key.copy(libraryId = "other"), passage, AnnotationColor.Green)
        dao.upsert(checkNotNull(dao.findById(early.id)).copy(id = "future", kind = "bookmark"))
        assertEquals(listOf(early, late), store.observe(key).first())
        assertEquals(store.observe(key).first(), store.observe(downloaded).first())
    }

    @Test
    fun groupingKeepsRecurringHeadingsInBookOrder() = runTest {
        val middle = store.add(key, passage.copy(chapterTitle = null), AnnotationColor.Pink)
        val first = middle.copy(id = "first", passage = passage.copy(progression = 0.1))
        val next = first.copy(id = "next")
        val last = first.copy(id = "last", passage = passage.copy(progression = 0.9))
        val groups = listOf(last, middle, next, first).byChapter()
        assertEquals(listOf("Four", null, "Four"), groups.map { it.title })
        assertEquals(listOf(first, next, middle, last), groups.flatMap { it.highlights })
    }

    @Test
    fun limitsDoNotTruncateARangeOrLoseItsLocator() = runTest {
        val long = "x".repeat(2001)
        val saved = store.add(key, passage.copy(cfi = long, chapterTitle = long), AnnotationColor.Green)
        assertNull(saved.passage.cfi)
        assertEquals(500, saved.passage.chapterTitle?.length)
        assertEquals(passage.locatorJson, saved.passage.locatorJson)
    }

    @Test
    fun stableColorNames() {
        assertEquals(listOf("yellow", "blue", "green", "pink"), AnnotationColor.entries.map { it.value })
        AnnotationColor.entries.forEach { assertEquals(it, AnnotationColor.fromValue(it.value)) }
        assertEquals(AnnotationColor.Yellow, AnnotationColor.fromValue(null))
    }
}

private class MemoryDao : AnnotationDao {
    private val rows = MutableStateFlow<Map<String, AnnotationEntity>>(emptyMap())
    override fun observeForItem(itemId: String) = rows.map { table ->
        table.values.filter { it.itemId == itemId && it.deletedAtEpochMillis == null }
            .sortedWith(compareBy({ it.progression }, { it.createdAtEpochMillis }, { it.id }))
    }

    override fun itemIdsForSource(sourceType: String) =
        rows.value.values.filter { it.sourceType == sourceType }.map { it.itemId }.distinct()

    override fun moveItem(old: String, target: String, library: String) {
        rows.value.values.filter { it.itemId == old }.forEach { upsert(it.copy(itemId = target, libraryId = library)) }
    }

    override fun findById(id: String) = rows.value[id]
    override fun upsert(annotation: AnnotationEntity) {
        rows.value += annotation.id to annotation
    }

    override fun deleteById(id: String) {
        rows.value -= id
    }

    override fun markDeleted(id: String, deletedAtEpochMillis: Long) {
        upsert(checkNotNull(findById(id)).copy(
            deletedAtEpochMillis = deletedAtEpochMillis, updatedAtEpochMillis = deletedAtEpochMillis,
        ))
    }
}
