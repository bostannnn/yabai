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
    fun secondAccountAndSecondServerCannotSeeOrEditFirstOwnersHighlights() = runTest {
        val ownersFlow = MutableStateFlow<String?>("Sample server:1")
        val sync = object : AnnotationSync {
            override val source = SourceType.BOOKORBIT
            override val owner get() = ownersFlow.value
            override val owners = ownersFlow
            override suspend fun refresh(item: ReadableItem) = emptyMap<String, HighlightProjection>()
            override fun changed(itemId: String) = Unit
        }
        val room = RoomAnnotationStore(dao, sync = sync)
        val orbit = key.copy(sourceType = SourceType.BOOKORBIT)
        val bound = room.bind(orbit)
        val mark = room.add(bound, passage, AnnotationColor.Green)
        val legacy = checkNotNull(dao.findById(mark.id, sync.owner)).copy(id = "Sample old", owner = null)
        dao.upsert(legacy)
        room.changeNote(legacy.id, "Sample bad edit")
        assertNull(room.delete(legacy.id))
        for (other in listOf("Sample server:2", "Sample other:1")) {
            ownersFlow.value = other
            val result = com.example.unifiedreader.core.model.runSuspendCatching { room.add(bound, passage, AnnotationColor.Pink) }
            assertTrue(result.isFailure)
            assertTrue(room.observe(orbit).first().isEmpty())
            room.changeNote(mark.id, "Sample edit")
            assertNull(room.delete(mark.id))
        }
        ownersFlow.value = "Sample server:1"
        assertEquals(mark, room.observe(bound).first().single())
        assertEquals("DIRTY", dao.findById(mark.id, sync.owner)?.syncState)
        for (source in listOf(SourceType.LOCAL, SourceType.GRIMMORY, SourceType.KAVITA)) {
            val other = room.add(key.copy(sourceType = source), passage, AnnotationColor.Pink)
            assertNull(dao.findById(other.id)?.owner)
        }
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
    override fun observeForItem(itemId: String, owner: String?) = rows.map { table ->
        table.values.filter {
            val owned = if (it.sourceType == SourceType.BOOKORBIT.name) owner != null && it.owner == owner else it.owner == null
            it.itemId == itemId && it.deletedAtEpochMillis == null && owned
        }
            .sortedWith(compareBy({ it.progression }, { it.createdAtEpochMillis }, { it.id }))
    }

    override fun forOwner(sourceType: String, owner: String, itemId: String?) =
        rows.value.values.filter { it.sourceType == sourceType && it.owner == owner && (itemId == null || it.itemId == itemId) }

    override fun waiting(sourceType: String, owner: String) = rows.map { forOwner(sourceType, owner) }
    override fun claim(sourceType: String, owner: String) = Unit

    override fun moveItem(old: String, target: String, library: String, owner: String) {
        rows.value.values.filter { it.itemId == old && it.owner == owner }.forEach { upsert(it.copy(itemId = target, libraryId = library)) }
    }

    override fun findById(id: String, owner: String?) = rows.value[id]?.takeIf {
        it.sourceType != SourceType.BOOKORBIT.name || owner != null && owner == it.owner
    }
    override fun upsert(annotation: AnnotationEntity) {
        rows.value += annotation.id to annotation
    }

    override fun deleteById(id: String, owner: String?) {
        if (findById(id, owner) != null) rows.value -= id
    }

    override fun markDeleted(id: String, deletedAtEpochMillis: Long, owner: String?) {
        upsert(checkNotNull(findById(id, owner)).copy(
            deletedAtEpochMillis = deletedAtEpochMillis, updatedAtEpochMillis = deletedAtEpochMillis,
        ))
    }
}
